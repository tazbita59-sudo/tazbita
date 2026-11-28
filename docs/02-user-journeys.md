# 02 — User Journeys

Every journey below is written as the actual sequence of screens and server calls, so it can be turned into integration tests one-for-one. Screen names match [04-screen-inventory.md](04-screen-inventory.md); routes match [05-navigation.md](05-navigation.md).

---

## 0. Shared first-run journey (all account types)

```mermaid
flowchart LR
  S[Splash] --> C{Session in secure storage?}
  C -- no --> O[Onboarding 1-3]
  O --> W[Welcome]
  W --> T[Account Type Selection]
  C -- yes --> R{Refresh + session fetch}
  R -- valid --> D{Route by account_type\n+ status + capabilities}
  R -- invalid --> T
  D -- FREELANCER ACTIVE --> FD[Freelancer shell]
  D -- RESTAURANT ACTIVE --> RD[Restaurant shell]
  D -- SUPPLIER ACTIVE --> SD[Supplier shell]
  D -- INVITED --> ACT[Activation / Set password]
  D -- SUSPENDED --> SUS[Suspended account screen]
```

Notes:

- Splash performs a **silent refresh**, not a naive "is a token present" check (§4: authenticated users land on the right dashboard).
- Onboarding shows exactly once per install and is replayable from Settings → About. It is not re-shown after logout.
- Account Type Selection is a **routing** screen, not a signup screen: it offers one registration path (Freelancer) and two login paths (Restaurant, Supplier), exactly per §3.

---

## 1. Freelancer journey

### 1.1 First-time signup

| Step | Screen | Server |
|---|---|---|
| 1 | Account Type Selection → *Continue as Freelancer* | — |
| 2 | Freelancer Sign Up (name, phone, optional email, password, confirm, city, terms checkbox) | `POST /v1/auth/freelancer/register` → `{verificationId, phoneMasked, resendAfterSeconds}` |
| 3 | OTP Verify (6 digits, auto-submit, resend with countdown) | `POST /v1/auth/register/verify-otp` → tokens + session (status `ACTIVE`, onboarding incomplete) |
| 4 | Onboarding step 1 — Personal info + profile photo | `PATCH /v1/freelancer/me`, `POST /v1/media/uploads` |
| 5 | Onboarding step 2 — Professional (desired title, categories, skills, years, expected salary, employment type, availability, preferred hours) | `PATCH /v1/freelancer/me`, `PUT /v1/freelancer/me/skills` |
| 6 | Onboarding step 3 — Education | `POST /v1/freelancer/me/education` |
| 7 | Onboarding step 4 — Work experience (repeatable, skippable) | `POST /v1/freelancer/me/experiences` |
| 8 | Onboarding step 5 — CV upload (optional but prompted) | media upload → `POST /v1/freelancer/me/documents` |
| 9 | Completion summary → *Go to jobs* | `GET /v1/freelancer/me/completeness` |

Failure handling that must exist, not be implied:

- Phone already registered → inline error `PHONE_ALREADY_REGISTERED` with a "Log in instead" action.
- OTP wrong 5× → `OTP_LOCKED` with a retry-after and a "contact support" link.
- Onboarding is **resumable**: every step persists server-side, so killing the app at step 3 returns to step 3.
- Skipping is allowed for optional steps; the dashboard's profile-completion card keeps nudging with a concrete "next best step".

### 1.2 Discover → apply

```mermaid
flowchart LR
  H[Dashboard] --> E[Explore Jobs]
  H --> J[Job details]
  E --> F[Filters / sort]
  F --> E
  E --> J
  J -->|Apply| A{Profile complete enough?}
  A -- no --> P[Complete profile prompt]
  A -- yes --> AP[Apply sheet: CV + cover note + snapshots]
  AP -->|submit| OK[Application submitted]
  J -->|Save| S[Saved Jobs]
  J -->|Share| SH[Native share sheet: deep link]
  J -->|Report| RP[Report job sheet]
  AP --> T[Applications tab]
  T --> TD[Application timeline]
  TD -->|Withdraw if allowed| WD[Confirm withdraw]
```

