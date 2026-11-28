# 08 — API Contracts

This document is the **endpoint register** required by §19(8) and §18(16). It is also the source for `packages/api-contracts/openapi.yaml`, from which the Dart and TypeScript clients are generated. An endpoint that is not in this table does not exist.

## 1. Conventions

| Concern | Decision |
|---|---|
| Base path | `/api/v1` — version in the path, breaking changes get `/v2`; additive fields never require a bump |
| Auth | `Authorization: Bearer <access>`, 15-min access token; refresh via `POST /v1/auth/refresh` |
| Content type | `application/json` except uploads (presigned `PUT` direct to storage) |
| IDs | opaque prefixed strings (`job_01J…`); clients never parse them |
| Timestamps | ISO-8601 UTC (`2026-11-01T09:30:00Z`); the app formats in `Africa/Cairo` |
| Money | `{ "amountMinor": 150000, "currency": "EGP" }` — never a float, never a preformatted string |
| Pagination | cursor-based: `?limit=20&cursor=…` → `{ data: [...], page: { nextCursor, hasMore } }`; offset paging only for admin tables |
| Sorting | `?sort=recent|relevant|nearest` (whitelisted per endpoint) |
| Filtering | repeated query params (`?categoryId=a&categoryId=b`) for sets; ranges as `minSalary`/`maxSalary` in minor units |
| Idempotency | `Idempotency-Key` header required on `POST` that create money or hiring records (applications, payment requests, tickets) |
| Locale | `Accept-Language: ar|en`; also honoured from the user profile; affects `message`/`messageAr` and enum display labels |
| Errors | single envelope (below), stable machine `code`, localized messages, `requestId` |
| Rate limits | `X-RateLimit-*` headers; `429` carries `Retry-After` |
| Caching | `ETag` on public lookups and the job feed; `Cache-Control: private, no-store` on anything personalized |
| Deprecation | `Sunset` header + `Deprecation` flag, minimum one app release before removal |
| Audit | every mutating endpoint writes `audit_logs`; document URL mints are audited separately |

**Error envelope**

```json
{
  "error": {
    "code": "SUBSCRIPTION_LIMIT_REACHED",
    "message": "You have reached the job post limit for your plan.",
    "messageAr": "لقد وصلت إلى الحد الأقصى للوظائف في خطتك الحالية.",
    "details": { "limit": 5, "used": 5 },
    "requestId": "01J9Z6…"
  }
}
```

**Error code families**

| Family | Examples |
|---|---|
| `AUTH_*` | `AUTH_INVALID_CREDENTIALS`, `AUTH_TOKEN_EXPIRED`, `AUTH_REFRESH_REUSED`, `AUTH_OTP_INVALID`, `AUTH_OTP_LOCKED`, `AUTH_ACTIVATION_EXPIRED`, `AUTH_PASSWORD_CHANGE_REQUIRED` |
| `ACCOUNT_*` | `ACCOUNT_TYPE_MISMATCH`, `ACCOUNT_SUSPENDED`, `ACCOUNT_DEACTIVATED`, `ACCOUNT_NOT_ACTIVE` |
| `FORBIDDEN` / `ROLE_FORBIDDEN` | capability missing, wrong principal |
| `NOT_FOUND` | also returned for cross-tenant access (never `403` on inaccessible-by-design records — no existence oracle) |
| `VALIDATION_*` | `VALIDATION_FAILED` (field map in `details`), `FIELD_LOCKED` |
| `STATE_*` | `STATE_INVALID_TRANSITION`, `STATE_ALREADY_APPLIED`, `STATE_WITHDRAW_NOT_ALLOWED`, `STATE_JOB_CLOSED` |
| `SUBSCRIPTION_*` | `SUBSCRIPTION_REQUIRED`, `SUBSCRIPTION_LIMIT_REACHED`, `SUBSCRIPTION_EXPIRED` |
| `UPLOAD_*` | `UPLOAD_TYPE_NOT_ALLOWED`, `UPLOAD_TOO_LARGE`, `UPLOAD_SCAN_FAILED` |
| `RATE_LIMITED` | throttling |
| `INTERNAL` | never returns stack traces or SQL |

