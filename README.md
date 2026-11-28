# Unified Employment & Supplier Marketplace

One mobile application, three role-based experiences (Freelancer / Restaurant / Supplier),
one centralized NestJS API. Launch market: Tanta, Gharbia, Egypt.

## Repository layout

```
docs/            Architecture package (read docs/README.md first)
apps/api/        NestJS backend  — runnable now
apps/mobile/     Flutter app     — builds and runs (see §2)
tools/           Local structure checkers (fallback when the SDK is unavailable)
```

The full architecture lives in [docs/](docs/README.md): system design, user journeys,
auth lifecycle, screen inventory, navigation, permission matrix, data model, API contracts,
subscriptions/payments, design system, and roadmap with risks.

## 1. Run the API

Requires Node.js 20+. No database or Docker needed — the skeleton uses an in-memory store,
so all data resets on restart. See `apps/api/.env.example` for configuration.

```bash
cd apps/api
npm install
npm run build
npm start            # serves on 0.0.0.0:3000 (including the host's LAN IP)
```

Verify it:

```bash
cd apps/api
npm run smoke        # boots a temp server and runs the full auth + role-fence suite
```

The smoke suite checks registration → OTP → login → session, the freelancer-only
signup fence, the restaurant/supplier login-only fence, cross-role access denial,
admin account creation, activation, and catalog access. All checks pass.

Seeded development credentials (printed on server start) let you log in as each role
without the admin console. Passwords are development-only values.

### What the API enforces today

| Rule | How |
|---|---|
| Only freelancers self-register | `POST /v1/auth/freelancer/register` is the only create-account route |
| Restaurants/suppliers cannot self-register | No public route exists; only `POST /v1/admin/accounts` |
| Role-scoped dashboards | JWT `account_type` + per-route capability guards |
| Account type is immutable | No endpoint mutates `users.account_type` |
| Cross-tenant isolation | Repository-level tenant scoping on every query |
| Prices/limits not in the client | Plans and features resolve server-side from the store |

## 2. Run the mobile app

Flutter 3.47.9 (Dart 3.13.7) is installed at `D:\flutter`. If `flutter` is not on your
PATH for a new shell:

```bash
export PATH="/d/flutter/bin:$PATH"
```

Then:

```bash
cd apps/mobile
flutter pub get
flutter gen-l10n          # generates lib/l10n/generated from lib/l10n/*.arb
flutter analyze
flutter run               # Android/iOS device, or -d chrome / -d web-server
```

Point the app at the API with `--dart-define`:

```bash
# Android device or emulator (replace with the host's Wi-Fi IPv4 address)
flutter run --dart-define=API_URL=http://192.168.1.9:3000/api/v1

# browser, no separate Chrome window
flutter run -d web-server --web-port=8090 \
  --dart-define=API_URL=http://localhost:3000/api/v1
```

### Sign in with Google

Self-serve freelancer signup is open and activates the account immediately. Google
sign-in is opt-in: it only appears in the app when an OAuth client id is compiled in, and
the API only accepts tokens when the same id is configured on the server.

1. In Google Cloud Console → *APIs & Services* → *Credentials*, create an **OAuth client ID
   of type Web application**. Add `http://localhost:3000` style dev origins plus your
   production origin under *Authorised JavaScript origins*.
2. Create a second OAuth client of type **Android**, with package name
   `com.marketplace.marketplace_mobile` and the SHA-1 of the signing key you build with.
3. Give the API the **web** client id (comma-separate several ids if you need to):

```bash
# apps/api/.env  (or export before npm start)
GOOGLE_CLIENT_ID=<web-client-id>.apps.googleusercontent.com
```

4. Build the app with the same web client id — Android uses it as `serverClientId`,
   which is what puts the verified Google email inside the ID token:

```bash
cd apps/mobile
flutter build apk --release \
  --dart-define=API_BASE_URL=http://192.168.1.9:3000/api/v1 \
  --dart-define=GOOGLE_CLIENT_ID=<web-client-id>.apps.googleusercontent.com
```

Without `GOOGLE_CLIENT_ID` the Google button is hidden and `POST /v1/auth/google` answers
`503 GOOGLE_NOT_CONFIGURED`; phone + password signup keeps working either way. The API
verifies the ID token against Google's JWKS (signature, `aud`, `iss`, `exp`,
`email_verified`) before touching the database, then links the account to the Google email.

`flutter analyze` is clean on this tree. The web target also needs the platform folders,
which are now generated (`android/`, `web/`); if you ever rebuild them use
`flutter create --project-name marketplace_mobile --org com.marketplace --platforms=web,android .`

