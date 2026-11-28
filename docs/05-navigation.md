# 05 — Navigation Structure

## 1. Principles

1. **Three shells, one router.** The app has one `GoRouter` instance with three `StatefulShellRoute`s. Role determines which shell branch tree is active; there is no second `MaterialApp`.
2. **Navigation is derived, never trusted.** `bottomNavigationBar` items, tab visibility and route access all read the same `SessionState`. Deep links are re-checked by the router redirect *and* by the API.
3. **Tab state is preserved per shell** so switching from Applicants back to Dashboard does not reset scroll or filters — this is why `StatefulShellRoute.indexedStack` is used rather than `Navigator.push`.
4. **Every route is addressable** (deep-linkable) except transient modals and the forced-change-password flow.

## 2. Router tree

```dart
GoRouter(
  initialLocation: '/splash',
  refreshListenable: sessionController,     // re-evaluates redirect on session change
  redirect: authGuard,
  routes: [
    GoRoute(path: '/splash', ...),
    GoRoute(path: '/onboarding', ...),
    GoRoute(path: '/welcome', ...),
    GoRoute(path: '/select-account-type', ...),

    // Auth group (unauthenticated). These live under /auth/* so they never
    // collide with the role shells ('/freelancer' vs '/freelancer/login').
    GoRoute(path: '/auth/freelancer-signup', ...),
    GoRoute(path: '/auth/verify-otp', ...),
    GoRoute(path: '/auth/freelancer-login', ...),
    GoRoute(path: '/auth/restaurant-login', ...),
    GoRoute(path: '/auth/supplier-login', ...),
    GoRoute(path: '/auth/forgot-password', ...),   // planned
    GoRoute(path: '/auth/reset-password', ...),    // planned
    GoRoute(path: '/auth/activate', ...),
    GoRoute(path: '/auth/suspended', ...),         // planned

    // ── Freelancer shell ─────────────────────────────────────────────
    StatefulShellRoute.indexedStack(
      builder: (_, __, shell) => FreelancerShell(navigationShell: shell),
      branches: [
        StatefulShellBranch(routes: [GoRoute(path: '/freelancer', ...)]),
        StatefulShellBranch(routes: [GoRoute(path: '/freelancer/jobs', ...)]),
        StatefulShellBranch(routes: [GoRoute(path: '/freelancer/applications', ...)]),
        StatefulShellBranch(routes: [GoRoute(path: '/freelancer/saved', ...)]),
        StatefulShellBranch(routes: [GoRoute(path: '/freelancer/profile', ...)]),
      ],
    ),

    // ── Restaurant shell ─────────────────────────────────────────────
    StatefulShellRoute.indexedStack( ... '/restaurant', '/restaurant/jobs',
      '/restaurant/applicants', '/restaurant/suppliers', '/restaurant/profile' ...),

    // ── Supplier shell ───────────────────────────────────────────────
    StatefulShellRoute.indexedStack( ... '/supplier', '/supplier/products',
      '/supplier/analytics', '/supplier/subscription', '/supplier/profile' ...),

    // Shared, role-agnostic (pushed above the shell)
    GoRoute(path: '/support', ...),
    GoRoute(path: '/settings/:section', ...),
    GoRoute(path: '/legal/:doc', ...),
    GoRoute(path: '/force-update', ...),
    GoRoute(path: '/maintenance', ...),
  ],
)
```

Detail routes (`/freelancer/jobs/:id`, `/restaurant/applicants/:id`, `/supplier/products/:id`, …) are nested `GoRoute`s inside their branch so the correct tab stays highlighted while the detail page is open, and back returns to the tab with its state intact.

## 3. Bottom navigation per role (§10)

| Freelancer | Restaurant | Supplier |
|---|---|---|
| Home `/freelancer` | Dashboard `/restaurant` | Dashboard `/supplier` |
| Explore Jobs `/freelancer/jobs` | Jobs `/restaurant/jobs` | Products `/supplier/products` |
| Applications `/freelancer/applications` | Applicants `/restaurant/applicants` | Analytics `/supplier/analytics` |
| Saved Jobs `/freelancer/saved` | Suppliers `/restaurant/suppliers` | Subscription `/supplier/subscription` |
| Profile `/freelancer/profile` | Profile `/restaurant/profile` | Profile `/supplier/profile` |

Implementation notes that prevent the usual bugs:

- Items come from a `List<NavItem>` produced by a `navigationFor(accountType)` provider — not a single list with conditional `null`s. A role with a capability-gated tab (none in v1) would filter here, and the branch list must shrink accordingly, so capability changes that remove a tab are handled by rebuilding the router key with a `ValueKey(navVersion)`.
- Arabic labels come from ARB. Icons are direction-agnostic (no chevrons that must flip). Labels must fit at 360 dp width in Arabic — a design constraint, not a code one: five tabs max, short words (`الرئيسية`, `الوظائف`, `الطلبات`, `المحفوظة`, `حسابي`).
- Unread notification badge lives in the shell AppBar, not in the tab bar.

## 4. Redirect guard