## 2. Public / shared endpoints

| Method | Path | Who | Purpose |
|---|---|---|---|
| GET | `/app/config` | anon | public config: min/latest app version, payment instructions, support channels, feature flags, SLA copy |
| GET | `/lookups/governorates` | anon | 27 governorates |
| GET | `/lookups/cities?governorateId=` | anon | cities, Tanta default |
| GET | `/lookups/skills?q=&limit=` | anon | skill search for chips |
| GET | `/lookups/job-categories` | anon | categories + icons |
| GET | `/lookups/product-categories` | anon | tree of product categories |
| GET | `/lookups/business-categories?audience=` | anon | restaurant/supplier categories |
| GET | `/lookups/faq?audience=` | anon | public FAQ (also `/support/faq` when authenticated) |

Lookups are cached aggressively (`ETag`, 24 h) and versioned by `updatedAt`, since they change rarely.

## 3. Authentication

| Method | Path | Auth | Notes |
|---|---|---|---|
| POST | `/auth/freelancer/register` | anon | only self-serve registration in the system |
| POST | `/auth/register/verify-otp` | anon | returns tokens + session |
| POST | `/auth/register/resend-otp` | anon | 60 s cooldown, 5/hour/phone |
| POST | `/auth/login` | anon | `{identifier, password, accountTypeHint, device}` |
| POST | `/auth/refresh` | refresh token in body | rotation; reuse → family revoke |
| POST | `/auth/logout` | access | revokes this session |
| POST | `/auth/logout-all` | access | bumps `pep`, revokes all sessions |
| GET | `/auth/session` | access | **the entitlement payload** (§10 of doc 03) |
| POST | `/auth/password/forgot` | anon | always `202` |
| POST | `/auth/password/reset` | anon | token or phone+code, single use |
| POST | `/auth/password/change` | access | current + new password |
| POST | `/auth/activation/verify` | anon | admin-issued token |
| POST | `/auth/activation/set-password` | anon | completes activation |
| POST | `/auth/phone/change/request` | access | OTP to new number |
| POST | `/auth/phone/change/confirm` | access | commits change, bumps `pep` |
| GET | `/users/me` | any | profile + locale + status |
| PATCH | `/users/me` | any | `{fullName?, locale?, avatarMediaId?}` — `accountType` rejected by whitelist |
| DELETE | `/users/me` | any | deactivate own account (soft) |
| POST | `/devices` | any | register `{deviceKey, platform, model, appVersion, fcmToken}` |
| PATCH | `/devices/{deviceKey}` | any | refresh FCM token / app version |
| DELETE | `/devices/{deviceKey}` | any | unregister |

### `POST /auth/freelancer/register` — request/response

```json
// request
{ "fullName": "أحمد محمد", "phone": "01012345678", "email": "ahmed@example.com",
  "password": "••••••••", "cityId": "cty_tanta", "acceptedTerms": true }

// 201
{ "verificationId": "ver_01J…", "phoneMasked": "0101•••678", "resendAfterSeconds": 60 }
```

### `POST /auth/login` — request/response

```json
// request
{ "identifier": "01012345678", "password": "••••••••", "accountTypeHint": "RESTAURANT",
  "device": { "deviceKey": "…uuid…", "platform": "android", "model": "SM-A546E",
              "appVersion": "1.0.0", "fcmToken": "…" } }

// 200
{ "accessToken": "eyJ…", "refreshToken": "…", "expiresInSeconds": 900,
  "mustChangePassword": false,
  "session": { "user": {...}, "business": {...}, "subscription": {...},
               "capabilities": ["jobs.publish", "applicants.view"], "limits": {...} } }
```