Specifics:

- **Apply sheet** shows which documents will be attached (default: latest CV), a required cover note only if the posting marks one, and a consent line about the restaurant seeing the profile. Submitting sends an **idempotency key** so a double-tap or a retry cannot create two applications.
- Already applied → the job card and detail show "Applied · status", and the action is disabled. The server is the source of truth (`409 ALREADY_APPLIED`), not the button state.
- **Withdraw** is allowed while status ∈ {NEW, UNDER_REVIEW}; after CONTACTED the action is hidden and the server rejects with `WITHDRAW_NOT_ALLOWED`.
- Saved jobs are server-side (so they survive reinstall), with optimistic local toggle and rollback on error.
- Share produces a deep link `https://<host>/j/{jobId}` that opens the app if installed, otherwise the web fallback, otherwise the stores.

### 1.3 Track a decision

Push "Your application was shortlisted" → tap → Application details (status timeline, interview card if scheduled). Interview card shows date/time/location/type and a copy-to-calendar-free detail view; notification deep link opens it directly (`/freelancer/applications/:id`).

---

## 2. Restaurant journey

### 2.1 Provisioning (admin-led, no public signup)

```mermaid
sequenceDiagram
  participant Admin as Admin Dashboard
  participant API
  participant Owner as Restaurant owner (app)
  Admin->>API: POST /v1/admin/restaurants {legalName, tradeName, category, city, ...}
  API-->>Admin: restaurant record (unverified, pending docs)
  Admin->>API: POST /v1/admin/accounts {accountType: RESTAURANT, restaurantId, ownerName, phone, role: OWNER}
  API->>API: create user (status INVITED, no usable password) + activation token (hashed, 72h)
  API->>Owner: SMS: activation link / code
  Owner->>API: POST /v1/auth/activation/verify {token}
  Owner->>API: POST /v1/auth/activation/set-password {password}
  API-->>Owner: status ACTIVE + session + capabilities
  Owner->>API: GET /v1/restaurant/me
  API-->>Owner: restaurant shell
```

The app **never** exposes this path. There is no "Sign up as restaurant" button anywhere; the Restaurant card on Account Type Selection leads only to `Login`. If an unauthenticated user hits `/restaurant/...` they get the login screen, and the login screen says "Restaurant accounts are created by the platform team" with a contact-support action. That is the honest UX for a closed-signup role.

### 2.2 First login and setup

1. Login → Dashboard with a "Finish setup" checklist card: business logo, description, branches, contact numbers.
2. Subscription card shows the plan state. If `INACTIVE`/`EXPIRED`, "Create job" is present but leads to the paywall sheet rather than a disabled dead button — with an explicit reason.
3. `Create Job` (guided 3-step form: Basics → Requirements → Compensation & deadline) → *Save draft* or *Publish*.
4. Publish is validated server-side: plan limit, required fields, deadline in the future, at least one category. On success the job appears in Jobs with status PUBLISHED and applicants start flowing.

### 2.3 Hiring loop

```mermaid
flowchart LR
  A[Applicants tab] --> B{Filter by job / status / experience}
  B --> C[Applicant list]
  C --> D[Applicant profile\nsnapshot + live profile + CV]
  D -->|Mark contacted| E[Status: CONTACTED\nfreelancer notified]
  E -->|Schedule interview| F[Interview sheet\ndate, time, place, type, notes]
  F --> G[Freelancer notified\nInterview card appears]
  E -->|Reject| H[Status: REJECTED with optional reason]
  D -->|Internal note| N[Notes timeline\nnever visible to candidate]
  G -->|Update / cancel| G2[Interview history entry]
  E -->|Accept| I[Status: ACCEPTED]
```

Every status change writes `application_status_history` (from, to, actor, reason, timestamp). The freelancer timeline is rendered from that table, so there is no way for the UI to show a status the database did not record.

### 2.4 Supplier discovery

Dashboard → *Browse Suppliers* → Directory (categories, coverage, search) → Supplier profile (description, coverage, contact channels, product catalog with prices/MOQ) → *Call* / *WhatsApp* (fires a tracked contact event) → conversation happens outside the app. No cart, no checkout, no order state — by design (§8.7).

