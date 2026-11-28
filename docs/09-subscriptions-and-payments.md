# 09 — Subscriptions & Manual Payments

Everything here is driven by `subscription_plans` + `plan_features` rows (§18 rule 11). No price, duration, or limit appears in Dart code, in a JSON fixture shipped to the client, or in this document as a *value* — the tables below name the keys, not the numbers.

## 1. Plan model

| Plan code | Audience | Position |
|---|---|---|
| `BASIC` | RESTAURANT, SUPPLIER | entry tier, enough to hire/be listed |
| `PRO` | RESTAURANT, SUPPLIER | adds volume, advanced filters and analytics |
| `PREMIUM` | RESTAURANT, SUPPLIER | adds promotion and featuring |

Freelancers have **no subscription** and never see a paywall (§2 "Freelancer accounts are completely FREE"). The Freelancer session payload contains no `subscription` object at all, and no billing capability is ever granted to that role.

Plans are per-audience rows: `BASIC` for a restaurant and `BASIC` for a supplier are two records with independent prices and feature values. That keeps "restaurant plan" pricing negotiable without touching supplier pricing.

### Feature keys (`plan_features.feature_key`)

| Key | Type | Consumed by |
|---|---|---|
| `jobPosts.max` | int (`-1` = unlimited) | publish/reopen guard, session `limits` |
| `products.max` | int (`-1` = unlimited) | submit/publish guard, session `limits` |
| `applicants.filters.advanced` | bool | applicant filter UI + endpoint |
| `analytics.advanced` | bool | analytics screens/endpoints |
| `analytics.restaurant.export` | bool | future CSV export |
| `featured.jobs` | int (how many concurrent featured posts) | publish/feature action |
| `featured.products` | int | product featuring |
| `products.images.extra` | int (additional images beyond 2) | image manager |
| `products.images.max` | int (hard cap) | upload validation |
| `supplier.promotion` | bool | directory placement |
| `support.priority` | bool | ticket priority |
| `branches.max` | int | branch creation |

`marketing_features` (jsonb array of localized bullet strings) is display-only copy for the upgrade screen. It is never parsed for enforcement — a copy mistake must not grant a capability.

### Limits arithmetic

```
used(jobPosts)    = count(job_posts WHERE restaurant_id = T AND status IN ('PUBLISHED','PAUSED'))
used(products)    = count(products   WHERE supplier_id   = T AND status IN ('PUBLISHED','PENDING_REVIEW','OUT_OF_STOCK'))
remaining         = max == -1 ? ∞ : max(0, max - used)
```

Drafts don't count (a recruiter drafting five posts before choosing one is normal). Paused posts **do** count, otherwise pause/publish cycling defeats the limit. Expired and closed posts free their slot. Downgrading below current usage never deletes content; it blocks new publications until usage drops (`SUBSCRIPTION_LIMIT_REACHED` with `used` and `limit` in `details`, so the UI can say exactly why).

Re-check happens at `publish`/`reopen`/`submit` **inside the same transaction** as the status change, with `SELECT … FOR UPDATE` on the tenant's subscription row, so two concurrent publishes cannot both slip through the last slot.

## 2. Subscription lifecycle

```mermaid
stateDiagram-v2
  [*] --> TRIAL: admin assigns trial
  [*] --> ACTIVE: admin assigns paid plan or first payment approved
  TRIAL --> ACTIVE: payment approved
  TRIAL --> EXPIRED: trial end
  ACTIVE --> GRACE: expires_at passed (grace = configured days)
  GRACE --> ACTIVE: payment approved
  GRACE --> EXPIRED: grace end
  ACTIVE --> SUSPENDED: admin suspends
  SUSPENDED --> ACTIVE: admin reinstates
  ACTIVE --> CANCELLED: admin cancels
  EXPIRED --> ACTIVE: payment approved (new period)
```

Rules:

- **One current subscription per tenant** (partial unique index on `status IN ('TRIAL','ACTIVE','GRACE')`). Renewal extends `expires_at` rather than creating a second row; a plan change updates `plan_id` and appends a history row.
- `starts_at` / `expires_at` are computed **on approval**, not on submission. A payment that sits in review for three days must not eat the customer's paid days.
- Extending: `new_expires_at = max(now, current_expires_at) + duration_days`. So an early renewal stacks instead of losing days.
- **No proration in v1.** An upgrade mid-period starts a fresh period from approval and adds its duration to the existing expiry only for the remaining value in whole days — see §3 for the exact rule we will implement, which is deliberately simple and explainable.
- A daily job (`subscription-expiry`) moves `ACTIVE → GRACE` at expiry, `GRACE → EXPIRED` after the grace window, and queues notifications at T-7, T-3, T-1 and on expiry.
- Grace period: plan-gated capabilities remain available during GRACE (so a restaurant's live job posts don't vanish on day 31) but the app shows a persistent, non-dismissible renewal banner.

## 3. Upgrade, downgrade, renew

| Action | Behaviour |
|---|---|
| **Renew** (same plan) | submit payment → approve → `expires_at += duration_days` |
| **Upgrade** (e.g. BASIC→PRO) | submit the PRO price → approve → `plan_id = PRO`, `expires_at = max(now, old_expiry) + PRO.duration_days`, limits immediately recalculated on next session fetch |
| **Downgrade** | allowed; takes effect **at the end of the current period** (`pending_plan_id` + `pending_effective_at`), so paid-for time isn't confiscated. Until then, current limits apply |
| **Downgrade below usage** | allowed, with a warning listing which posts/products will block new publication after it applies. Nothing is deleted |
| **Cancel** | tenant asks Admin; admin sets `CANCELLED` at period end. Self-serve cancellation is out of scope for v1 because payment is manual and refunds are an offline conversation |
| **Refund** | offline only; admin records a `payment_request` decision note and adjusts `expires_at`. No refund ledger in v1 — flag this in the accounting handoff (risk R7) |

No proration formula is exposed to the UI beyond "your new plan starts now and your current days are added", because a manual-payment market will otherwise generate a support ticket per upgrade over disputed piastres.

## 4. Manual payment workflow (the money path)

```mermaid
sequenceDiagram
  autonumber
  participant U as Business user (app)
  participant API
  participant Admin
  U->>API: GET /billing/plans?audience=RESTAURANT
  U->>API: GET /billing/payment-instructions?planId=…
  Note over U: transfer outside the app (bank / wallet)
  U->>API: POST /media/uploads (receipt) → PUT to storage → complete
  U->>API: POST /billing/payment-requests {planId, amountMinor, method, reference, proofMediaIds}
  API->>API: status=PENDING, event logged, admin notification queued
  U->>API: GET /billing/payment-requests/{id} (status timeline)
  Admin->>API: GET /admin/payments?status=PENDING
  Admin->>API: GET /admin/payments/{id}/proof-url (audited signed URL)
  alt amount matches plan price
    Admin->>API: POST /admin/payments/{id}/approve
    API->>API: subscription ACTIVE/EXTENDED, expires_at computed, event logged
    API-->>U: push + notification "payment approved, plan active until …"
  else mismatch or unreadable proof
    Admin->>API: POST /admin/payments/{id}/reject {reasonCode, note}
    API-->>U: push + notification with reason and "resubmit" action
  end
```

### Payment request state machine

```
PENDING ──▶ UNDER_REVIEW ──▶ APPROVED
   │              │
   │              └────────▶ REJECTED ──▶ (resubmit creates a NEW linked request)
   ├──────────────▶ CANCELLED (tenant, before admin opens it)
   └──────────────▶ EXPIRED  (stale 14 days, scheduled job)
```

`payment_request_events` is append-only: every transition records actor, before/after status, note, timestamp. The tenant-facing timeline is rendered from it; the admin queue is sorted by `created_at` with an age indicator.

### Submission validation