## 4. Freelancer

| Method | Path | Capability | Purpose |
|---|---|---|---|
| GET | `/freelancer/me` | `profile.edit` | full profile: personal, preferences, skills, education, experience, certificates, documents |
| PATCH | `/freelancer/me` | `profile.edit` | personal + preferences (partial) |
| GET | `/freelancer/me/completeness` | `profile.edit` | percentage + ordered missing items with deep links |
| PUT | `/freelancer/me/skills` | `profile.edit` | replace set `{skillIds:[], custom:[]}` |
| GET/POST | `/freelancer/me/experiences` | `profile.edit` | list / create |
| PATCH/DELETE | `/freelancer/me/experiences/{id}` | `profile.edit` | update / delete (own only) |
| GET/POST | `/freelancer/me/education` | `profile.edit` | list / create |
| PATCH/DELETE | `/freelancer/me/education/{id}` | `profile.edit` | — |
| GET/POST | `/freelancer/me/certificates` | `profile.edit` | optional media attachment |
| DELETE | `/freelancer/me/certificates/{id}` | `profile.edit` | — |
| GET/POST | `/freelancer/me/documents` | `documents.manage` | list / attach an uploaded `mediaId` with `kind` |
| PATCH | `/freelancer/me/documents/{id}` | `documents.manage` | rename / set default CV |
| DELETE | `/freelancer/me/documents/{id}` | `documents.manage` | soft delete |
| GET | `/freelancer/me/saved-jobs` | `jobs.save` | paginated saved jobs |
| GET | `/freelancer/me/applications` | `jobs.apply` | filter by status, job, date |
| GET | `/freelancer/me/applications/{id}` | `jobs.apply` | detail + status timeline + interview |
| GET | `/freelancer/me/applications/summary` | `jobs.apply` | counts per status for dashboard chips |

## 5. Jobs (freelancer-facing) and applications

| Method | Path | Capability | Purpose |
|---|---|---|---|
| GET | `/jobs` | anon or `jobs.browse` | feed with filters + sort + cursor |
| GET | `/jobs/{id}` | anon or `jobs.browse` | detail; includes `hasApplied`, `isSaved` when authenticated |
| GET | `/jobs/recommended` | `jobs.browse` | personalised by categories/skills/city |
| GET | `/jobs/nearby?lat=&lng=&radiusKm=` | `jobs.browse` | by distance |
| GET | `/jobs/facets` | `jobs.browse` | available filter values + counts (drives filter UI) |
| POST | `/jobs/{id}/save` | `jobs.save` | idempotent save |
| DELETE | `/jobs/{id}/save` | `jobs.save` | unsave |
| POST | `/jobs/{id}/report` | `jobs.report` | `{reasonCode, note?}` |
| POST | `/jobs/{id}/applications` | `jobs.apply` | **apply**, requires `Idempotency-Key` |
| POST | `/applications/{id}/withdraw` | `jobs.withdraw` | allowed only in NEW/UNDER_REVIEW |
| GET | `/applications/{id}` | `jobs.apply` | own application timeline |

### Feed item shape (what the list screen needs, nothing more)

```json
{
  "id": "job_01J…", "title": "كاشير", "category": { "id": "…", "nameAr": "مطاعم" },
  "business": { "id": "res_…", "name": "كافيه الأصيل", "logoUrl": "…", "verified": true },
  "city": { "id": "cty_tanta", "nameAr": "طنطا" },
  "employmentType": "FULL_TIME", "shiftType": "EVENING",
  "salary": { "amountMinor": 600000, "currency": "EGP", "period": "MONTH", "negotiable": false },
  "publishedAt": "2026-10-30T08:00:00Z", "deadline": "2026-11-20T00:00:00Z",
  "vacancies": 2, "isFeatured": false,
  "hasApplied": true, "isSaved": false,
  "matchScore": null
}
```

`matchScore` is intentionally null in v1 unless a relevance model exists; the UI must not display an invented "98% match".

