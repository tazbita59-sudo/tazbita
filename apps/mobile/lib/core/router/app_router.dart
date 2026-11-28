import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/account/account_edit_screen.dart';
import '../../features/account_selection/account_selection_screen.dart';
import '../../features/admin/admin_accounts_screen.dart';
import '../../features/admin/admin_businesses_screen.dart';
import '../../features/admin/admin_create_account_screen.dart';
import '../../features/admin/admin_logs_screen.dart';
import '../../features/admin/admin_overview_screen.dart';
import '../../features/auth/activation_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/otp_screen.dart';
import '../../features/auth/signup_screen.dart';
import '../../features/freelancer/applications/applications_screen.dart';
import '../../features/freelancer/dashboard/freelancer_home_screen.dart';
import '../../features/freelancer/jobs/job_detail_screen.dart';
import '../../features/freelancer/jobs/jobs_screen.dart';
import '../../features/freelancer/profile/freelancer_profile_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/onboarding/splash_screen.dart';
import '../../features/onboarding/welcome_screen.dart';
import '../../features/placeholders/placeholder_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/restaurant/applicants/applicant_detail_screen.dart';
import '../../features/restaurant/applicants/applicants_screen.dart';
import '../../features/restaurant/dashboard/restaurant_dashboard_screen.dart';
import '../../features/restaurant/jobs/job_applicants_screen.dart';
import '../../features/restaurant/jobs/post_job_screen.dart';
import '../../features/restaurant/jobs/restaurant_jobs_screen.dart';
import '../../features/restaurant/suppliers/supplier_detail_screen.dart';
import '../../features/restaurant/suppliers/supplier_directory_screen.dart';
import '../../features/supplier/dashboard/supplier_dashboard_screen.dart';
import '../../features/supplier/products/supplier_import_screen.dart';
import '../../features/supplier/products/supplier_products_screen.dart';
import '../auth/models.dart';
import '../auth/session_controller.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import 'role_shell.dart';

/// Public routes reachable without a session.
const _publicLocations = {
  '/onboarding',
  '/welcome',
  '/select-account-type',
  '/auth/freelancer-login',
  '/auth/restaurant-login',
  '/auth/cafe-login',
  '/auth/supplier-login',
  '/auth/freelancer-signup',
  '/auth/verify-otp',
  '/auth/activate',
  '/unsupported-account',
};

String? _guard(Ref ref, GoRouterState state, {required bool adminOnly}) {
  final session = ref.read(sessionControllerProvider);
  final location = state.matchedLocation;

  if (session.isBooting) return location == '/splash' ? null : '/splash';

  // The admin build has exactly one door: the platform sign-in.
  if (adminOnly) {
    if (!session.isAuthenticated) {
      return location == '/auth/admin-login' ? null : '/auth/admin-login';
    }
    if (session.accountType != AccountType.admin) {
      return location == '/unsupported-account' ? null : '/unsupported-account';
    }
    if (location == '/auth/admin-login' || location == '/splash') return '/admin';
    if (location == '/admin' || location.startsWith('/admin/')) return null;
    return '/admin';
  }

  if (!session.isAuthenticated) {
    if (location == '/splash') return '/onboarding';
    if (_publicLocations.contains(location)) return null;
    return '/select-account-type';
  }

  final accountType = session.accountType;
  // Admin sessions belong to the standalone admin app.
  if (accountType == null || accountType == AccountType.admin) {
    return location == '/unsupported-account' ? null : '/unsupported-account';
  }

  if (location == '/splash' || _publicLocations.contains(location)) {
    return accountType.routePrefix;
  }

  final prefix = accountType.routePrefix;
  final inRole = location == prefix || location.startsWith('$prefix/');
  if (!inRole) return prefix;

  return null;
}

/// Routes for the standalone admin app — platform sign-in plus the /admin
/// shell, nothing else.
List<RouteBase> _adminRoutes() => [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(
        path: '/auth/admin-login',
        builder: (_, __) => const LoginScreen(accountType: AccountType.admin),
      ),
      GoRoute(
        path: '/unsupported-account',
        builder: (context, __) => _WrongAccountScreen(message: context.l10n.adminWrongAccount),
      ),
      GoRoute(
        path: '/admin/create-account',
        builder: (_, __) => const AdminCreateAccountScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => RoleShellScaffold(
          navigationShell: shell,
          accountType: AccountType.admin,
        ),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/admin', builder: (_, __) => const AdminOverviewScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/admin/accounts', builder: (_, __) => const AdminAccountsScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/admin/businesses', builder: (_, __) => const AdminBusinessesScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/admin/logs', builder: (_, __) => const AdminLogsScreen())],
          ),
        ],
      ),
    ];

