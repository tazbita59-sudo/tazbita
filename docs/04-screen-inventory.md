# 04 — Screen Inventory (Flutter app)

Conventions used below:

- **Route** is the GoRouter path ([05-navigation.md](05-navigation.md)).
- **States** lists only what the screen must actually render: `L` loading, `E` error+retry, `∅` empty, `!` permission/quota-blocked, `△` partial-data warning. Every list screen gets L/E/∅; they are listed explicitly only where the empty or blocked state carries real content.
- Admin Dashboard screens are **not** in this app (§11, §2). Section 6 records them for completeness of the platform, not as an app deliverable.

## 1. Entry, onboarding, account selection

| # | Screen | Route | Content | States / notes |
|---|---|---|---|---|
| A1 | Splash | `/splash` | logo, brand animation ≤1.2 s | silent refresh; hard timeout 5 s → offline retry |
| A2 | Onboarding | `/onboarding` (3 pages) | value props per role, skip, dots | skippable, once per install |
| A3 | Welcome | `/welcome` | hero, primary "Get Started", secondary "I already have an account" | — |
| A4 | Account Type Selection | `/select-account-type` | 3 cards per §3 with exact titles/descriptions/buttons | restaurant/supplier cards route to Login only |
| A5 | Role explainer sheet | modal | "Restaurants are onboarded by our team" + contact support | reachable from A4 and from login screens |

## 2. Authentication & account lifecycle

| # | Screen | Route | Content | States / notes |
|---|---|---|---|---|
| B1 | Freelancer Sign Up | `/freelancer/signup` | name, phone (+20 prefix picker), optional email, password, confirm, city, terms checkbox with links | validation per field; `PHONE_ALREADY_REGISTERED` inline with "log in" |
| B2 | OTP Verify | `/verify-otp` | 6-box code input, countdown, resend, "change number" | auto-submit on 6th digit; `OTP_LOCKED` with retry timer |
| B3 | Freelancer Login | `/freelancer/login` | phone/email + password, show/hide, forgot password | throttling message with timer |
| B4 | Restaurant Login | `/restaurant/login` | same fields, reinforces "admin-issued account" | `ACCOUNT_TYPE_MISMATCH` handled with switch-role action |
| B5 | Supplier Login | `/supplier/login` | same | same |
| B6 | Forgot Password | `/forgot-password` | identifier input | always `202` messaging (no enumeration) |
| B7 | Reset Password | `/reset-password` | code/link token + new password + confirm | expired token → request again |
| B8 | Activation | `/activate` | token entry / deep-link confirm | `ACTIVATION_EXPIRED` → support CTA |
| B9 | Set Password | `/activate/set-password` | new password + confirm + strength meter | single-use activation session |
| B10 | Change Password | `/settings/password` | current, new, confirm | forced mode (no back navigation) when `mustChangePassword` |
| B11 | Change Phone | `/settings/phone` | current masked, new number, OTP | two-step verified |
| B12 | Account Suspended | `/suspended` | reason code, support CTA, logout | terminal screen |
| B13 | Session Expired sheet | modal | "log in again", preserves form state where supported | — |

## 3. Freelancer experience

