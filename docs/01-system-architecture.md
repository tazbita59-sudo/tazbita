# 01 — System Architecture

## 1. System topology

```mermaid
flowchart TB
  subgraph Clients
    M["Unified Flutter app\nAndroid (v1) · iOS (later)\n3 role experiences"]
    A["Next.js Admin Dashboard\nweb · desktop-first"]
  end

  subgraph Edge
    G["API Gateway / Reverse proxy\nTLS · rate limit · request-id"]
  end

  subgraph Backend["NestJS monolith (modular)"]
    AUTH["Auth & Identity\nOTP · JWT · sessions · devices"]
    ACCT["Accounts & Businesses\nfreelancer · restaurant · supplier"]
    JOBS["Recruitment\njobs · applications · interviews"]
    DIRECT["Supplier Directory\nsuppliers · products · categories"]
    BILL["Billing\nplans · subscriptions · manual payments"]
    PLAT["Platform\nnotifications · support · reports · settings"]
    POST["Postgres module/Prisma"]
  end

  subgraph Data
    PG[("PostgreSQL 16\nshared schema + tenant columns + RLS")]
    S3[("S3-compatible object storage\nprivate buckets + signed URLs")]
    RD[("Redis\nOTP · rate limits · jobs queue cache")]
  end

  subgraph External
    SMS["SMS provider (pluggable)"]
    FCM["Firebase Cloud Messaging"]
    MAIL["Transactional email (optional)"]
  end

  M -->|HTTPS /api/v1| G
  A -->|HTTPS /api/v1| G
  G --> AUTH & ACCT & JOBS & DIRECT & BILL & PLAT
  AUTH & ACCT & JOBS & DIRECT & BILL & PLAT --> POST --> PG
  AUTH --> RD
  JOBS --> S3
  DIRECT --> S3
  BILL --> S3
  AUTH --> SMS
  AUTH --> MAIL
  PLAT --> FCM
```

One API surface, one database. The admin dashboard consumes the same `/api/v1` with an `ADMIN` principal — it is a *client of the platform*, not a second backend. That is what makes "restaurants can only be created by an administrator" a single `POST /v1/admin/accounts` endpoint rather than two divergent code paths.

## 2. Repository layout

A monorepo keeps API contracts and generated client code in lockstep.

```
unified-marketplace/
├── apps/
│   ├── mobile/            # Flutter — the ONE unified app
│   ├── api/               # NestJS
│   └── admin/             # Next.js dashboard
├── packages/
│   ├── api-contracts/     # OpenAPI 3.1 spec (single source of truth)
│   ├── api-client-dart/   # generated Dart client (dio-based)
│   └── api-client-ts/     # generated TS client for admin
├── docs/                  # this architecture package
├── infra/                 # docker-compose.local, migrations pipeline, deploy manifests
└── README.md
```

Why generated clients: §18 rule 16 ("do not invent API endpoints without documenting them"). The OpenAPI document is the document. Dart and TS clients are generated from it, so a hand-written path cannot drift into the mobile app.

### Mobile app (feature-based clean architecture)

Follows the structure mandated in §16, with three additions that the three-role requirement forces:

```
apps/mobile/lib/
├── core/
│   ├── networking/        # Dio client, interceptors (auth, retry, tracing), error mapping
│   ├── authentication/    # token store, session controller, guards, activation flows
│   ├── localization/      # ARB resources, locale controller, RTL utilities
│   ├── routing/           # GoRouter config, role shell routers, deep links
│   ├── theme/             # design tokens, typography (Arabic-first), components theme
│   ├── storage/           # secure storage wrapper, preferences, cache
│   └── shared_widgets/    # buttons, cards, empty/error/loading, chips, avatars, OTP field
├── features/
│   ├── onboarding/        # splash → onboarding → welcome
│   ├── account_selection/ # the 3-card entry point
│   ├── freelancer/        # auth, onboarding, dashboard, jobs, applications, saved_jobs, profile
│   ├── restaurant/        # auth, dashboard, business_profile, jobs, applicants,
│   │                      #   interviews, suppliers, subscriptions, analytics
│   ├── supplier/          # auth, dashboard, profile, products, analytics, subscriptions
│   ├── notifications/
│   ├── support/
│   └── settings/          # language, password, legal, about
├── shared/                # cross-feature models & utilities (money, dates, validation)
└── main.dart              # bootstrap only: ProviderScope, DI, runApp. No business logic.
```