### `POST /jobs/{id}/applications`

```json
// request  (Idempotency-Key: 6f1c… header)
{ "cvMediaId": "med_…", "coverNote": "لدي خبرة سنتين في الكاشير",
  "shareProfile": true }

// 201
{ "id": "app_01J…", "status": "NEW", "appliedAt": "2026-11-01T09:31:00Z" }

// 409 when already applied
{ "error": { "code": "STATE_ALREADY_APPLIED", "message": "You already applied to this job." } }
```

The server stores `profile_snapshot` at submit time (desired title, years, skills, experience summary, CV id) so later profile edits do not rewrite history. The restaurant receives the snapshot **and** a link to the live profile.

## 6. Restaurant

| Method | Path | Capability | Purpose |
|---|---|---|---|
| GET | `/restaurant/me` | `business.profile.edit` | business profile + branches + locked-field registry |
| PATCH | `/restaurant/me` | `business.profile.edit` | editable subset only; locked → `422 FIELD_LOCKED` |
| GET/POST | `/restaurant/me/branches` | `business.branches.manage` | list / create |
| PATCH/DELETE | `/restaurant/me/branches/{id}` | `business.branches.manage` | — |
| GET | `/restaurant/dashboard` | authenticated restaurant | KPIs, subscription card, recent activity, setup checklist |
| GET | `/restaurant/jobs` | `jobs.manage` | `?status=DRAFT\|PUBLISHED\|CLOSED\|EXPIRED\|ARCHIVED\|ALL&q=&limit=&offset=` → rows + counts (total/published/draft/closed/archived/applicants/newApplicants) |
| POST | `/restaurant/jobs` | `jobs.create` | create `{...jobFields, status: 'DRAFT'\|'PUBLISHED'}` — defaults to DRAFT; publishing validates the full body |
| GET | `/restaurant/jobs/{id}` | `jobs.manage` | owner view incl. `applicantsCount`, `lockedFields`, `canEdit/canPublish/canClose/canArchive` |
| PATCH | `/restaurant/jobs/{id}` | `jobs.manage` | partial edit; after the first application the locked fields answer `409 JOB_LOCKED_AFTER_APPLICATIONS` with `lockedFields` |
| DELETE | `/restaurant/jobs/{id}` | `jobs.manage` | archives (`status=ARCHIVED`); the record and its applications stay |
| POST | `/restaurant/jobs/{id}/publish` | `jobs.publish` | DRAFT/CLOSED → PUBLISHED, validates completeness |
| POST | `/restaurant/jobs/{id}/close` | `jobs.manage` | PUBLISHED → CLOSED (terminal for new applications); re-open with `/publish` |
| POST | `/restaurant/jobs/{id}/duplicate` | `jobs.create` | new DRAFT copy; the source is untouched |
| GET | `/restaurant/jobs/{id}/applicants` | `applicants.view` | `?status=&q=&limit=&offset=` → cards + per-status counts |
| GET | `/restaurant/applicants` | `applicants.view` | across jobs, with filters (job, status, experience, skills, date) |
| GET | `/restaurant/applicants/{id}` | `applicants.view` | `snapshot` (frozen at apply) + `current` (live profile) + documents + `allowedTransitions` |
| GET | `/restaurant/applicants/{id}/cv-url` | `applicants.cv.download` | mints a 5-min signed URL, audits |
| PATCH | `/restaurant/applicants/{id}/status` | `applicants.decide` | `{status, reason?}` — rejected with `409 INVALID_STATUS_TRANSITION` + `allowed[]` when the move is not in the state machine |
| GET/POST | `/restaurant/applicants/{id}/notes` | `applicants.notes` | internal notes |
| GET | `/restaurant/applicants/{id}/interviews` | `applicants.interview` | — |
| POST | `/restaurant/applicants/{id}/interviews` | `applicants.interview` | schedule (optional extension, not part of v1; app status stays `CONTACTED`) |
| GET | `/restaurant/interviews` | `applicants.interview` | upcoming / past |
| PATCH | `/restaurant/interviews/{id}` | `applicants.interview` | reschedule / note |
| POST | `/restaurant/interviews/{id}/cancel` | `applicants.interview` | notifies candidate |
| GET | `/restaurant/suppliers` | `directory.browse` | search + category + city filters, featured first |
| GET | `/restaurant/suppliers/{id}` | `directory.browse` | public projection + contact channels |
| GET | `/restaurant/suppliers/{id}/products` | `directory.browse` | published products, paginated |
| GET | `/restaurant/suppliers/{id}/products/{productId}` | `directory.browse` | product detail |
| POST | `/restaurant/suppliers/{id}/contact-events` | `directory.browse` | `{channel: PHONE|WHATSAPP}` → tracked analytics event |
| GET | `/restaurant/analytics/overview` | `analytics.restaurant.view` | totals + deltas |
| GET | `/restaurant/analytics/jobs` | `analytics.advanced` | per-job applicants/interviews/conversion |
| GET | `/restaurant/analytics/monthly` | `analytics.advanced` | 12-month series |

