# 06 — Roles & Permission Matrix

## 1. Principals

| Principal | Created by | Scope | Notes |
|---|---|---|---|
| `FREELANCER` | self-registration | own profile, documents, applications, saved jobs | no tenant |
| `RESTAURANT` member | admin (account) + business owner (additional members via admin request in v1) | one business (`restaurant_id`) + read access to supplier directory | role within business: OWNER / MANAGER / RECRUITER / VIEWER |
| `SUPPLIER` member | admin (account) | one business (`supplier_id`) | role within business: OWNER / MANAGER / EDITOR / VIEWER |
| `ADMIN` | seeded / by another admin | platform-wide | exists only in the Next.js dashboard; the mobile app refuses `account_type = ADMIN` |

A user belongs to exactly one account type and **at most one business membership per business**, but may hold memberships in several businesses of the same type (decision 7 in the index). A user can never be both a restaurant and a supplier principal.

## 2. Capability keys (the vocabulary)

Capabilities are strings resolved server-side and returned by `GET /v1/auth/session`. Routes declare what they need; the client only hides UI.

**Freelancer**

| Key | Grants |
|---|---|
| `jobs.browse` | list/detail jobs, categories, search |
| `jobs.save` | save/unsave a job |
| `jobs.apply` | submit an application |
| `jobs.withdraw` | withdraw own application while allowed |
| `jobs.report` | report a job |
| `profile.edit` | edit own profile, skills, experience, education |
| `documents.manage` | upload/replace/delete own documents |
| `support.tickets` | create and read own tickets |

**Restaurant**

| Key | Grants | Gated by plan |
|---|---|---|
| `business.profile.edit` | edit non-locked business fields | no |
| `business.branches.manage` | CRUD branches | no |
| `jobs.create` | create/save drafts | yes (`jobPosts.max`) |
| `jobs.publish` | publish/reopen a post | yes (`jobPosts.max`, active count) |
| `jobs.manage` | edit/pause/close/duplicate own jobs | no |
| `applicants.view` | list applicants for own jobs, open profiles | no |
| `applicants.decide` | shortlist / reject / accept | no |
| `applicants.interview` | schedule, update, cancel interviews | no |
| `applicants.notes` | internal notes | no |
| `applicants.contact` | reveal candidate phone / contact directly | yes (`contactReveal` policy) |
| `applicants.filters.advanced` | experience/skill/date filter combinations | yes (Pro+) |
| `applicants.cv.download` | mint signed URL for an applicant's CV | no |
| `directory.browse` | restaurant → supplier directory | no |
| `analytics.restaurant.view` | own recruitment analytics | no |
| `analytics.advanced` | trends, per-job breakdowns, exports | yes (Pro+) |
| `featured.jobs` | mark a post featured | yes (Premium) |
| `subscription.view` | see own plan and history | no |
| `subscription.payment.submit` | submit manual payment proof | no |

**Supplier**

| Key | Grants | Gated by plan |
|---|---|---|
| `supplier.profile.edit` | edit non-locked supplier fields | no |
| `supplier.coverage.manage` | edit coverage areas | no |
| `products.manage` | create/edit/delete drafts and hidden products | yes (`products.max`) |
| `products.publish` | submit for review / publish | yes (`products.max`) |
| `products.images.extra` | beyond 2 additional images | yes (Pro+) |
| `products.featured` | request featured placement | yes (Premium) |
| `analytics.supplier.view` | profile/product views, contact clicks | no |
| `analytics.advanced` | trends, per-product breakdowns | yes (Pro+) |
| `supplier.promotion` | promoted supplier placement | yes (Premium) |
| `subscription.view`, `subscription.payment.submit` | as restaurant | no |

**Common to all authenticated principals:** `notifications.read`, `support.tickets`, `settings.manage` (own account only).

## 3. Capability resolution (single implementation)

```
capabilities(principal) =
    accountStatus == ACTIVE
    AND business membership exists with memberRole != NONE       // tenant principals
    AND subscription.status ∈ {TRIAL, ACTIVE, GRACE}              // for plan-gated keys only
    AND key ∈ roleCapabilities(memberRole)                        // see §4
    AND (key not plan-gated  OR  planFeature(key) == true)
```

