# 11 — Development Roadmap, Risks & Recommendations

## 1. Delivery strategy

The prompt's phases (§17) are kept as the *labels*, but I recommend one deliberate deviation in sequencing.

**Prompt order:** Phase 3 Flutter foundation → Phases 4–6 role features → Phase 7 backend integration.

**Recommended order:** each feature is a **vertical slice** — contract → API + tests → Flutter screen against the real API — instead of building three roles of UI against fixtures and integrating at Phase 7. Reasons:

- Fixture-shaped UI is the single most common cause of rework in this exact stack: pagination, error codes, masked fields and capability-driven UI look different against a real API.
- Permission and isolation behaviour (§13) cannot be demonstrated in a fixture build, so "Phase 8 role testing" would be the first time anyone checks the product's central promise.
- A vertical slice is demoable weekly, which is how a stakeholder (you) can course-correct cheaply.

If you prefer strict prompt order, nothing in this architecture breaks; it just means Phase 7 becomes a rewrite-heavy integration phase. Flagging it rather than silently reordering.

## 2. Phases, deliverables, exit criteria

Estimates assume a team of **1 senior Flutter dev + 1 senior backend dev + 1 part-time designer/QA**, 1-week granularity, no dedicated DevOps. A solo developer should roughly double these.

| Phase | Weeks | Deliverables | Exit criteria |
|---|---|---|---|
| **0. Foundation & infra** | 2 | monorepo, docker-compose (Postgres/Redis/MinIO), CI (lint, test, build), env schema, OpenAPI scaffold, design tokens + component gallery, Flutter project with 3 empty shells + router + ARB ar/en | `make up` gives a working local stack; app runs with 3 shells switching by a mocked session; CI green |
| **1. Architecture** | *(done)* | this package | your approval |
| **2. Design system & UX** | 2 (overlaps 0) | tokens, components, 12 key-screen mockups, account selection + auth screens designed | components built and reviewed in the gallery; RTL goldens passing |
| **3. Auth & accounts vertical slice** | 3 | `auth` + `users` modules, OTP + SMS adapter (local logger impl), JWT/refresh/rotation, activation flow, admin account creation endpoint, admin login, Flutter splash/onboarding/select-role/login/signup/OTP/activation/change-password + session controller + guard | a freelancer can register and land on an (empty) dashboard; an admin can create a restaurant account and its owner can activate and log in; guard matrix tests pass |
| **4. Freelancer** | 4 | profiles/skills/experience/education/documents, media upload, job feed + search + facets + saved + apply + withdraw + timeline, dashboard, notifications inbox + FCM, support tickets | journey 1 & 2 in doc 02 pass end-to-end on a device; CV URL privacy tests pass |
| **5. Restaurant** | 5 | business profile + branches + locked fields, jobs CRUD + publish lifecycle + limits, applicant pipeline + notes + interviews, supplier directory + contact tracking, analytics, dashboard | journey 3–6 pass; restaurant cannot see a foreign applicant (404); limit enforcement verified |
| **6. Supplier** | 4 | supplier profile + coverage, products + images + moderation statuses, catalog management UI, analytics, dashboard | journey 8 passes; product appears in restaurant directory only after approval |
| **7. Billing** | 2 | plans/features, subscription lifecycle + expiry job, payment requests + proof upload + admin review, paywall/upgrade UI, status banners | journeys 5 and 9 pass; reconciliation query matches; no price literal in Dart |
| **8. Admin dashboard** | 4 | Next.js, admin auth, restaurants/suppliers/freelancers, accounts + activation, plans, payments queue, moderation, catalogue, tickets, reports, audit viewer, platform config | an operator can onboard a business end-to-end without SQL access — this is the real gate |
| **9. Hardening & testing** | 3 | isolation suite, auth suite, RTL/L10n suite, performance passes, accessibility, error-state audit, seed data | all §17 Phase 8 suites green; p95 targets met on a mid-range device |
| **10. Release** | 2 | signed AAB/APK, app icon + splash, store listing (ar/en), privacy policy + data-safety form, deployment runbook, backup/restore drill | internal testers complete the 3 journeys; Play review submitted |