### Session Replay (web only)

The browser build runs PostHog Session Replay. It is off until the user grants consent on the
profile screen (حسابي / Profile → Privacy & analytics), and it is inert until a project token
is supplied at build time:

```bash
cd apps/mobile
flutter run -d web-server --web-port=8090 \
  --dart-define=API_BASE_URL=http://localhost:3000/api/v1 \
  --dart-define=POSTHOG_API_KEY=phc_<your project token>
```

`POSTHOG_API_HOST` defaults to `https://us.i.posthog.com`; set it for an EU or self-hosted
instance. Native builds compile a no-op client, so `posthog-js` never runs on Android.

How it is wired:

- `apps/mobile/web/posthog_replay.js` imports `posthog-js`, initializes it, and exposes a small
  bridge on `window.marketplaceSessionReplay`.
- `apps/mobile/web/index.html` carries an import map that resolves the `posthog-js` specifier to
  the published build of the version pinned in the repository root `package.json` (Flutter web
  has no JavaScript bundler). Bump both together.
- `apps/mobile/lib/core/analytics/` holds the Dart side: consent (stored with the session
  tokens), the account link, and the journey events (`signed_in`, `job_viewed`,
  `search_performed`, `application_submitted`).

Privacy: recording waits for consent and honours Do Not Track; all inputs and text are masked,
canvas pixels are never recorded, and events carry ids and roles only — never names, phone
numbers or CV contents.

### Test accounts

The in-memory store seeds one working account per role. Sign in with **either** the email or
the mobile number — the login field accepts both.

| Role | Email | Mobile | Password |
|---|---|---|---|
| Freelancer | `ahmed@example.com` | `01000000001` | `Passw0rd1` |
| Restaurant (كافيه الأصيل, PRO) | `mona@example.com` | `01000000002` | `Passw0rd2` |
| Supplier (مزارع الدلتا, BASIC) | `karim@example.com` | `01000000003` | `Passw0rd3` |
| Admin (dashboard only, no mobile login) | `admin@example.com` | `01000000000` | `Admin#12345` |

There is also an **unactivated** restaurant, `01000000009` (مطعم الشرق), created by the admin:
it has no password until the activation link is used, which demonstrates the closed-signup flow.

Because the store is in memory, edited seed data takes effect after `npm run build && npm start`,
and a restart resets everything.

### What the mobile app contains

- Splash → onboarding → welcome → account-type selection, with the three cards
  (one registration path, two login-only paths).
- Freelancer auth: registration, OTP verification, login. Restaurant/supplier: login only.
- Session controller that redirects to the correct role dashboard from `account_type`,
  and a router guard that keeps each role out of the others' areas.
- Freelancer home + job search against the live API; restaurant and supplier dashboards.
- Arabic (RTL) and English (LTR) with runtime switching; Arabic is the default.
- Tokens in `flutter_secure_storage`; automatic refresh on 401.

## 3. Design decisions worth knowing

- **Capabilities, not roles, drive the UI.** The server returns a resolved
  `capabilities` + `limits` set with every session, so no plan price or permission
  is hardcoded in Dart.
- **Documents are private by default.** Access is only through short-lived signed URLs
  minted after an authorization check, and every mint is audited.
- **No commerce entities exist.** No cart, checkout, order, or delivery tables —
  the supplier side is discovery + direct contact only, as specified.

## 4. Current status

| Area | State |
|---|---|
| Architecture docs | Complete (12 documents) |
| API: auth, roles, admin, catalog | Implemented and smoke-tested |
| API: jobs, applications, subscriptions, payments, notifications | Not yet implemented |
| Mobile: auth, routing, dashboards, jobs, localization | Source complete |
| Mobile: build | Compiles; `flutter analyze` clean |
| Mobile: run | Runs in Chrome/web; screens verified |
| Mobile: end-to-end auth through the UI | **Not verified** — automation of the canvas UI was inconclusive |
| Admin dashboard (Next.js) | Not yet implemented |

## 5. Open decisions blocking the next phase

1. **SMS/OTP vendor** — no provider with documented Egypt coverage has been selected.
   The current OTP code is an adapter; swap the implementation when the vendor is chosen.
2. **Job post moderation** — should posts be reviewed before publishing?
3. **Candidate contact policy** — currently masked until shortlisted.

See [docs/11-roadmap-and-risks.md](docs/11-roadmap-and-risks.md) for the phased plan
and the full risk register.