- `limits` are computed alongside: `jobPosts.max` from `plan_features` (`-1` = unlimited), `used` = count of `status IN (PUBLISHED, PAUSED)` for that tenant; `products.max` similarly over `status IN (PUBLISHED, PENDING_REVIEW, OUT_OF_STOCK)`.
- Non-plan-gated reads (`subscription.view`, `support.tickets`, `business.profile.edit` in a limited form) stay available when expired, so a lapsed business can still pay you. **Billing must never be gated by billing.**
- Expiry handling: when `subscription.status = EXPIRED`, plan-gated capabilities drop and the session payload includes `subscriptionBlockedReason: "EXPIRED"` so the UI can explain instead of showing a bare lock.

## 4. Member-role → capability matrix within a business

| Capability | OWNER (R) | MANAGER (R) | RECRUITER (R) | VIEWER (R) |
|---|:--:|:--:|:--:|:--:|
| business.profile.edit | ✔ | ✔ | – | – |
| business.branches.manage | ✔ | ✔ | – | – |
| jobs.create | ✔ | ✔ | ✔ | – |
| jobs.publish | ✔ | ✔ | ✔ | – |
| jobs.manage | ✔ | ✔ | ✔ | – |
| applicants.view | ✔ | ✔ | ✔ | ✔ |
| applicants.decide | ✔ | ✔ | ✔ | – |
| applicants.interview | ✔ | ✔ | ✔ | – |
| applicants.notes | ✔ | ✔ | ✔ | – |
| applicants.contact | ✔ | ✔ | ✔ | – |
| applicants.filters.advanced | ✔ | ✔ | ✔ | ✔ |
| applicants.cv.download | ✔ | ✔ | ✔ | ✔ (view only) |
| directory.browse | ✔ | ✔ | ✔ | ✔ |
| analytics.restaurant.view | ✔ | ✔ | ✔ | ✔ |
| analytics.advanced | ✔ | ✔ | ✔ | ✔ |
| subscription.view | ✔ | ✔ | – | ✔ |
| subscription.payment.submit | ✔ | – | – | – |

| Capability | OWNER (S) | MANAGER (S) | EDITOR (S) | VIEWER (S) |
|---|:--:|:--:|:--:|:--:|
| supplier.profile.edit | ✔ | ✔ | – | – |
| supplier.coverage.manage | ✔ | ✔ | – | – |
| products.manage | ✔ | ✔ | ✔ | – |
| products.publish | ✔ | ✔ | ✔ | – |
| products.images.extra | ✔ | ✔ | ✔ | – |
| products.featured | ✔ | ✔ | – | – |
| analytics.supplier.view | ✔ | ✔ | ✔ | ✔ |
| analytics.advanced | ✔ | ✔ | ✔ | ✔ |
| supplier.promotion | ✔ | ✔ | – | – |
| subscription.view | ✔ | ✔ | – | ✔ |
| subscription.payment.submit | ✔ | – | – | – |

### Field-level locks (§8.2 / §9.2 — D7)

| Entity | Admin-locked (read-only to the business) | Business-editable |
|---|---|---|
| Restaurant | legal/registered name, account type, ownership, verification status, admin-only category reassignment, subscription, `restaurant_id` | trade name (display), logo, description, contact phone(s), business email, address/geo, branches' details, working hours |
| Supplier | legal name, ownership, verification status, promoted/featured flag, subscription, `supplier_id` | trade name, logo, description, phone, WhatsApp, email, address/geo, coverage areas, business categories, working hours |
| Any user | `account_type`, `status`, `role`, business membership | full name, avatar, locale, own password, own login phone/email |

Enforcement: `locked_fields` registry in the API (`{entity, field, lockedBy: ADMIN, reasonKey}`); the client renders `readOnly` + lock affordance for those fields, and the API returns `422 FIELD_LOCKED` for any attempt — including a hand-built request. The client is never the line of defence.