**Total: ~28 weeks elapsed** (≈ 26 person-weeks of feature work plus buffers) for the full scope in the prompt. A credible *first* release is achievable at the end of **Phase 7 (~week 20)** if the admin dashboard is temporarily replaced by a thin internal tool (see §4).

### Critical path and parallelisation

- Phase 3 blocks everything: the guard, session controller and generated client are shared by all roles.
- Phases 4, 5 and 6 are independent after Phase 3 and can run in parallel if a second Flutter dev exists; the backend must still land Phase 5's applicant pipeline before Phase 4's status timeline can be tested.
- Phase 8 (admin) can start after Phase 3 for account creation, and should start earlier than its slot if the operator workflow is needed for pilot onboarding.
- Billing (7) depends on both restaurant and supplier profiles existing; don't pull it forward.

## 3. Definition of done (per feature, not per phase)

A feature is done when: contract merged → API + authz + isolation tests → Flutter screen with loading/error/empty/blocked states in **both** locales → RTL golden → error codes surfaced with the right copy → analytics event (if it has one) → audit log (if it mutates) → reviewed against the design system → no hardcoded strings or prices. "Screen renders" is not done.

## 4. Scope cut for a first release

If the goal is a pilot in Tanta sooner, ship Phases 0–7 with these deferrals:

| Defer | Why it's safe to defer |
|---|---|
| Supplier analytics trends (`analytics.advanced`) | counters on the dashboard are enough for a first cohort |
| Advanced applicant filters | job + status filters cover most recruiting |
| Featured/promoted placements | requires liquidity to be meaningful |
| Interview scheduling | a phone call works; the record can be added later without schema pain (table exists, endpoint hidden) |
| Full admin dashboard | replace with a small internal console for accounts + payments only |
| iOS build | target Android first in this market |
| Notifications preferences granularity | keep push on/off |

Do **not** defer: isolation tests, CV privacy, capability enforcement, RTL, or the audit log. Those are load-bearing for trust and expensive to retrofit.

## 5. Technical risks

| # | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| R1 | **SMS/OTP delivery is unreliable or expensive in Egypt.** Registration dies at the OTP screen; users churn silently. | High | High | Provider-agnostic adapter from day 1; measure send → verify funnel; WhatsApp/voice fallback; per-IP/phone ceilings to stop credit burn; local vendor with sender-ID registration rather than a global default |
| R2 | **Cold start.** No jobs → no freelancers → no restaurants → no suppliers. | High | High | Seed with 20–30 real Tanta businesses before launch (admin-created, which the architecture already supports); supplier directory is useful with 10 suppliers; "new jobs near you" email/SMS digest; do not ship a marketplace with empty screens |
| R3 | **Fake or edited payment receipts.** Manual review with no gateway is the weakest link in the money path. | Medium | High | Compare amount to plan price at submission; require transfer reference; duplicate-reference flag; audit trail; spot-check with the bank statement; approve only from a second admin account in production |
| R4 | **Cross-tenant data leak** (an applicant's CV shown to the wrong restaurant). | Medium | Critical | Three enforcement layers (capability, tenant scope, RLS), a dedicated isolation test suite, short-lived signed URLs, per-mint audit, and a code review rule that no admin-scoped repository is imported by feature modules |
| R5 | **Play Store policy friction** for a jobs app: data-safety declarations, account-deletion requirement, background location if ever added. | Medium | Medium | Ship an in-app account deletion path (soft deactivate + erasure request), accurate data-safety form, no background location, privacy policy in Arabic + English, content rating for user-generated job listings |
| R6 | **Subscription expiry punishes freelancers.** A restaurant lapses; its live jobs and applicant decisions freeze, hurting job seekers who applied. | Medium | Medium | Decisions remain allowed after expiry; published jobs stay visible; 7/3/1-day warnings; grace window; admin can extend without payment |
| R7 | **Manual payments have no refund ledger.** Disputes, partial payments, and upgrades become accounting guesswork. | High | Medium | Record every decision with an amount and a note; reconciliation query; export for the accountant; plan a ledger table before scale, not after |
| R8 | **Arabic RTL quality drift.** Mixed-direction strings, clipped text, mirrored icons, Latin digits where Arabic-Indic are expected (or vice versa). | High | Medium | Directional-only APIs, ARB-only strings with a lint, dual-locale goldens, 1.3× text-scale tests, one Arabic-speaking reviewer on every UI PR |
| R9 | **One codebase, three experiences becomes three apps in one repo.** Divergent shells, duplicated state, bloated `shared`. | Medium | High | Shell-per-role with shared components only when 2+ roles use them; capability-driven UI rather than role conditionals inside widgets; feature folders own their routes; a review rule against `if (role == ...)` in shared widgets |
| R10 | **Backend/API drift from the app** as endpoints evolve. | Medium | Medium | OpenAPI-first with generated clients and a contract test in CI |
| R11 | **Low-end Android performance.** 2-column product grids, large images, long Arabic lists on 2 GB RAM phones. | Medium | Medium | WebP + `cacheWidth`, list virtualization, no heavy blur/shadow, skeleton loaders, measure on a real low-end device from Phase 4, not at release |
| R12 | **Push notifications unreliable** (Doze, OEM battery managers common in this market). | High | Medium | Server-owned inbox, badge from API, resync on resume, never rely on a push for a state change |
| R13 | **Admin dashboard scope creep** — it is a second product with 40 endpoints. | High | High | Timebox Phase 8; build the operator's daily loop first (create account, review payment, moderate product); everything else is read-only tables |
| R14 | **Personal data protection compliance.** CVs, phone numbers and IDs are sensitive; Egypt's data-protection framework (Law 151/2020) imposes consent, purpose limitation and deletion duties. | Medium | High | Lawful basis + consent at signup, documented retention, deletion/anonymisation job, access audit, data minimisation (never ask for a national ID in v1), legal counsel review before launch — treat this as a checklist item, not a paragraph |
| R15 | **Fraudulent or illegal job postings** on a new marketplace. | Medium | High | Business verification before publishing (admin-controlled flag), reporting flow, fast takedown, optional pre-moderation flag (O3), no advance-fee language in listings and a report category for it |
| R16 | **Credential/link leakage via sharing.** A restaurant forwards a CV link; a candidate shares an activation link. | Medium | Medium | Short TTLs, single-use tokens, binding to recipient where possible, revocation on role change |
| R17 | **Operational blindness.** Nobody notices OTP or payment approval failures until users complain. | Medium | Medium | Dashboards and alerts from Phase 3 (see architecture §9), not "later" |
| R18 | **Scope is genuinely large** for the stated team size. | High | High | The phase plan and §4 cut list exist for this reason; approve a release scope explicitly rather than discovering it in month five |

## 6. Recommendations

1. **Approve a first-release scope, not the whole prompt.** Phases 0–7 with a thin internal console is a real product; Phases 8–10 complete it.
2. **Fix the SMS provider before Phase 3 starts.** It is the one external dependency with no fallback that the code cannot paper over.
3. **Recruit the first 20 restaurants and 10 suppliers manually** through the admin path. The closed-signup rule is an advantage here: you can curate quality, which a marketplace's first month needs more than growth.
4. **Treat the isolation test suite as a release blocker**, not a nice-to-have. One leaked CV in a small city is a reputational event, and Tanta is a small city.
5. **Keep the supplier directory genuinely free of transactions.** The moment a cart appears, you inherit order disputes, delivery, and payment reconciliation you did not budget for.
6. **Instrument the OTP and payment funnels from day one.** They are the two places where silent failure costs real money.
7. **Do not add a "talent search" for restaurants.** It is the most requested feature that would convert this into a personal-data business; if it is ever added, it needs explicit candidate opt-in.
8. **Ship Arabic-first and review it with native speakers.** English is a translation; the product's credibility in Tanta rests on the Arabic reading like it was written there.

## 7. What I need from you to start Phase 0–3

1. Approval of this architecture, or corrections to §3 "assumptions" in [README.md](README.md).
2. Decisions on O1 (SMS provider/account), O3 (job moderation on/off), O5 (candidate contact policy).
3. Brand assets if they exist (name, logo, colors) — otherwise I proceed with the token palette in [10-design-system.md](10-design-system.md) as a placeholder.
4. Confirmation of the repository name and whether `apps/mobile`, `apps/api`, `apps/admin` in one monorepo is acceptable.