### `POST /restaurant/jobs` — body

```json
{
  "title": "كاشير",
  "categoryId": "jcat_fnb",
  "branchId": "br_…",
  "vacancies": 2,
  "description": "…",
  "responsibilities": "…",
  "requirements": "…",
  "skillIds": ["skl_pos", "skl_cash"],
  "minExperienceYears": 1,
  "educationLevel": "ANY",
  "employmentType": "FULL_TIME",
  "shiftType": "EVENING",
  "workingHours": "6pm – 2am",
  "salary": { "min": 500000, "max": 700000, "period": "MONTH", "negotiable": false },
  "benefits": "وجبة + مواصلات",
  "cityId": "cty_tanta",
  "location": { "lat": 30.7885, "lng": 31.0019 },
  "applicationDeadline": "2026-11-20T00:00:00Z",
  "requiredDocuments": ["CV"]
}
```

`publish` response on quota failure:

```json
{ "error": { "code": "SUBSCRIPTION_LIMIT_REACHED",
  "message": "Your plan allows 5 active job posts. You have 5.",
  "messageAr": "خطتك تسمح بـ 5 وظائف منشورة. لديك 5 حالياً.",
  "details": { "limit": 5, "used": 5, "upgradePlans": ["PRO","PREMIUM"] } } }
```

## 7. Supplier

| Method | Path | Capability | Purpose |
|---|---|---|---|
| GET | `/supplier/me` | `supplier.profile.edit` | profile + coverage + categories + locked fields |
| PATCH | `/supplier/me` | `supplier.profile.edit` | editable subset |
| PUT | `/supplier/me/coverage` | `supplier.coverage.manage` | replace city set |
| GET | `/supplier/dashboard` | authenticated supplier | KPIs, verification, subscription, quick actions |
| GET | `/supplier/products` | authenticated supplier | filters: status, availability, category, search |
| POST | `/supplier/products` | `products.manage` | create draft; limit check deferred to submit |
| GET | `/supplier/products/{id}` | authenticated supplier | owner view (incl. rejection reason) |
| PATCH | `/supplier/products/{id}` | `products.manage` | edit |
| DELETE | `/supplier/products/{id}` | `products.manage` | soft delete (only DRAFT/REJECTED/HIDDEN) |
| POST | `/supplier/products/{id}/submit` | `products.publish` | DRAFT/REJECTED → PENDING_REVIEW |
| POST | `/supplier/products/{id}/hide` | `products.manage` | PUBLISHED → HIDDEN |
| POST | `/supplier/products/{id}/unhide` | `products.publish` | HIDDEN → PUBLISHED |
| POST | `/supplier/products/{id}/availability` | `products.manage` | `{availability: AVAILABLE|OUT_OF_STOCK}` |
| POST | `/supplier/products/{id}/images` | `products.manage` | attach `mediaId`, `isMain` |
| PATCH | `/supplier/products/{id}/images/order` | `products.manage` | reorder + set main |
| DELETE | `/supplier/products/{id}/images/{imageId}` | `products.manage` | — |
| GET | `/supplier/analytics/overview` | `analytics.supplier.view` | views, phone/WhatsApp clicks |
| GET | `/supplier/analytics/products` | `analytics.advanced` | per-product performance |
| GET | `/supplier/analytics/monthly` | `analytics.advanced` | 12-month series |

