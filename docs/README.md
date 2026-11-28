# Unified Employment & Supplier Marketplace — Architecture Package

**Status:** Architecture only. No implementation has started (per master prompt §19).
**Prepared for:** review and approval.
**Product:** one Flutter mobile app, three role-based experiences (Freelancer, Restaurant, Supplier), one shared NestJS + PostgreSQL backend, one Next.js admin dashboard.
**Launch market:** Tanta, Gharbia, Egypt. Currency EGP. Primary language Arabic (RTL), secondary English (LTR).

---

## 1. Read in this order

| # | Document | What it answers (§19 item) |
|---|----------|---------------------------|
| 1 | [01-system-architecture.md](01-system-architecture.md) | Complete system architecture (1) |
| 2 | [02-user-journeys.md](02-user-journeys.md) | User journey per account type (2), account creation & auth workflows (3) |
| 3 | [03-auth-and-account-lifecycle.md](03-auth-and-account-lifecycle.md) | Auth workflows, activation, token/session model, OTP (3) |
| 4 | [04-screen-inventory.md](04-screen-inventory.md) | Full screen inventory (4) |
| 5 | [05-navigation.md](05-navigation.md) | Navigation structure, routing and guards (5) |
| 6 | [06-permissions-matrix.md](06-permissions-matrix.md) | Role and permission matrix, capability model (6) |
| 7 | [07-data-model.md](07-data-model.md) | Database entities, ERD, isolation strategy (7) |
| 8 | [08-api-contracts.md](08-api-contracts.md) | Required backend API endpoints + conventions (8) |
| 9 | [09-subscriptions-and-payments.md](09-subscriptions-and-payments.md) | Subscription & manual payment workflows (9) |
| 10 | [10-design-system.md](10-design-system.md) | Design system, Arabic-first typography, RTL rules, component library (Phase 2) |
| 11 | [11-roadmap-and-risks.md](11-roadmap-and-risks.md) | Development roadmap, technical risks, recommendations (10, 11) |

---

## 2. The twelve decisions that shape everything