Each feature folder is `data/` (remote + local data sources, DTOs), `domain/` (entities, use cases where logic is non-trivial, repository interfaces), `presentation/` (rivers/providers, screens, widgets). DTOs are the generated client types; entities are hand-written and mapped, so a backend field rename breaks at the mapping boundary with a compile error rather than at runtime.

**Core packages:** `flutter_riverpod` (state), `go_router` (navigation + deep links), `dio` (HTTP), `flutter_secure_storage` (tokens), `firebase_messaging` (push), `intl` + `flutter_localizations` + `ar`/`en` ARB, `freezed` + `json_serializable` (models), `image_picker`/`file_picker` + `flutter_image_compress` (uploads), `cached_network_image`, `flutter_map`/`google_maps_flutter` only if a map picker is approved.

Deliberately **not** included in v1: offline write queue, background sync, a local SQL database for the job feed, or a second state-management library. v1 uses in-memory provider caching with short TTLs; the feed is online-only with a "retry" empty state.

### Backend module map

```
apps/api/src/
├── main.ts                    # bootstrap, helmet, CORS, validation pipe, prefix /api/v1
├── common/                    # guards, interceptors, filters, decorators, pagination, errors
├── config/                    # typed env schema (fails fast on boot if invalid)
├── modules/
│   ├── auth/                  # registration, login, OTP, refresh rotation, activation, sessions
│   ├── users/                 # user records, account status, device registry
│   ├── freelancers/           # profile, skills, experience, education, documents, preferences
│   ├── businesses/            # restaurant + supplier profiles, members, branches, coverage areas
│   ├── recruitment/           # job posts, applications, status history, interviews, notes, saved jobs
│   ├── directory/             # supplier discovery (products, categories, contact events)
│   ├── billing/               # plans, features, subscriptions, payment requests, proofs
│   ├── notifications/         # inbox, templates, FCM dispatch, preferences
│   ├── support/               # FAQ, tickets, messages
│   ├── moderation/            # reports, complaints
│   ├── admin/                 # admin-only endpoints, all write paths from the dashboard
│   ├── analytics/             # event ingestion + rollups
│   ├── media/                 # presign, validate, virus scan hook
│   └── lookups/               # governorates, cities, skills, categories
└── prisma/                    # schema, migrations, seed
```

Rule: **modules never reach into each other's tables.** They call each other's services or read through repositories. This keeps the tenant-scope filter impossible to bypass accidentally.

## 3. Request lifecycle and guard chain

Every authenticated request passes this ordered chain. Order matters — cheap identity checks before expensive ones:

1. **`RequestIdMiddleware`** — attaches a trace id, echoed in the response header and in logs.
2. **`ThrottleGuard`** — Redis-backed per-IP and per-account rate limits (tighter buckets for OTP, login, password reset, uploads).
3. **`JwtAuthGuard`** — verifies access token signature, `exp`, and that `jti` is not revoked.
4. **`SessionGuard`** — session row is active, device is not revoked, password-change epoch matches. This is what makes "log out all devices" and "password change kills old tokens" real.
5. **`AccountStatusGuard`** — `users.status` must be `ACTIVE` (or `INVITED` for the narrow activation allowlist). `SUSPENDED`, `DEACTIVATED`, `PENDING_OTP` are rejected with distinct codes so the app can show the right screen.
6. **`TenantContextInterceptor`** — resolves `restaurant_id` / `supplier_id` for the principal and puts it on the request. A freelancer gets no tenant. A business user with no membership gets `403`.
7. **`CapabilityGuard`** — the route declares required capability keys (`@Require('jobs.publish')`); the guard resolves the principal's capability set (role × subscription × plan features × account status). §18 rules 11–12.
8. **`ValidationPipe`** — `whitelist: true, forbidNonWhitelisted: true`, so an unknown body field is a 422, not a silent ignore. This blocks mass-assignment of admin-locked fields.
9. **Handler → `PrismaService` scoped repository** — queries always carry the tenant filter; RLS is the second wall.
10. **`AuditInterceptor`** — writes an `audit_logs` row for every mutation and every document/URL-mint.

Errors use one envelope:

```json
{
  "error": {
    "code": "SUBSCRIPTION_LIMIT_REACHED",
    "message": "You have reached the job post limit for your plan.",
    "messageAr": "لقد وصلت إلى الحد الأقصى للوظائف في خطتك.",
    "details": { "limit": 5, "used": 5, "upgradePaths": ["PRO", "PREMIUM"] },
    "requestId": "01J..."
  }
}
```

