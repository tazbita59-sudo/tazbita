# 03 — Authentication & Account Lifecycle

## 1. Account status state machine

`users.status` is the single source of truth for "can this account act".

```mermaid
stateDiagram-v2
  [*] --> PENDING_OTP: freelancer self-register
  [*] --> INVITED: admin creates restaurant/supplier account
  PENDING_OTP --> ACTIVE: OTP verified
  PENDING_OTP --> PURGED: abandoned > 7 days (cleanup job)
  INVITED --> ACTIVE: activation token + password set
  INVITED --> EXPIRED_INVITE: 72h no activation (admin can re-invite)
  EXPIRED_INVITE --> INVITED: admin re-invites
  ACTIVE --> SUSPENDED: admin suspends
  SUSPENDED --> ACTIVE: admin reinstates
  ACTIVE --> DEACTIVATED: user deactivates own account
  DEACTIVATED --> ACTIVE: user logs in again (within retention window)
  ACTIVE --> [*]: admin hard-retention purge (anonymised, audited)
```

Rules:

- Only `ACTIVE` may call feature endpoints. `INVITED` may call exactly the three activation endpoints. `SUSPENDED`/`DEACTIVATED` may call `GET /v1/auth/session`, support-ticket creation, and logout — nothing else.
- Suspension does **not** delete rows. Jobs stay, applications stay, products stay. Reads by other actors are unaffected unless the admin explicitly unpublishes them.
- `account_type` is written once at creation. A DB trigger raises on any `UPDATE` that changes it, so even a bug in the admin dashboard cannot convert a restaurant into a supplier (§13 rule 8).

## 2. Identity model

| Element | Decision |
|---|---|
| Login identifier | phone number (normalised to E.164 `+2010…`) and, secondarily, email when present |
| Phone rules | Egyptian mobile format `01[0125]xxxxxxxx`; accept stored as `+20…`; normalisation happens server-side |
| Password | min 8, at least 1 letter + 1 digit; bcrypt cost 12 (or argon2id); never logged; strength errors localized |
| Unique keys | `users.phone` unique (partial index on non-deleted), `users.email` unique when not null |
| Profile tables | one row per user in `freelancer_profiles` **or** `restaurant`/`supplier` business membership — never both |
| Admin accounts | separate `users` row with `account_type = ADMIN`, created only by a seeded CLI/bootstrap, no self-registration, TOTP optional in v1, mandatory before production |

## 3. Token and session model

**Access token** — JWT, RS256, 15 minutes.

```json
{
  "sub": "usr_01J...",
  "typ": "access",
  "act": "RESTAURANT",
  "sid": "ses_01J...",
  "jti": "01J...",
  "pep": 3,                // password/session epoch — bumped on password change / logout-all
  "iat": 1767225600,
  "exp": 1767226500,
  "iss": "https://api.<host>",
  "aud": "mobile"
}
```

Deliberately **not** in the token: plan, capabilities, limits, business ids. Those are mutable mid-session (a plan gets approved, a job limit changes) and a 15-minute token would serve stale entitlements. They are fetched from `GET /v1/auth/session` and cached; the app re-fetches on foreground-resume, after every subscription/payment mutation, and on any `403 CAPABILITY_CHANGED`.

**Refresh token** — opaque 256-bit random, stored hashed (SHA-256) in `refresh_tokens`, 30 days (90 with remember-me), **rotated on every use**:

- Presented token is marked used and a successor is issued, in one transaction.
- If a *used* token is presented again → treat as theft: revoke the entire token family, bump `pep`, force re-login, emit a security notification. This is standard refresh-reuse detection and it is the only defence against a stolen refresh token being replayed.
- Max 5 active sessions per user; the sixth evicts the oldest.

**Storage on device:** access and refresh tokens live in `flutter_secure_storage` (Android Keystore-backed). Nothing token-like is ever written to SharedPreferences, logs, crash reports, or analytics properties.

**Logout:** `POST /v1/auth/logout` revokes the presented refresh token and its device record. *Log out all devices* bumps `pep`, which invalidates every outstanding access token at the `SessionGuard` step.

## 4. OTP subsystem

Applies to: freelancer registration, phone verification, password reset by phone, and (optional) high-risk admin actions.