## 5. Data-access matrix

Legend: **O** own/tenant-scoped · **R** read-only projection · **–** denied.

| Resource | Freelancer | Restaurant | Supplier | Admin |
|---|:--:|:--:|:--:|:--:|
| Own `user` row | O | O | O | O |
| Other users' `user` rows | – | – (name, headline, photo only, via application) | – | R |
| `freelancer_profiles` | O | R *(only applicants to own jobs; after shortlist, contact fields too)* | – | R |
| Freelancer documents (CV etc.) | O | R *(signed URL, audited, applicant→own job only)* | – | R |
| `restaurants` (business record) | – | O | – | R/W |
| Restaurant branches | – | O | – | R/W |
| `job_posts` | R *(published only)* | O *(all own statuses)* | – | R/W |
| `job_applications` | O *(own)* | O *(to own jobs only)* | – | R |
| `interviews` | R *(own, scheduled by that restaurant)* | O | – | R |
| `applicant_notes` | – | O | – | R |
| `suppliers` (business record) | – | R *(published fields)* | O | R/W |
| `products` | – | R *(published + in-stock or out-of-stock)* | O *(all own)* | R/W |
| `subscription_plans`, `plan_features` | – | R | R | R/W |
| `subscriptions` | – | O | O | R/W |
| `payment_requests` + proofs | – | O *(own tenant)* | O *(own tenant)* | R/W |
| `notifications` | O | O | O | O (own admin inbox) |
| `support_tickets` | O | O | O | R/W |
| `reports` / `complaints` | create own | create own | create own | R/W |
| `analytics_events` | – | own tenant aggregates | own tenant aggregates | all (aggregates) |
| `audit_logs` | – | – | – | R |

Cross-cutting rules encoded here:

1. An applicant's phone number is masked (`01•••••••42`) in the restaurant view until the application is `CONTACTED` **or** the freelancer opted into `contactableOnApply` (decision O5). Masking happens server-side in the DTO builder, not in Dart.
2. A restaurant can never enumerate freelancer profiles. The only path to a profile is through an application to its own job. There is no "talent search" endpoint in v1 — deliberately, since it would be a data-harvesting surface.
3. A supplier can never see which restaurants viewed it, only aggregate counts (and only with Pro+, if we decide counts are a paid feature — currently they are free).
4. `analytics_events` aggregates for a tenant are computed from events scoped by `restaurant_id`/`supplier_id`; there is no cross-tenant read path in feature code.

## 6. Enforcement points (defence in depth)

| Layer | What it stops |
|---|---|
| Router guard (Dart) | accidental navigation, wrong-role UX |
| Capability guard (`@Require`) | any endpoint call lacking the capability, even with a valid token |
| Tenant scope in repository | cross-tenant reads/writes by a bug or a manually-edited request |
| RLS policies | cross-tenant access if the application filter is ever omitted |
| DTO projection | field leaks (private notes, masked phone, unpublished products) |
| DB constraints/triggers | account-type change, tenant-pair integrity, status transition validity |
| Audit log | after-the-fact detection, and the only way to answer "who opened this CV" |

## 7. Permission tests (must exist before feature work is called done)

1. For every tenant route, call it with a **foreign** resource id: expect `404`/`403`, never `200`.
2. For every capability-gated route, call it with a principal whose capability is revoked by plan expiry: expect `403 SUBSCRIPTION_REQUIRED`.
3. For every admin-locked field, attempt `PATCH` as the business: expect `422 FIELD_LOCKED`.
4. Attempt `PATCH /v1/users/me {accountType: "SUPPLIER"}` as a freelancer: expect `422` (whitelist) and confirm the DB trigger rejects a direct update in an integration test.
5. Attempt to mint a CV URL as a restaurant that has no application from that freelancer: expect `404`.
6. Attempt `POST /v1/admin/accounts` with a freelancer token: expect `403 ROLE_FORBIDDEN`.
7. Attempt to submit a payment proof for another tenant's payment request: `404`.