/// Shown when the session's role does not belong to this build.
class _WrongAccountScreen extends ConsumerWidget {
  const _WrongAccountScreen({required this.message});

  final String message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.block, size: 40, color: context.palette.textTertiary),
              const SizedBox(height: AppSpacing.md),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton(
                onPressed: () => ref.read(sessionControllerProvider.notifier).logout(),
                child: Text(l10n.logout),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final routerProvider = Provider.family<GoRouter, bool>((ref, adminOnly) {
  final refresh = ValueNotifier<int>(0);
  ref.listen<SessionState>(sessionControllerProvider, (_, __) => refresh.value++);

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) => _guard(ref, state, adminOnly: adminOnly),
    routes: adminOnly
        ? _adminRoutes()
        : [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
      GoRoute(path: '/welcome', builder: (_, __) => const WelcomeScreen()),
      GoRoute(path: '/select-account-type', builder: (_, __) => const AccountSelectionScreen()),

      // Authentication (outside the role shells so the tab bar is never shown)
      GoRoute(
        path: '/auth/freelancer-login',
        builder: (_, __) => const LoginScreen(accountType: AccountType.freelancer),
      ),
      GoRoute(
        path: '/auth/restaurant-login',
        builder: (_, __) => const LoginScreen(accountType: AccountType.restaurant),
      ),
      // Cafés are restaurant accounts tagged with the «كافيه» category on the
      // platform side, so both doors lead to the same role shell.
      GoRoute(
        path: '/auth/cafe-login',
        builder: (_, __) => const LoginScreen(accountType: AccountType.restaurant),
      ),
      GoRoute(
        path: '/auth/supplier-login',
        builder: (_, __) => const LoginScreen(accountType: AccountType.supplier),
      ),
      GoRoute(path: '/auth/freelancer-signup', builder: (_, __) => const SignupScreen()),
      GoRoute(
        path: '/auth/verify-otp',
        builder: (_, state) => OtpScreen(verificationId: state.extra as String? ?? ''),
      ),
      GoRoute(
        path: '/auth/activate',
        builder: (_, state) => ActivationScreen(initialToken: state.extra as String?),
      ),
      GoRoute(
        path: '/unsupported-account',
        builder: (context, __) => _WrongAccountScreen(message: context.l10n.adminAccountInPartnerApp),
      ),

      // ── Freelancer ─────────────────────────────────────────────────────
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => RoleShellScaffold(
          navigationShell: shell,
          accountType: AccountType.freelancer,
        ),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/freelancer', builder: (_, __) => const FreelancerHomeScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/freelancer/jobs',
                builder: (_, __) => const JobsScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, state) => JobDetailScreen(jobId: state.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/freelancer/applications',
                builder: (_, __) => const ApplicationsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/freelancer/saved',
                builder: (context, __) => PlaceholderScreen(title: context.l10n.navSaved),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/freelancer/profile',
                builder: (_, __) => const FreelancerProfileScreen(),
                routes: [
                  GoRoute(path: 'settings', builder: (_, __) => const ProfileScreen()),
                ],
              ),
            ],
          ),
        ],
      ),

      // ── Restaurant ─────────────────────────────────────────────────────
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => RoleShellScaffold(
          navigationShell: shell,
          accountType: AccountType.restaurant,
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/restaurant',
                builder: (_, __) => const RestaurantDashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/restaurant/jobs',
                builder: (_, __) => const RestaurantJobsScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (_, __) => const PostJobScreen(),
                  ),
                  GoRoute(
                    path: ':id/applicants',
                    builder: (_, state) => JobApplicantsScreen(jobId: state.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/restaurant/applicants',
                builder: (_, __) => const ApplicantsScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, state) =>
                        ApplicantDetailScreen(applicationId: state.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/restaurant/suppliers',
                builder: (_, __) => const SupplierDirectoryScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, state) =>
                        SupplierDetailScreen(supplierId: state.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/restaurant/profile',
                builder: (_, __) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (_, __) => const AccountEditScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),

      // ── Supplier ───────────────────────────────────────────────────────
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => RoleShellScaffold(
          navigationShell: shell,
          accountType: AccountType.supplier,
        ),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/supplier', builder: (_, __) => const SupplierDashboardScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/supplier/products',
                builder: (_, __) => const SupplierProductsScreen(),
                routes: [
                  GoRoute(
                    path: 'import',
                    builder: (_, __) => const SupplierImportScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/supplier/analytics',
                builder: (context, __) => PlaceholderScreen(title: context.l10n.navAnalytics),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/supplier/profile',
                builder: (_, __) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (_, __) => const AccountEditScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),

    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(child: Text('${context.l10n.errorGeneric}\n${state.uri}')),
    ),
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });

  return router;
});