| Control | Value |
|---|---|
| Code | 6 digits, `crypto.randomInt`, never sequential-looking in tests |
| Storage | hashed with the verification id; never returned by the API, never logged except in `local` env |
| TTL | 5 minutes |
| Attempts | 5 per code, then `OTP_LOCKED` |
| Resend cooldown | 60 s, max 5 sends per phone per hour, max 20 per IP per hour |
| Enumeration defence | same response shape and timing whether or not the phone exists on password reset (`202 Accepted` always) |
| Delivery | `SmsProvider` interface: `send(phone, template, params)`. Implementations: `LocalProvider` (logs), `AggregatorProvider` (chosen vendor), `WhatsAppProvider` (fallback when approved) |
| Templates | localized, short, sender-identified, with app name and no links for registration OTPs (links attract spam filters) |

Open decision O1 in the package index: the SMS vendor needs your account. The architecture only requires that it satisfies this interface.

## 5. Registration flow (freelancer only)

```
POST /v1/auth/freelancer/register
  { fullName, phone, email?, password, cityId, acceptedTerms: true }
→ 201 { verificationId, phoneMasked, resendAfterSeconds }
     • user row: status PENDING_OTP, account_type FREELANCER
     • freelencer_profile row created empty
     • OTP row + SMS dispatched (queue)
     • if phone already exists & ACTIVE → 409 PHONE_ALREADY_REGISTERED (no OTP sent)
     • if phone exists & PENDING_OTP → reissue OTP for the same user (no duplicate row)

POST /v1/auth/register/verify-otp { verificationId, code }
→ 200 { accessToken, refreshToken, session: {...} }
     • status → ACTIVE, phone_verified_at set, welcome notification queued
```

Terms acceptance is stored (`users.terms_accepted_at`, `terms_version`) — required by app-store policy and by any future privacy audit.

## 6. Admin-led account creation (restaurant & supplier)

Single endpoint, discriminated by `accountType`:

```
POST /v1/admin/accounts            (ADMIN only)
{
  "accountType": "RESTAURANT" | "SUPPLIER",
  "businessId": "res_01J..." | "sup_01J...",
  "memberRole": "OWNER" | "MANAGER" | "RECRUITER" | "EDITOR" | "VIEWER",
  "fullName": "...", "phone": "+2010...", "email": "...",
  "activationMode": "SMS_LINK" | "SMS_CODE" | "TEMP_PASSWORD",
  "tempPassword": "..."            // only when activationMode = TEMP_PASSWORD
}
→ 201 { userId, status: "INVITED", activationExpiresAt }
```

Validation the endpoint must perform:

- `businessId` exists and its type matches `accountType` (a supplier id cannot become a restaurant login).
- The business has no existing OWNER, or the caller explicitly passes `allowAdditionalOwner: true` (recorded in the audit log).
- Phone/email not already used by another active account.
- The admin's action is written to `audit_logs` with the target user id and the activation mode.

**Activation by link/code:**

```
POST /v1/auth/activation/verify   { token }        → { activationSessionId }
POST /v1/auth/activation/set-password { activationSessionId, password } → tokens + session
```

Token is 32 bytes, stored hashed, single-use, 72-hour TTL, bound to the user id. Consuming it sets `status = ACTIVE`, `password_set_at`, revokes the token, and queues a "your account is active" notification. An expired token returns `ACTIVATION_EXPIRED` with a "contact the platform team" action — the app cannot mint a new one, by design.

**Activation by temporary password:** the account is created with `must_change_password = true`; login succeeds but every route except `POST /v1/auth/password/change` and `GET /v1/auth/session` returns `403 PASSWORD_CHANGE_REQUIRED`, and the app routes straight to Change Password.

## 7. Login flow

```
POST /v1/auth/login
  { identifier, password, accountTypeHint?, device: { platform, model, appVersion, fcmToken } }
→ 200 { accessToken, refreshToken, session, mustChangePassword, accountType }
```

Behaviours that matter:

- **Account-type mismatch:** if a freelancer tries the restaurant login screen, respond `403 ACCOUNT_TYPE_MISMATCH` with `messageAr` explaining where to log in, and a button that switches the screen. Do not silently log them in and route elsewhere — the UI must match the promise on the card they tapped.
- **Uniform failure:** wrong phone and wrong password both return `401 INVALID_CREDENTIALS` after a comparable delay, so login cannot enumerate accounts.
- **Throttling:** 5 failures per identifier per 15 min, then progressive backoff with `429 RETRY_AFTER`; per-IP ceiling as well.
- **Device registration:** every successful login upserts a `devices` row keyed by an app-generated device id, storing the FCM token and last-seen. FCM token rotation updates the row.
- **Suspended account:** `403 ACCOUNT_SUSPENDED` with reason code if the admin provided one, plus support CTA.
- **Unverified pending registration:** resuming an abandoned signup re-issues the OTP instead of failing.