These are the load-bearing choices. Each is recorded with rationale and rejected alternatives in [01-system-architecture.md](01-system-architecture.md#11-adr-log).

| # | Decision | Why it matters |
|---|----------|----------------|
| D1 | **One binary, one API, one database.** Role is a property of the account, never of the build. | No forked codebases, no duplicated business rules, no "which app do I install" confusion. |
| D2 | **`users.account_type` is immutable and admin-only.** No endpoint exists that changes it. | §13 rule 8. Enforced at DB level with a trigger, not just in a service. |
| D3 | **Restaurant/Supplier accounts are created only by `POST /v1/admin/accounts`.** The mobile app has no create-account route for them. | §2, §18 rules 5–7. Freelancer is the only self-serve signup. |
| D4 | **Capabilities, not roles, drive the UI.** The server returns a resolved `capabilities` + `limits` set with every session. | §18 rules 11–12: nothing about plan limits or permissions is hardcoded in Dart. |
| D5 | **Tenant scope is a column and an enforced filter.** Every tenant row carries `restaurant_id` or `supplier_id`; PostgreSQL RLS backs up the application layer. | §13 rules 1–3, §9. A forgotten `WHERE` cannot leak another business's applicants. |
| D6 | **A business can have multiple login users** (`business_members`) with roles OWNER / MANAGER / RECRUITER or EDITOR / VIEWER. | §2 "authorized business managers", §11 "manage business permissions". |
| D7 | **Admin-locked fields are declared in one registry** (`locked_fields` per entity). | §8.2, §9.2: verification status, ownership and legal identity stay with the administrator; everything else is editable by the business. |
| D8 | **Money and plan configuration live in `subscription_plans` / `plan_features` tables**, resolved server-side. | §18 rule 11: no prices or limits in the client. |
| D9 | **Manual payments only, as a state machine with an append-only event trail.** | §8.9/§9.6: no gateway in v1, but an auditable trail for disputes. |
| D10 | **No marketplace transactions.** Suppliers are discovered and contacted directly; no cart, checkout, order or delivery entities exist. | §8.7 "IMPORTANT". Keeping these out of the schema prevents scope creep later. |
| D11 | **Documents are private by default.** Access is only via short-lived signed URLs minted after an authorization check, and every mint is audited. | §13 rule 10. A CV URL leaked in a chat app must expire. |
| D12 | **Notifications are server-owned records; FCM is only a delivery nudge.** | If a push fails or is disabled, the in-app inbox is still correct. |

---

## 3. What I assumed (correct me before build)

These were under-specified. I picked the reading that satisfies the written rules with the least invention, and flagged each so you can override.

1. **Freelancer signup uses phone + OTP as the identity**, password as a second factor. Email is optional and only used for password recovery when present. Expected cost: SMS per signup and per forgotten password.
2. **Restaurant onboarding is "admin creates → invited user activates"**, not "admin types a password and reads it down the phone". The admin may also set a temporary password for a business with no smartphone-confirmed contact; the user must change it on first login.
3. **A freelancer's phone is verified at registration**, but is not re-verified on every login (device-trust + refresh rotation instead).
4. **Interviews are in-app scheduling records plus notifications**, not calendar integration, video calls, or Google/Outlook sync in v1.
5. **Job applications carry the freelancer's profile snapshot at apply time** (CV document id, experience summary, skills), so later profile edits do not silently rewrite a submitted application. The restaurant still sees the live profile alongside the snapshot.
6. **Plan limits count *active published* job posts** (and published products for suppliers), not drafts. Downgrading below usage does not delete anything; it blocks new publications.
7. **One account = one business.** A person who owns two restaurants gets two logins, or one login invited to two businesses via `business_members`. I recommend the latter and have modelled it.
8. **No admin screens in the mobile app.** Moderation, account creation, payment approval and plan configuration exist only in the Next.js dashboard.
9. **Arabic is the default locale, English is a full translation** — not a partial one. Both are first-class ARB resources from day one.
10. **Supplier product catalogs are public to authenticated restaurants only.** They are not indexed publicly on the open web in v1.
11. **The supplier "Contact" actions are tracked as analytics events** (phone click, WhatsApp click, profile view) because §9.5 requires real backend events.
12. **Deletion is soft** (`deleted_at`) for accounts, jobs, applications, products and documents; audit and financial records are never hard-deleted.

## 4. Open decisions that need your input

| # | Question | Options | My recommendation |
|---|----------|---------|-------------------|
| O1 | SMS/OTP delivery in Egypt | (a) local aggregator with Egyptian sender ID, (b) global provider, (c) WhatsApp OTP first with SMS fallback | (a) as primary because sender-ID registration and local delivery quality matter here, behind a provider-agnostic `SmsProvider` interface so it can be swapped. The service catalog I can query has no SMS provider with documented Egypt coverage, so this needs your account/contract, not a library choice. |
| O2 | Push notifications | FCM only (prompt §5 mandates FCM) | FCM, with iOS APNs later if an iOS build is ever needed. |
| O3 | Do restaurants self-report job posts for moderation, or publish immediately? | (a) immediate publish, (b) review queue | (b) is safer for a new marketplace in a small city — one bad salary-scam post damages trust. I have included a `moderation_status` field but left it **off** by default; switching it on is a config flag, not a code change. |
| O4 | Payment proof review SLA | none stated | Surface an SLA in the UI ("reviewed within 1 business day") and show it from `GET /v1/app/config` so it is not hardcoded. |
| O5 | Recruiter contact policy | phone exposed immediately vs. after shortlisting | §8.5 says "according to platform privacy rules". I default to: **freelancer phone is masked until the restaurant shortlists them**, and the freelancer can opt into "contactable on application" during signup. |
| O6 | Analytics retention | none stated | 24 months of raw events, daily rollups kept indefinitely. |

## 5. What approval unlocks

On approval I build in the order given in [11-roadmap-and-risks.md](11-roadmap-and-risks.md): backend skeleton + auth + the three shells and role routing first, so there is always a runnable, demoable app, then freelancer → restaurant → supplier features.

Nothing in this package commits you to code: if a decision above is wrong, correcting it now costs a paragraph; correcting it after Phase 4 costs a migration.
