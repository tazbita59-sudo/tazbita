# 10 — Design System (Phase 2)

One visual language, three temperaments. The app must feel like the same product whether you are applying for a job or managing a catalog, while each role's dashboard reads differently at a glance. This is achieved with **one component library and one token set, plus a per-role accent** — not three themes.

## 1. Brand direction

The product is a local, trustworthy marketplace in Tanta. The visual register should be *warm and workmanlike*, not corporate-blue SaaS and not food-app playful. References named in §6 (LinkedIn, Indeed, Talabat) point to: strong information hierarchy, dense-but-breathable lists, prominent primary actions, and photography of real businesses.

| Token role | Value (light) | Use |
|---|---|---|
| `brand.primary` | `#0E5C4A` deep green | primary actions, selected states, brand marks |
| `brand.primaryPressed` | `#0A4739` | pressed |
| `brand.accent` | `#E2A03F` amber | highlights, featured badges, rating-like accents |
| `role.freelancer` | `#1F6FB2` blue | freelancer accent (chips, progress) |
| `role.restaurant` | `#C2571E` terracotta | restaurant accent |
| `role.supplier` | `#0F7C79` teal | supplier accent |
| `surface` | `#FFFFFF` | cards, sheets |
| `surfaceSunken` | `#F6F4F1` warm off-white | app background |
| `border` | `#E6E1DA` | dividers, input borders |
| `text.primary` | `#1A1A18` | headings, body |
| `text.secondary` | `#5C5751` | metadata |
| `text.tertiary` | `#8B857D` | timestamps, hints |
| `success` `#1E7A47` · `warning` `#B7791F` · `danger` `#B3261E` · `info` `#2563A8` | | status semantics |

Role accent usage is limited to: avatar ring, active tab indicator tint, dashboard hero gradient stop, and role labels. Buttons stay `brand.primary` everywhere so the primary action never changes color by role.

Status colors are semantic and fixed: application statuses, job statuses, product statuses and payment statuses all map to `neutral | info | warning | success | danger`, with the label carrying the meaning. Never color-only.

## 2. Typography

Arabic sets the metrics; English follows.

| Style | Arabic | English | Size / line-height | Use |
|---|---|---|---|---|
| Display | IBM Plex Sans Arabic 700 | Inter 700 | 28 / 1.5 | onboarding hero |
| H1 | 600 | 700 | 24 / 1.5 | screen titles |
| H2 | 600 | 600 | 20 / 1.55 | section headers |
| Body L | 400 | 400 | 16 / 1.7 | paragraphs, job description |
| Body M | 400 | 400 | 14 / 1.7 | list content |
| Label | 500 | 500 | 13 / 1.4 | field labels, tabs |
| Caption | 400 | 400 | 12 / 1.5 | timestamps, helper text |

Rules that prevent the usual Arabic rendering failures:

- **No fixed-height text containers.** Arabic ascenders/descenders and diacritics need ~10% more vertical room; use `IntrinsicHeight`/flexible padding, never `height: 20`.
- Arabic line-height ≥ 1.6 for body text; do not set `letterSpacing` (it breaks Arabic joining).
- Numerals: Arabic-Indic digits (`٠١٢٣`) are **not** used by default for phones, prices, dates or IDs — Egypt's app market overwhelmingly reads Western digits. `NumberFormat` uses `ar_EG` with `latn` numbering (`DecimalFormatSymbols` overridden) and `EG` currency symbol placement. A Settings toggle can be added later; it is not v1.
- Font fallback: IBM Plex Sans Arabic includes Latin, so mixed strings ("كاشير Part-time") don't jump fonts mid-line.
- Bundle the three weights used (400/500/600/700) as subsets; do not ship the full family (app size).

## 3. Layout, spacing, shape

- **4-px spacing scale**: 4, 8, 12, 16, 20, 24, 32, 40. Screen gutter 16; card padding 16; list row vertical 12.
- **Radius**: 12 (inputs, chips), 16 (cards), 20 (bottom sheets, images), 999 (pills, avatars).
- **Elevation**: one subtle shadow for cards (`0 1 2 rgba(26,26,24,.06)`) and nothing else. Depth is communicated by surface contrast, not by stacked shadows. This also keeps long list scrolling cheap on mid-range Android.
- **Density**: restaurant applicant and supplier product lists are dense (64-px avatar rows, 2-line max with ellipsis); freelancer job feed is airier (salary and location visible without tapping).
- **Grid**: single column ≤ 599 dp; product catalog 2-column above 480 dp; admin-style tables do not exist in the app.

## 4. Component library (`core/shared_widgets`)

Built once, used by all three roles. Each has: default, pressed, disabled, loading, error, RTL variants.