On success the client stores tokens, calls `GET /v1/auth/session`, and routes by `account_type`.

## 8. Password reset

```
POST /v1/auth/password/forgot { identifier }              → 202 always
   • if a matching ACTIVE account exists: issue reset token (hashed, 30 min, single use)
     → SMS code/link to the registered phone (and email if present), localized
POST /v1/auth/password/reset  { resetToken | (phone, code), newPassword }
   • single use, invalidates all refresh tokens, bumps pep, sends "password changed" notice
```

Reset links never contain the phone number or email in plaintext, are never reusable, and never reveal whether the account exists. The password-changed notification is the user's tripwire if the reset was not theirs.

## 9. Change password / change phone

- `POST /v1/auth/password/change { currentPassword, newPassword }` requires the current password, revokes other sessions (configurable: "log out all other devices" default on), bumps `pep`, and notifies.
- Changing a phone number is a two-step verified flow (`request-otp` on the new number → `confirm`), and requires the password. Freelancers may change their phone; **restaurant/supplier phone changes on the business record follow the field-lock registry** (D7) — the login phone is editable by the user, the *business contact* number is admin-locked if marked so.

## 10. Session endpoint (the client's entitlement source)

```
GET /v1/auth/session
→ {
  user: { id, accountType, fullName, phoneMasked, email, locale, status, avatarUrl },
  profile: { completeness, ...roleSummary },
  business?: { id, name, logoUrl, verificationStatus, memberRole },
  subscription?: { planCode, planName, status, startsAt, expiresAt, daysRemaining },
  capabilities: ["jobs.browse","jobs.apply", ...],
  limits: { jobPosts: { used: 3, max: 5 }, products: { used: 12, max: 25 }, extraImages: false },
  flags: { jobPostModeration: false, supplierContactReveal: "ON_SHORTLIST" },
  version: { minSupported, latest }
}
```

Everything role-dependent the UI needs comes from here — no client-side permission table. If `capabilities` does not contain `jobs.publish`, the Create Job button is not rendered *and* the endpoint refuses. §18 rules 11–12 (§13 "never rely on mobile UI restrictions alone").

## 11. Security controls checklist (§13 mapping)

| Requirement | Implementation |
|---|---|
| JWT auth | RS256 access tokens, rotated refresh tokens, rotation reuse detection |
| Role-based access control | capability guard + tenant scope + RLS, three independent layers |
| Secure token storage | OS keystore via `flutter_secure_storage`; no tokens in prefs/logs |
| HTTPS | TLS everywhere, HSTS at the edge, cleartext blocked in Android manifest |
| Input validation | strict DTO validation, whitelist mode, file type/size allowlists |
| File validation | presigned upload with server-chosen path, `HEAD` verification, extension+mime check, malware scan hook |
| Rate limiting | Redis token buckets per IP/account/route class (OTP, login, upload, search) |
| Secure document storage | private bucket, 5-min signed URLs, audited mint, no public ACLs |
| Session management | `sessions`, `refresh_tokens`, `devices`, `pep` epoch, log-out-all |
| Audit logs | append-only `audit_logs` for auth events, admin actions, document access, payment decisions, status changes |
| No account-type change | DB trigger + absence of any endpoint + admin UI restriction |
| No self-serve business signup | no route exists; admin endpoint is the only writer |
| Subscription enforcement | server-side capability/limit resolution before every gated mutation |
| Secrets | env/secret store only; the mobile app receives public config exclusively |

## 12. Auth abuse cases worth designing against (not hypothetical)

1. **OTP farming** — bulk registration to burn your SMS credit. Mitigation: per-IP and per-device ceilings, CAPTCHA on the third attempt if abuse is observed (flag, off by default), and anomaly alerting on send volume.
2. **Shared phones** — family phones are common in the target market; do not bind a device permanently or force re-OTP on every login, or you will lock out legitimate users.
3. **Number recycling** — an OTP-verified number can be reassigned by the carrier. Recovery must allow support-assisted account recovery; that path needs an admin runbook and an audit trail.
4. **CV exfiltration** — the realistic leak is a restaurant owner sharing a CV link. Short TTLs plus per-mint auditing make it traceable and bounded.
5. **Credential stuffing** against restaurant logins created by an admin with predictable temp passwords. Mitigation: forbid weak temp passwords, force change on first login, throttle aggressively.