```dart
FutureOr<String?> authGuard(BuildContext ctx, GoRouterState state) {
  final s = ref.read(sessionControllerProvider);
  final loc = state.matchedLocation;
  const publicRoutes = {'/splash', '/onboarding', '/welcome',
      '/select-account-type', '/freelancer/login', '/freelancer/signup',
      '/restaurant/login', '/supplier/login', '/forgot-password',
      '/reset-password', '/activate', '/legal', '/force-update', '/maintenance'};

  if (s.isRestoring) return '/splash';              // don't flash the wrong screen
  if (s.forceUpdate) return '/force-update';
  if (s.maintenance && !s.isAdmin) return '/maintenance';

  if (!s.isAuthenticated) {
    return publicRoutes.any(loc.startsWith) ? null : '/select-account-type';
  }

  // Authenticated but not usable yet
  if (s.mustChangePassword && !loc.startsWith('/settings/password')) {
    return '/settings/password';
  }
  if (s.user.status == AccountStatus.invited && !loc.startsWith('/activate')) {
    return '/activate';
  }
  if (s.user.status == AccountStatus.suspended) {
    return loc.startsWith('/suspended') ? null : '/suspended';
  }
  if (s.profileIncomplete && !loc.startsWith('/freelancer/onboarding')) {
    return '/freelancer/onboarding/personal';       // freelancers only
  }

  // Role fence: the important part
  final home = switch (s.user.accountType) {
    AccountType.freelancer => '/freelancer',
    AccountType.restaurant => '/restaurant',
    AccountType.supplier   => '/supplier',
    AccountType.admin      => '/suspended',         // admin uses the web dashboard
  };
  final rolePrefix = '/${s.user.accountType.name}';
  final inSharedArea = loc.startsWith('/support') || loc.startsWith('/settings') ||
      loc.startsWith('/notifications') || loc.startsWith('/legal');
  if (!inSharedArea && !loc.startsWith(rolePrefix)) return home;
  if (loc == '/' ) return home;

  // Root tab paths are not "logged out" screens for an authenticated user
  return null;
}
```

Three properties this guard must keep, each with a test:

1. A freelancer navigating to `/restaurant/applicants` (from a crafted link) lands on `/freelancer`.
1a. An authenticated user opening any `/auth/*` route is sent to their role home.
2. After a plan approval in another tab/device, a pull-to-refresh on the shell re-fetches `/auth/session` and `refreshListenable` re-runs the guard, which now allows a previously gated action. No restart required.
3. Logout from *any* screen clears the session, and the guard sends the user to `/select-account-type` regardless of history stack.

## 5. Deep links

| Link | Resolves to | Guard behaviour |
|---|---|---|
| `https://<host>/j/{jobId}` | Job details (freelancer) | anonymous → job preview + "log in to apply"; wrong role → role home with a toast |
| `https://<host>/a/{applicationId}` | Application details (freelancer) | restaurant/supplier → home |
| `https://<host>/auth/activate?t=…` | Activation | token preview; expired → support CTA |
| `https://<host>/auth/reset?t=…` | Reset password | single use |
| `https://<host>/n/{notificationId}` | Subject of the notification | re-fetched by id; if not found for this principal → home |
| `https://<host>/s/{supplierId}` | Supplier detail (restaurant) | freelancer → home |

Android configuration: one `intent-filter` with a verified `https` host (`autoVerify="true"`) plus the custom scheme `marketplace://` as a fallback for links that arrive through third-party apps. FCM payloads use `click_action` with the internal route, never raw remote URLs.

Push → route mapping must be a server-supplied **route key**, not a URL the client blindly follows: the payload carries `{type: "APPLICATION_STATUS", applicationId}` and the client builds the route. That keeps a compromised FCM payload from driving the app to an arbitrary screen.

## 6. Navigation behaviour details

- **Back from a shell root tab:** tab 0 exits the app (with a "double back to exit" toast on Android); other tabs return to tab 0. Standard for this app class.
- **Modals:** bottom sheets for filters, apply, status changes, share, payment instructions; full-screen dialogs for image viewers and PDF previews. Modals return typed results (`bool?`, `JobStatusDraft?`) via `await` — no global event buses.
- **Transitions:** platform-default on Android (`ZoomPageTransitionsBuilder`), no custom hero animations beyond image-to-detail shared-element on job/product cards. Cheap, and it keeps RTL safe.
- **Scroll restoration** per branch is on (`PageStorageKey`), because recruiters bounce between lists constantly.
- **RTL:** the router is locale-agnostic; all directional widgets use `EdgeInsetsDirectional`, `AlignmentDirectional`, and `TextDirection` from locale. Back-swipe/back-button semantics are unchanged in Arabic. Chevrons are flipped via `Directionality`, not by swapping icon assets.

## 7. Navigation tests (Phase 8)

- Guard matrix: for each of {anon, freelancer, restaurant, supplier, invited, suspended, mustChangePassword} × {each shell root, a detail route, a shared route} assert the resolved location.
- Deep link suite: cold start with each link type, warm start, and while logged in as the wrong role.
- Tab state preservation: scroll + filter a job list, switch tabs, return, assert state intact.
- Session expiry mid-flow: open a detail, expire the token, assert the re-login sheet appears and returns to the same detail.