| Component | Notes |
|---|---|
| `PrimaryButton` / `SecondaryButton` / `TextButton` | 48 dp min height; loading state replaces label with spinner, keeps width |
| `AppTextField` | label, helper, error, prefix/suffix, RTL-aware, OTP variant |
| `OtpInput` | 6 boxes, auto-advance, paste support, paste fills all |
| `PasswordField` | visibility toggle, strength meter |
| `SectionHeader` | title + optional "see all" (mirrored chevron in RTL) |
| `AppCard` | tap ripple, optional trailing chevron |
| `JobCard` | title, business + verified, city, salary, type/shift chips, saved toggle, status ribbon when applied |
| `ApplicantRow` | avatar, name, desired title, status chip, date |
| `ProductCard` | image, name, price or "السعر عند الطلب", unit, MOQ, status dot |
| `SupplierCard` | logo, name, verification badge, category chips, coverage line |
| `StatusChip` | semantic color + localized label, never color-only |
| `SkillChip` / `FilterChipGroup` | multi-select, clear-all |
| `KpiTile` | value, label, delta (only when a delta exists) |
| `CompletenessRing` | profile completion, with next-step CTA |
| `Timeline` | application status history, payment history |
| `EmptyState` | illustration, one-line explanation, one action |
| `ErrorState` | code-aware message + retry + support link |
| `LoadingSkeleton` | shimmer matching final layout (no spinners for lists) |
| `UnsavedChangesDialog`, `ConfirmSheet`, `ReasonPickerSheet` | consistent destructive patterns |
| `DocumentTile` | file name, size, kind icon, private-lock hint, preview/download |
| `LanguagePill`, `RoleBadge`, `VerificationBadge` | |
| `UpgradeSheet` | `SUBSCRIPTION_LIMIT_REACHED` explanation + plan cards |

Design review gate: a component is added to the library only when at least two roles use it, otherwise it stays local to the feature. That prevents a 200-widget `shared` folder.

## 5. Screen composition per role (visual differentiation)

| | Freelancer | Restaurant | Supplier |
|---|---|---|---|
| Dashboard hero | greeting + completeness ring on warm surface | business logo + subscription strip + KPI grid | verification badge + views strip + KPI grid |
| Primary action | Search jobs | Create job post | Add product |
| Core list | job feed (airier) | applicant queue (dense) | product grid (visual) |
| Accent | blue | terracotta | teal |
| Empty-state illustration | search/jobs | applicants | catalog |

## 6. Localization & RTL implementation rules

1. `MaterialApp.router` with `locale: Locale('ar')` default, `supportedLocales: [ar, en]`, `localizationsDelegates` including `GlobalMaterialLocalizations`.
2. All strings via ARB (`app_ar.arb` is the source of truth; `app_en.arb` mirrors it). CI fails on (a) a hardcoded Arabic or English literal in `lib/`, (b) a missing `en` key for an `ar` key.
3. Directional layout only: `EdgeInsetsDirectional`, `AlignmentDirectional`, `BorderRadiusDirectional`, `textAlign: TextAlign.start`. Grep for `EdgeInsets.only(left:` in review.
4. Icons that imply direction (chevrons, back arrows, "next") use `Directionality`-aware widgets or `Transform.flip`; icons that don't (search, filter, cart-free) are never mirrored.
5. Numbers, currency, dates and relative time through `intl` with the active locale: `١٢ نوفمبر` is *not* the target; `12 نوفمبر 2026` is. Relative: "منذ 3 أيام" / "3 days ago".
6. Phone formatting shows local style `010 1234 5678` for EG numbers in display contexts, E.164 internally.
7. Test matrix: every golden test runs twice (ar RTL / en LTR); long strings use `maxLines` + ellipsis and are tested with a 1.3× text scale.

## 7. Accessibility

- Contrast ≥ 4.5:1 for body text (the amber accent fails on white — use it only on dark or as a badge background with dark text).
- Touch targets ≥ 48 dp; icon buttons get 48 dp tap area even at 24 dp glyph.
- `Semantics` labels on icon-only controls, in the active locale.
- Text scale up to 1.3 must not clip: forms scroll, KPI grids reflow to 2 columns.
- Screen-reader order follows logical (not visual) order — matters for RTL plus badges.
- No information conveyed by color alone (status chips carry text; salary uses a label not just green).

## 8. Motion

- 150–200 ms for state transitions, 250 ms for sheet entry, standard ease-out.
- Shared-element transition on image → detail only.
- No looping decorative animation except the splash logo (≤ 1 s).
- Respect `MediaQuery.disableAnimations` (accessibility) by dropping to instant transitions.

## 9. Dark mode

Not shipped in v1. Tokens are structured as a `ThemeExtension` so a dark palette can be added without touching widgets, but shipping it now would double the golden-test matrix for a market where light is the default. Explicitly out of scope, not forgotten.

## 10. Design deliverables before Flutter work starts

1. Token sheet (the table in §1 as code: `AppColors`, `AppSpacing`, `AppRadii`, `AppTypography`).
2. Component gallery screen (dev-only route, `--dart-define=GALLERY=true`) rendering every component in both locales and all states — this is how components get reviewed without hunting through features.
3. High-fidelity mockups for the 12 highest-traffic screens: splash/onboarding/account selection, the three logins, freelancer dashboard + job details + apply, restaurant dashboard + job form + applicant profile, supplier dashboard + product form. Remaining screens are composed from the library, not individually designed.
4. Icon set decision (one family, e.g. Lucide/rounded) and illustration style (flat, single-accent, neutral figures).