### 2.5 Subscription renewal

Expiring banner at 7/3/1 days → Subscription screen → *Renew / Upgrade* → plan comparison (from server) → payment instructions → transfer → upload proof → request status timeline (PENDING → UNDER_REVIEW → APPROVED/REJECTED) → on approval, plan dates update and a confirmation notification arrives.

---

## 3. Supplier journey

### 3.1 Provisioning

Identical shape to restaurants: admin creates the supplier record, then the login account, then the owner activates. No public form.

### 3.2 First login and catalog setup

1. Login → Dashboard with verification badge state and subscription card.
2. "Add your first product" empty state → Product form (name, category, description, price or *Contact for price*, price unit, MOQ, availability, specs, tags, 1 main + up to N additional images).
3. Save as draft → review the preview → submit for review → status PENDING_REVIEW → after approval PUBLISHED and visible to restaurants.
4. Manage Products: grid/list toggle, search, filter by status and availability, inline price edit, availability toggle (PUBLISHED ↔ OUT_OF_STOCK) that does not require re-review.

### 3.3 Performance loop

Dashboard shows profile views, product views, phone/WhatsApp clicks. Analytics tab shows 30/90-day trend and most-viewed products. Every figure maps to a stored event; if there are no events, the UI shows a genuine zero with an "share your profile with restaurants" hint rather than a fabricated chart.

### 3.4 Lifecycle edge cases

- Subscription expires → products remain visible but marked by plan rules (configurable: hide featured placement only, or hide catalog entirely). Default: catalog stays visible, `featured` and extra images disable, and a renewal banner is shown. Products are never silently deleted.
- Product rejected by admin → supplier sees the rejection reason and can edit and resubmit.
- Account suspended by admin → supplier sees the "suspended" screen with a support CTA; all mutations blocked, reads limited to account state and support.

---

## 4. Cross-role journeys

### 4.1 Notifications
Unread badge → Notifications inbox (grouped Today/Earlier, filterable by category) → tap → deep link to the subject with the record re-fetched (never trusting the payload) → mark read. "Mark all read" is idempotent.

### 4.2 Support
Profile/Settings → Help & Support → FAQ (server-provided, localized) → still stuck? → New ticket (category, subject, message, optional attachment) → Ticket thread. Ticket is stamped with account type and tenant, so an admin sees who is asking and from which business (§15).

### 4.3 Language switch
Settings → Language → العربية / English. Switch applies immediately without restart, persists locally and to the profile (`PATCH /v1/users/me {locale}`), and affects subsequent server-rendered `messageAr`/`message` selection and notification templates.

### 4.4 Session expiry mid-action
A 401 triggers one silent refresh attempt and replays the original request. If refresh fails, the app shows a non-destructive "Session expired — log in again" sheet, preserves unsaved form state where the screen supports it (job draft, product draft), and returns the user to the same screen after login if the route allows.

---

## 5. Journey-level acceptance criteria

These are the statements Phase 8 tests check, one per journey:

1. A freelancer can register, verify, complete onboarding, find a job, apply once, and see its status progress NEW → UNDER_REVIEW → CONTACTED → ACCEPTED.
2. A freelancer cannot reach any restaurant or supplier route, with or without a crafted deep link.
3. A restaurant cannot be created from the mobile app; the restaurant entry point only offers login.
4. An admin-created restaurant owner can activate, log in, and is routed to the restaurant dashboard on the next cold start.
5. Publishing beyond the plan limit is refused by the API and the app explains why with an upgrade path.
6. A restaurant sees only applicants to its own jobs; a foreign application id returns 404.
7. A restaurant cannot mutate supplier data; a supplier cannot see any applicant.
8. A supplier publishes a product, it appears in the restaurant directory after approval, and a phone click registers one analytics event.
9. A payment proof moves through PENDING → UNDER_REVIEW → APPROVED and the subscription's expiry extends accordingly.
10. Every screen renders correctly in Arabic RTL and English LTR with no clipped Arabic text and no hardcoded English strings.