| # | Screen | Route | Content | States / notes |
|---|---|---|---|---|
| F1 | Onboarding step 1 — Personal | `/freelancer/onboarding/personal` | photo picker, name, DOB, city, preferred work location | resumable; photo optional |
| F2 | Onboarding step 2 — Professional | `.../professional` | desired title, categories (multi), skills (searchable chips), years, expected salary, employment type, availability, preferred hours | salary optional-but-recommended |
| F3 | Onboarding step 3 — Education | `.../education` | level, institution, graduation year, certificates, courses | repeatable entries |
| F4 | Onboarding step 4 — Experience | `.../experience` | company, title, start/end, responsibilities, description | repeatable; "no experience" path |
| F5 | Onboarding step 5 — Documents | `.../documents` | CV upload (pdf/doc ≤10 MB), certificates, training docs | upload progress, replace, delete |
| F6 | Onboarding summary | `.../summary` | completeness ring, per-section checklist, "go to jobs" | ∅ = nothing missing → celebratory state |
| F7 | Freelancer Dashboard | `/freelancer` | greeting, completeness card, search bar, categories rail, recommended jobs, nearby jobs, recent jobs, application summary chips | L/E/∅ per section, partial △ if one section fails |
| F8 | Explore Jobs | `/freelancer/jobs` | list + sort + filter bar (category, city, salary range, type, experience, skills, date) | pagination, "no results → widen filters" |
| F9 | Job Details | `/freelancer/jobs/:id` | all fields per §7.4 + business logo/name + report/share | `ALREADY_APPLIED` disables apply; job closed → banner replaces actions |
| F10 | Apply sheet | modal | attached CV selector, cover note, profile-visible consent | idempotent submit; quota/kyc block `!` |
| F11 | Application submitted | route result | confirmation + "track application" + "browse more" | — |
| F12 | Applications | `/freelancer/applications` | tabs: All / Active / Closed; status chips, timestamps | ∅ with "find jobs" CTA |
| F13 | Application Details | `/freelancer/applications/:id` | status timeline, job summary, interview card, restaurant notes (only what's shared) | withdraw available per status |
| F14 | Withdraw dialog | modal | irreversible warning, reason (optional) | — |
| F15 | Saved Jobs | `/freelancer/saved` | list, unsave swipe/button, saved date | ∅ with explanation of saving |
| F16 | Freelancer Profile | `/freelancer/profile` | header (photo, name, title), completeness, sections, settings entry | — |
| F17 | Edit Personal Info | `/freelancer/profile/personal` | fields from F1 | — |
| F18 | Manage Skills | `/freelancer/profile/skills` | searchable catalog chips + custom | — |
| F19 | Manage Experience | `/freelancer/profile/experience` (+`/new`, `/:id/edit`) | list + form | delete confirm |
| F20 | Manage Education | `/freelancer/profile/education` (+`/new`, `/:id/edit`) | list + form | — |
| F21 | Manage Documents | `/freelancer/profile/documents` | CV, certificates, "make default CV" | private notice; signed-URL preview |
| F22 | Job Preferences | `/freelancer/profile/preferences` | categories, salary, hours, availability | — |
| F23 | Report Job sheet | modal | reason list + note | submits to moderation |
| F24 | Search | `/freelancer/search` | full-text jobs + recent searches | debounce 300 ms |

## 4. Restaurant experience

| # | Screen | Route | Content | States / notes |
|---|---|---|---|---|
| R1 | Restaurant Dashboard | `/restaurant` | business header, subscription card, KPI tiles (active jobs, total/new applicants, shortlisted, upcoming interviews), quick actions, recent activity | `!` plan inactive → banner + paywall sheet on gated actions |
| R2 | Business Profile | `/restaurant/profile` | logo, name, description, contact, address, category, branches | admin-locked fields shown read-only with a lock icon + "request change" |
| R3 | Edit Business Profile | `/restaurant/profile/edit` | editable subset only | server rejects locked fields with 422 |
| R4 | Branches | `/restaurant/profile/branches` (+`/new`, `/:id/edit`) | branch list, address, phone, hours | delete blocked if referenced by a job |
| R5 | Jobs list | `/restaurant/jobs` | tabs All/Active/Drafts/Paused/Expired/Closed; cards with title, date, applicants, status, deadline | ∅ per tab |
| R6 | Job form (3 steps) | `/restaurant/jobs/new`, `/restaurant/jobs/:id/edit` | Basics → Requirements → Compensation & deadline, per §8.3 | draft autosave; publish validation |
| R7 | Job details (owner view) | `/restaurant/jobs/:id` | posting preview, stats, applicant count, actions (edit/pause/reopen/close/duplicate) | status-dependent action set |
| R8 | Publish result sheet | modal | success + "share" + "view applicants"; or `SUBSCRIPTION_LIMIT_REACHED` with upgrade path | — |
| R9 | Applicants | `/restaurant/applicants` | filters (job, status, experience, skills, date), list with avatar, headline, match signals | ∅: "no applicants yet — boost your post" |
| R10 | Applicant Profile | `/restaurant/applicants/:id` | snapshot + live profile, CV preview/download, skills, experience, status controls, notes, contact (masked until shortlisted) | `!` foreign application → not-found state |
| R11 | Status change sheet | modal | Shortlist / Reject (reason) / Accept, confirm | writes history entry |
| R12 | Schedule Interview | `/restaurant/applicants/:id/interview` | date, time, location, type (in-person/phone/video-external), notes | sends notification; conflict warning |
| R13 | Interviews | `/restaurant/interviews` | upcoming/past, grouped by day | ∅ explanation |
| R14 | Applicant Notes | `/restaurant/applicants/:id/notes` | internal note timeline | never visible to candidate |
| R15 | Supplier Directory | `/restaurant/suppliers` | search, category chips, coverage filter, featured section, cards (logo, name, badges, categories, coverage) | pagination; featured only if plan allows per config |
| R16 | Supplier Details | `/restaurant/suppliers/:id` | description, coverage, contact (phone/WhatsApp → tracked), product catalog grid, images, prices/MOQ | no cart/checkout anywhere |
| R17 | Product Details (directory) | `/restaurant/suppliers/:id/products/:productId` | images, description, price or "contact for price", unit, MOQ, availability | — |
| R18 | Subscription | `/restaurant/subscription` | current plan card, features, dates, days remaining, payment history, renew/upgrade | status variants: active/expiring/expired/pending review |
| R19 | Plan comparison | `/restaurant/subscription/plans` | server-driven feature matrix by audience | prices from API only |
| R20 | Payment instructions | `/restaurant/subscription/pay` | plan summary, amount, transfer details (from config), copy-to-clipboard, steps | — |
| R21 | Upload payment proof | `/restaurant/subscription/pay/proof` | amount, method, reference, receipt image/PDF upload | validation; resumable |
| R22 | Payment request details | `/restaurant/subscription/payments/:id` | status timeline, admin decision + reason, resubmit when rejected | — |
| R23 | Restaurant Analytics | `/restaurant/analytics` | totals, applicants per job chart, shortlisted/interviews/accepted, monthly activity | ∅ real zeros with guidance; advanced metrics gated `!` |

## 5. Supplier experience

| # | Screen | Route | Content | States / notes |
|---|---|---|---|---|
| S1 | Supplier Dashboard | `/supplier` | name, logo, verification badge, subscription card, KPIs (total/active products, profile views, product views, contact clicks), quick actions | `!` subscription lapse banner |
| S2 | Supplier Profile | `/supplier/profile` | business name, logo, description, phone, WhatsApp, email, address, coverage areas, categories, working hours | locked fields read-only |
| S3 | Edit Supplier Profile | `/supplier/profile/edit` | editable subset | — |
| S4 | Coverage Areas | `/supplier/profile/coverage` | multi-select cities/governorates | at least one required to publish |
| S5 | Products | `/supplier/products` | grid/list toggle, search, category + status + availability filters | ∅: "add your first product" |
| S6 | Product form | `/supplier/products/new`, `/:id/edit` | name, category, description, images (main + additional), price / contact-for-price, unit, MOQ, availability, specs, tags | draft autosave; plan image limit `!` |
| S7 | Product details (owner) | `/supplier/products/:id` | preview as restaurant sees it, status banner, submit/hide/availability actions | rejection reason shown |
| S8 | Image manager | `/supplier/products/:id/images` | reorder, set main, delete | — |
| S9 | Supplier Analytics | `/supplier/analytics` | profile views, product views, phone/WhatsApp clicks, most-viewed products, 30/90-day trend | real events only; advanced gated |
| S10 | Supplier Subscription | `/supplier/subscription` | same shape as R18 | — |
| S11 | Supplier plans | `/supplier/subscription/plans` | feature matrix by audience | — |
| S12 | Supplier payment flow | `/supplier/subscription/pay`, `/proof`, `/payments/:id` | same shape as R20–R22 | shared widgets, shared API |
| S13 | Publish limit sheet | modal | `SUBSCRIPTION_LIMIT_REACHED` explanation + upgrade | — |

## 6. Shared / platform screens

| # | Screen | Route | Content | States / notes |
|---|---|---|---|---|
| P1 | Notifications | `/{role}/notifications` | grouped inbox, category filter, mark-all-read, unread styling | deep links resolve per role |
| P2 | Notification preferences | `/settings/notifications` | toggles per category | server-persisted |
| P3 | Settings | `/{role}/settings` (from Profile) | language, notifications, password, phone, legal, support, about, logout | — |
| P4 | Language | `/settings/language` | Arabic / English, immediate switch | persists locale to profile |
| P5 | Help & Support | `/support` | FAQ categories, search, contact channels | server-provided, localized |
| P6 | New Ticket | `/support/new` | category, subject, message, attachment | attaches account type + tenant |
| P7 | Ticket list | `/support/tickets` | status, last message, timestamps | — |
| P8 | Ticket thread | `/support/tickets/:id` | message bubbles, admin replies, close/reopen | — |
| P9 | Legal | `/legal/:doc` | terms, privacy, about-us from CMS/config | versioned |
| P10 | About | `/about` | version, build, licenses, onboarding replay | — |
| P11 | Logout confirm | modal | "log out" vs "log out of all devices" | — |
| P12 | Offline / global error | overlay | retry, "you're offline" | connectivity-aware |
| P13 | Force update | `/force-update` | min supported version, store link | non-dismissible |
| P14 | Maintenance | `/maintenance` | scheduled maintenance message | non-dismissible |

**Screen count for the app: 89** (5 entry + 13 auth + 24 freelancer + 23 restaurant + 13 supplier + 14 shared, with 3 modal sheets counted separately where noted). Plus reusable media viewer, image cropper, and calendar/date-time pickers as widgets, not screens.

## 7. Admin Dashboard (separate Next.js app — reference only)

| Area | Screens |
|---|---|
| Auth | Admin login (email+password, TOTP), forgot/reset |
| Overview | Platform KPIs (accounts by type, active subscriptions, revenue logged, jobs live, products live) |
| Restaurants | list/filters, create (multi-step with business record), detail (edit, credentials, activation resend, verified toggle, suspend), subscription assign/extend |
| Suppliers | same shape, plus product moderation queue |
| Freelancers | list/search, detail, suspend, documents review, reports |
| Jobs | all jobs, moderation queue (if O3 enabled), force close, reports |
| Plans & features | plan CRUD, feature matrix editing per audience, price/duration, limits |
| Payments | queue with proof preview, approve/reject with reason, history, export |
| Catalogue | job categories, product categories, skills, cities/governorates, business categories, FAQ content |
| Platform | notifications broadcast, reports/complaints, support tickets inbox, audit log viewer, app config (versions, payment instructions, contact channels) |

---

## 8. Screens explicitly **not** built (and why)

| Not built | Reason |
|---|---|
| Restaurant/Supplier signup | §2, §18 — impossible by design, not merely hidden |
| Cart, checkout, orders, delivery | §8.7 — discovery + direct contact only |
| Chat / in-app messaging between restaurant and freelancer | not requested; contact is via phone per privacy rules. Adding chat would need moderation policy, abuse handling and a whole new data domain |
| In-app video interviews | out of scope; interview records carry type/location only |
| Online payment gateway | §8.9/§9.6 |
| Job seeker resume "builder" exporting PDF | not requested; CV is an uploaded document |
| Admin functions inside mobile | §11 — admin dashboard is separate |
| Social feed / posts / likes | not requested |
| Map-first browse | v1 uses list + location filters; a map browse is a Phase 2 candidate after density exists in Tanta |