## 8. Billing (shared by restaurant and supplier)

| Method | Path | Capability | Purpose |
|---|---|---|---|
| GET | `/billing/plans?audience=RESTAURANT` | anon/any | plans + feature matrix + prices (server-driven) |
| GET | `/billing/subscription` | `subscription.view` | current plan, dates, days remaining, status, limits in use |
| GET | `/billing/subscription/history` | `subscription.view` | past periods and admin assignments |
| GET | `/billing/payment-instructions?planId=` | `subscription.payment.submit` | transfer details, reference format, SLA copy — from `app_config` |
| POST | `/billing/payment-requests` | `subscription.payment.submit` | requires `Idempotency-Key` |
| GET | `/billing/payment-requests` | `subscription.view` | own tenant's history |
| GET | `/billing/payment-requests/{id}` | `subscription.view` | status timeline + decision reason |
| POST | `/billing/payment-requests/{id}/proofs` | `subscription.payment.submit` | attach uploaded media ids |
| POST | `/billing/payment-requests/{id}/cancel` | `subscription.payment.submit` | only while PENDING |
| POST | `/billing/payment-requests/{id}/resubmit` | `subscription.payment.submit` | after REJECTED, creates a linked request |

```json
// POST /billing/payment-requests  (Idempotency-Key: 9ab…)
{ "planId": "plan_pro_rest", "amountMinor": 1200000, "currency": "EGP",
  "method": "BANK_TRANSFER", "reference": "TRX-88213",
  "proofMediaIds": ["med_…"] }

// 201
{ "id": "pay_01J…", "status": "PENDING", "submittedAt": "…",
  "slaHours": 24, "nextStepsAr": "سيتم مراجعة الإيصال خلال يوم عمل." }
```

## 9. Notifications, support, reports, media

| Method | Path | Capability | Purpose |
|---|---|---|---|
| GET | `/notifications` | any | grouped inbox, `?unread=true`, cursor |
| GET | `/notifications/unread-count` | any | badge |
| POST | `/notifications/{id}/read` | any | idempotent |
| POST | `/notifications/read-all` | any | idempotent |
| GET/PATCH | `/notifications/preferences` | any | per-category push/in-app toggles |
| GET | `/support/faq` | any | localized FAQ |
| GET/POST | `/support/tickets` | `support.tickets` | list / create (auto-stamps account type + tenant) |
| GET | `/support/tickets/{id}` | `support.tickets` | thread |
| POST | `/support/tickets/{id}/messages` | `support.tickets` | reply |
| POST | `/support/tickets/{id}/close` | `support.tickets` | close own ticket |
| POST | `/reports` | any | report a job/product/supplier/restaurant/user |
| POST | `/media/uploads` | any | presign: `{purpose, contentType, sizeBytes, checksum}` |
| POST | `/media/uploads/{id}/complete` | any | finalize + scan |
| GET | `/media/{id}/url` | owner or authorized | mint signed URL (audited) |
| DELETE | `/media/{id}` | owner | delete unused asset |

## 10. Admin endpoints (Next.js only)

All under `/v1/admin`, all require `ADMIN`, all audited.