The client renders `messageAr`/`message` from the envelope but always branches on `code`, never on text. `messageAr` on the wire is a pragmatic choice: business-rule messages are the one place where a client-side translation table drifts from the server's rules. Static UI copy still lives in ARB files.

## 4. Multi-tenancy and isolation

**Model:** single database, single schema, discriminator columns. Chosen over schema-per-tenant (migration cost scales with tenants, useless for two tenant types with ~tens of businesses) and database-per-tenant (operationally absurd at this size).

- Every tenant-owned row has `restaurant_id` **or** `supplier_id` — exactly one, enforced by a `CHECK` constraint on the paired columns, not by convention.
- Application layer: repositories for tenant entities take a `TenantScope` value object in their constructor. There is no unfiltered finder available to feature code; only `admin` repositories can query across tenants, and those live in `modules/admin` and require the `ADMIN` capability.
- Database layer: PostgreSQL **Row Level Security** on `job_posts`, `job_applications`, `interviews`, `applicant_notes`, `products`, `payment_requests`, `analytics_events`, `notifications`. The API connects as a role with `SET LOCAL app.tenant_id` / `app.tenant_kind` per transaction; policies compare against those settings. The admin connection uses a separate role that bypasses RLS.
- Cross-tenant reads that are *intentionally* allowed are modelled explicitly, not by loosening a filter: a restaurant reading a supplier's catalog goes through `directory` service, which returns a **projected public DTO** (no supplier-private fields, no unpublished products). Same for a freelancer reading a job: the job DTO omits `internal_notes` and applicant stats.
- Tests: a dedicated isolation suite asserts that every tenant endpoint returns 404/403 with a foreign tenant id (see roadmap, Phase 8).

## 5. Media and document handling

1. Client asks `POST /v1/media/uploads` with `{purpose, contentType, sizeBytes, checksum}`.
2. Server validates purpose→mime/size allowlist and returns a **presigned PUT** to a bucket path the server chose (`freelancers/{userId}/documents/{uuid}.pdf`). The client can never choose the path.
3. Client PUTs directly to storage (no file bytes through the Node process).
4. Client calls `POST /v1/media/uploads/{id}/complete`. Server does a `HEAD`, verifies size and content-type, records a `media_assets` row, and enqueues a scan job.
5. Private assets are never public. Downloads: `GET /v1/media/{id}/url` runs authorization, then mints a **5-minute** signed URL. Every mint is audited (`who`, `what`, `for which resource`, `ip`).
6. Public images (job photos, product images, logos) live in a separate `public` bucket with immutable, content-hashed keys and long cache TTLs.

CVs, certificates and payment proofs go to the private bucket. That is the whole of §13 rule 10.

## 6. Notifications architecture

- A domain action writes an `outbox` row in the **same transaction** as the state change (application status update, payment decision, plan expiry warning).
- A worker drains the outbox (BullMQ on Redis), materialises `notifications` rows per recipient, and dispatches FCM pushes to non-revoked devices.
- FCM is best-effort; the in-app inbox is authoritative. The badge count comes from the API, never from push payloads.
- Per-category preferences (`new_applicant`, `application_status`, `interview`, `payment`, `announcements`, `job_matches`) are stored server-side and honoured at materialisation time.

## 7. Analytics

Two tables, one purpose: *real* numbers, not invented ones.

- `analytics_events` — append-only `(id, occurred_at, event_name, actor_id, actor_type, restaurant_id, supplier_id, subject_type, subject_id, properties jsonb)`. Events: `job_viewed`, `job_saved`, `application_submitted`, `supplier_profile_viewed`, `supplier_phone_clicked`, `supplier_whatsapp_clicked`, `product_viewed`, `search_performed`.
- `analytics_daily_rollups` — nightly job aggregates per tenant/product/job so dashboard reads are a single indexed query, not a scan over events.

Client-fired events are de-duplicated (session + subject + hourly bucket) so a user tapping WhatsApp five times is not five customers. Events that matter for money or hiring (`application_submitted`, payment decisions) are written server-side only.

## 8. Environments, configuration, secrets

| Environment | Purpose | Data |
|---|---|---|
| `local` | docker-compose: Postgres 16, Redis, MinIO (S3 API), API, admin | seeded fixtures, fake SMS provider that logs OTPs |
| `staging` | pre-release, real FCM, real SMS sandbox | anonymised fixtures |
| `production` | live | live |