- `planId` must belong to the caller's audience and be active.
- The client sends `amountMinor`; the server **compares it to the current plan price** and rejects a mismatch at submission (`422 AMOUNT_MISMATCH` with the expected amount), because letting a wrong amount sit in review wastes a human's time.
- At least one proof image/PDF required (`PAYMENT_PROOF` purpose, private bucket, ≤10 MB, jpg/png/pdf).
- `reference` (transfer reference) required for `BANK_TRANSFER`/`INSTAPAY`, optional otherwise.
- One open request per tenant at a time (`409 PAYMENT_ALREADY_PENDING`), so a user cannot flood the queue by tapping five times. The `Idempotency-Key` handles retries of the same intent.
- `method` values come from `app_config`, so adding a wallet channel doesn't need an app release.

### Approval effects (all in one transaction)

1. `payment_requests.status = APPROVED`, `reviewed_by`, `reviewed_at`.
2. Subscription upsert/extend as described in §3; `subscription_id` written back onto the request.
3. `payment_request_events` row.
4. `audit_logs` row.
5. Outbox → notification (`PAYMENT_APPROVED`) to every active member of the tenant.
6. Cache invalidation of the tenant's session entitlement (capabilities recomputed on next `GET /auth/session`).

If step 2 fails, the whole thing rolls back — a payment is never marked approved without a plan change, which is the failure mode that causes "I paid and nothing happened" tickets.

## 5. What the UI shows (§8.8 / §9.6)

| Element | Source |
|---|---|
| Current plan name | `billing/subscription` |
| Price | plan row (never a literal) |
| Start / expiry dates | subscription row, formatted in `Africa/Cairo` |
| Days remaining | computed server-side (avoids device-clock lies) |
| Status badge | `TRIAL/ACTIVE/GRACE/EXPIRED/PENDING_REVIEW` |
| Feature list | `plan_features` rendered as included/excluded rows |
| Payment history | `payment_requests` list with status chips and reasons |
| Renew/upgrade | plan comparison sheet from `billing/plans` |

Status copy variants (localized, from ARB): active, expiring soon (≤7 days), in grace, expired, awaiting review, rejected with reason.

## 6. Expiry effects per role

| When | Restaurant | Supplier |
|---|---|---|
| GRACE | banner; publishing still allowed within limits; existing posts stay live | banner; existing products stay visible |
| EXPIRED — reads | dashboard, profile, applicants, analytics (read-only), subscription, support | dashboard, profile, products list, analytics (read-only), subscription, support |
| EXPIRED — writes | no job create/publish/reopen; no applicant status changes? **(decision: decisions remain allowed)** | no product create/submit/unhide; no new images |
| Content visibility | published jobs stay visible to freelancers but marked with the business (they were paid for while live) — see R6 | published products stay visible; featured/promoted placement drops |

Note the deliberate asymmetry: **recruiting decisions stay allowed after expiry.** Freezing a restaurant mid-hiring hurts freelancers who applied and would generate support load for no revenue. Publication of *new* demand is what the subscription sells.

## 7. Reconciliation and reporting

- Admin payment list exportable with `submittedAt, tenant, plan, amount, method, reference, reviewer, decisionAt` for the accountant.
- Daily reconciliation query: `APPROVED payments in period` vs `subscriptions extended in period` — must match one-to-one. A mismatch is a bug, and it is checkable in SQL, not by eyeballing.
- Duplicate-transaction guard: same `reference` submitted twice (by two tenants or twice by one) raises a review flag rather than auto-approving.

## 8. Tests for this area

1. Submit with wrong amount → `422 AMOUNT_MISMATCH`, no request created.
2. Approve → `expires_at` extends by exactly `duration_days` from the later of now/old expiry.
3. Approve twice (concurrent) → second returns `409 STATE_INVALID_TRANSITION`; subscription extended once.
4. Reject with reason → tenant sees the reason and can resubmit; new request links `resubmitted_from_id`.
5. Publish 6th job on a 5-job plan → `SUBSCRIPTION_LIMIT_REACHED`; closing one job then publishing succeeds.
6. Expiry job moves ACTIVE→GRACE→EXPIRED on schedule; capabilities drop exactly at EXPIRED; reads still work.
7. Payment proof URL: a second tenant's id returns 404; the mint appears in `audit_logs`.
8. No plan price exists anywhere in the Flutter source (grep test in CI).