| Method | Path | Purpose |
|---|---|---|
| POST | `/admin/auth/login` | admin login (email + password + TOTP when enabled) |
| GET | `/admin/overview` | platform KPIs |
| GET/POST | `/admin/restaurants` | list/create business records |
| GET/PATCH | `/admin/restaurants/{id}` | edit, verification toggle, status |
| POST | `/admin/accounts` | **the only way to create restaurant/supplier logins** (§6 of doc 03) |
| POST | `/admin/accounts/{id}/reinvite` | new activation token |
| POST | `/admin/accounts/{id}/reset-password` | force reset (emails/SMS a token) |
| POST | `/admin/accounts/{id}/suspend` \| `/reinstate` | status control with reason |
| POST | `/admin/accounts/{id}/role` | change member role inside the business |
| GET/POST | `/admin/suppliers` | list/create |
| GET/PATCH | `/admin/suppliers/{id}` | edit, verify, feature |
| GET | `/admin/freelancers` | search, view, suspend |
| GET | `/admin/freelancers/{id}` | profile + documents (with audit) |
| GET | `/admin/jobs` | all jobs, filters |
| POST | `/admin/jobs/{id}/force-close` | moderation |
| GET | `/admin/products?status=PENDING_REVIEW` | moderation queue |
| POST | `/admin/products/{id}/approve` \| `/reject` | with reason |
| GET/POST/PATCH | `/admin/plans`, `/admin/plans/{id}`, `/admin/plans/{id}/features` | plan & feature matrix CRUD |
| POST | `/admin/subscriptions` | assign/extend/suspend a plan for a tenant |
| GET | `/admin/payments?status=` | review queue |
| GET | `/admin/payments/{id}/proof-url` | signed URL, audited |
| POST | `/admin/payments/{id}/approve` \| `/reject` | activates/extends subscription |
| CRUD | `/admin/categories/*`, `/admin/skills/*`, `/admin/cities/*`, `/admin/faq/*` | catalogue management |
| GET/PATCH | `/admin/config` | versions, payment instructions, SLA, flags |
| GET | `/admin/tickets`, `/admin/tickets/{id}`, POST reply | support inbox |
| GET | `/admin/reports`, POST `/admin/reports/{id}/resolve` | moderation |
| GET | `/admin/audit-logs` | filter by actor/action/subject/date |
| GET | `/admin/analytics/*` | platform analytics |

## 11. Endpoint tally

| Group | Count |
|---|---|
| Public/lookups | 8 |
| Auth & account | 19 |
| Freelancer | 16 |
| Jobs & applications (freelancer-facing) | 11 |
| Restaurant | 34 |
| Supplier | 17 |
| Billing | 9 |
| Notifications/support/reports/media | 14 |
| Admin | 40 |
| **Total** | **168** |

## 12. As built — recruitment slice

This is the contract the running API actually exposes today. It is narrower than the
target contract above (no education/experience sub-resources, no saved jobs, no
notifications inbox endpoints yet), and the paths differ: `/freelancer/profile`
rather than `/freelancer/me`, `POST /jobs/{id}/apply` rather than
`POST /jobs/{id}/applications`. Both are deliberate for this milestone; the target
shapes remain the goal.

### Freelancer profile and CV

| Method | Path | Guard | Purpose |
|---|---|---|---|
| GET | `/freelancer/profile` | FREELANCER · `profile.edit` | profile + `completenessPct` + current CV |
| PATCH | `/freelancer/profile` | FREELANCER · `profile.edit` | partial update, `.strict()` — unknown fields are a 422 |
| GET | `/freelancer/documents` | FREELANCER · `documents.manage` | own documents |
| POST | `/freelancer/documents` | FREELANCER · `documents.manage` | upload (JSON + base64) |
| DELETE | `/freelancer/documents/{id}` | FREELANCER · `documents.manage` | own document only |
| GET | `/freelancer/documents/{id}/download` | `documents.manage` | own bytes, `private, no-store` |

Upload is JSON rather than multipart so web and mobile share one code path:

```json
{ "kind": "CV", "filename": "cv-ahmed.pdf", "mimeType": "application/pdf", "contentBase64": "JVBERi0x…”" }
```

Rules enforced server-side:

- **5 MB** decoded ceiling (`413 FILE_TOO_LARGE`) and a non-empty check (`422 EMPTY_FILE`).
- Only `application/pdf`, `application/msword` and `.docx` (`422` otherwise).
- One CV per freelancer: a second upload replaces the first, so "download CV" is never ambiguous.
- `completenessPct` is computed from the same fields the apply rule uses: identity,
  headline, a 20+ character bio, skills, years, expected salary, employment types and a CV.

### Apply

| Method | Path | Guard | Purpose |
|---|---|---|---|
| POST | `/jobs/{id}/apply` | FREELANCER · `jobs.apply` | create an application |
| GET | `/freelancer/applications` | FREELANCER · `jobs.withdraw` | own applications with status |
| POST | `/freelancer/applications/{id}/withdraw` | FREELANCER · `jobs.withdraw` | allowed until ACCEPTED/REJECTED |

```json
// request
{ "coverNote": "خبرة سنة في البارista", "cvDocumentId": "doc_…" }

// 201
{ "id": "app_…", "status": "NEW", "createdAt": "…", "job": { "id": "job_…", "title": "باريستا" } }
```

Rejections, in order of evaluation:

| Code | Status | When |
|---|---|---|
| `NOT_FOUND` | 404 | job missing or not PUBLISHED |
| `JOB_CLOSED` | 409 | deadline passed |
| `ALREADY_APPLIED` | 409 | a live application already exists |
| `CV_REQUIRED` | 409 | no CV owned by this freelancer |
| `PROFILE_INCOMPLETE` | 409 | `completenessPct < 60`, returns `{completenessPct, required}` |

### Restaurant inbox

| Method | Path | Guard | Purpose |
|---|---|---|---|
| GET | `/restaurant/applications?jobId=&status=` | RESTAURANT · `applicants.view` | applications to **this** restaurant only |
| GET | `/restaurant/applications/{id}` | RESTAURANT · `applicants.view` | applicant profile, cover note, history |
| GET | `/restaurant/applications/{id}/cv` | RESTAURANT · `applicants.cv.download` | CV bytes, audited |

Another restaurant's application returns **404, not 403**, so the endpoint never
confirms that a record exists. Every CV download writes an
`applicant.cv.downloaded` audit entry.

### Job feed changes

`GET /jobs` now accepts `categoryId`, returns `categories` alongside `data`, resolves
`category.nameAr/nameEn` and `city.nameAr/nameEn`, and computes `hasApplied` for the
caller. `GET /jobs/{id}` adds `application` (or `null`) and `eligibility`
`{hasCv, completenessPct, minCompleteness}` so the app can explain a disabled Apply
button instead of discovering the rule from an error.

### How this is verified

`node scripts/flow-check.mjs` (35 checks) exercises profile → CV upload → apply →
restaurant inbox → CV download, plus the fences: a supplier and a freelancer are both
rejected from the restaurant inbox, and a freelancer cannot use the restaurant CV route.

## 13. Contract workflow

1. Endpoint is added to `packages/api-contracts/openapi.yaml` **first**, with request/response schemas, error codes, and capability annotation.
2. `npm run gen:clients` regenerates Dart + TS clients; CI fails if generated output is stale.
3. NestJS controller implements against the generated types; `@Require('capability')` decorator and DTO validation come from the spec.
4. A contract test asserts the live API response validates against the spec for every endpoint (spectral + runtime validation in CI).
5. Nothing in the app may call a URL built by string concatenation outside the generated client. This is how §18(16) and §18(17) stay true: there is no place for an invented endpoint to hide.

**Not present anywhere in this contract:** password read-back, account-type mutation, restaurant/supplier self-registration, product orders/carts/checkout, cross-tenant talent search, admin actions from the mobile client.