- Config is a **typed, validated schema** loaded at boot; a missing env var fails the process rather than surfacing as a runtime 500.
- Secrets come from the platform secret store, never from the repo, never from the Flutter app. The mobile app ships only public config (API base URL, FCM sender id, flags) delivered by `GET /v1/app/config`.
- `GET /v1/app/config` also carries `minSupportedVersion` / `latestVersion`, so a breaking API change can force-update old installs instead of leaving them broken.

## 9. Observability

- Structured JSON logs with `requestId`, `userId`, `accountType`, `tenantId`, `route`, `durationMs`; PII (phone, email, CV content) redacted by a logging serializer, not by reviewer discipline.
- Error tracking (Sentry or equivalent) on API and both clients, with release tags.
- Metrics: request rate/latency/error by route; OTP send/deliver/verify rates; login failure rate; job publish rejections; payment queue depth and age; push delivery failures.
- Alerts: OTP verify failure spike (provider outage or abuse), payment queue older than SLA, job queue starvation, DB connection saturation.

## 10. Testing strategy (mapped to §17 Phase 8)

| Layer | Tool | What it must cover |
|---|---|---|
| Unit (API) | Jest | capability resolution, plan-limit arithmetic, status state machines, phone/email validation, money formatting |
| Integration (API) | Jest + Testcontainers Postgres | every endpoint's happy path + authz denial; RLS policies; idempotency; migration up/down |
| Isolation | Jest | cross-tenant access attempts for every tenant route (the single most important suite) |
| Contract | OpenAPI validation in CI | generated clients compile against the spec; no undocumented route exists |
| Widget | `flutter_test` | shared widgets, form validation, empty/error/loading states, RTL golden tests |
| Integration (mobile) | `integration_test` | freelancer signup→apply; restaurant invite→login→publish→review applicant; supplier login→product→analytics |
| RTL/L10n | golden + `flutter gen-l10n` in CI | no hardcoded strings (lint), mirrored padding/icons, Arabic line-breaking |
| Performance | k6 (API), Flutter DevTools (app) | feed p95 < 800 ms, cold start < 3 s, image decode budget |

## 11. ADR log

| ADR | Decision | Alternatives rejected | Consequence |
|---|---|---|---|
| ADR-01 | Modular monolith NestJS, not microservices | service-per-domain | one deploy, one transaction boundary for billing+recruitment; can split later along module lines |
| ADR-02 | Riverpod (2.x, with codegen) for state | Bloc | less ceremony for many small async reads; compile-safe DI; both are allowed by §5, Riverpod chosen for a small team |
| ADR-03 | Prisma + raw SQL for RLS policies and reporting | TypeORM, Drizzle | best migration ergonomics; RLS and rollups live in SQL migrations anyway |
| ADR-04 | Shared-schema multi-tenancy + RLS | schema-per-tenant, db-per-tenant | simple ops, defence in depth; requires discipline that every policy is tested |
| ADR-05 | Capabilities from server, cached in the session | role switch in Dart | §18 rule 12; refusals come from the server, UI just reflects them |
| ADR-06 | Signed URLs, private bucket, audited mint | public bucket with unguessable names | §13 rule 10; "unguessable" is not access control |
| ADR-07 | Outbox + queue for notifications | inline send in request | a slow SMS/FCM provider must not fail a status update |
| ADR-08 | Generated Dart/TS clients from OpenAPI | hand-written clients | §18 rules 16/17; contract drift becomes a CI failure |
| ADR-09 | Phone-first identity (password second factor) | email-first | §4 requires phone verification; Egyptian users reliably have phones, not always email |
| ADR-10 | Soft delete everywhere financial or hiring-related | hard delete | auditability; GDPR-style erasure handled by an explicit anonymisation job, not row deletion |

## 12. Non-functional targets

| Concern | Target |
|---|---|
| Feed API p95 | < 800 ms server time |
| App cold start | < 3 s to interactive splash-dismiss on a mid-range Android (≈ Snapdragon 6-series) |
| App size | < 40 MB AAB (no bundled video assets; vector/WebP imagery) |
| Availability | 99.5% monthly for API |
| Upload cap | 10 MB per document, 5 MB per image (compressed client-side) |
| Session | access token 15 min, refresh 30 days rotating, "remember me" = 90 days |
| Localization coverage | 100% of user-visible strings; Arabic is the default at first launch |
