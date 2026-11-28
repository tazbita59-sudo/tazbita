import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/generated/app_localizations.dart';
import '../auth/models.dart';
import '../l10n/l10n.dart';

/// Bottom navigation is derived from the account type returned by the server
/// (docs/05 §3). No role sees another role's destinations.
class RoleShellScaffold extends StatelessWidget {
  const RoleShellScaffold({
    super.key,
    required this.navigationShell,
    required this.accountType,
  });

  final StatefulNavigationShell navigationShell;
  final AccountType accountType;

  @override
  Widget build(BuildContext context) {
    final items = _itemsFor(accountType, context.l10n);

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        destinations: [
          for (final item in items)
            NavigationDestination(
              icon: Icon(item.icon),
              selectedIcon: Icon(item.selectedIcon),
              label: item.label,
            ),
        ],
      ),
    );
  }

  List<_NavItem> _itemsFor(AccountType type, AppLocalizations l10n) => switch (type) {
        AccountType.freelancer => [
            _NavItem(Icons.home_outlined, Icons.home, l10n.navHome),
            _NavItem(Icons.work_outline, Icons.work, l10n.navJobs),
            _NavItem(Icons.assignment_outlined, Icons.assignment, l10n.navApplications),
            _NavItem(Icons.bookmark_outline, Icons.bookmark, l10n.navSaved),
            _NavItem(Icons.person_outline, Icons.person, l10n.navProfile),
          ],
        AccountType.restaurant => [
            _NavItem(Icons.dashboard_outlined, Icons.dashboard, l10n.navDashboard),
            _NavItem(Icons.work_outline, Icons.work, l10n.navJobs),
            _NavItem(Icons.people_outline, Icons.people, l10n.navApplicants),
            _NavItem(Icons.storefront_outlined, Icons.storefront, l10n.navSuppliers),
            _NavItem(Icons.person_outline, Icons.person, l10n.navProfile),
          ],
        AccountType.supplier => [
            _NavItem(Icons.dashboard_outlined, Icons.dashboard, l10n.navDashboard),
            _NavItem(Icons.inventory_2_outlined, Icons.inventory_2, l10n.navProducts),
            _NavItem(Icons.insights_outlined, Icons.insights, l10n.navAnalytics),
            _NavItem(Icons.person_outline, Icons.person, l10n.navProfile),
          ],
        AccountType.admin => [
            _NavItem(Icons.insights_outlined, Icons.insights, l10n.adminOverview),
            _NavItem(Icons.people_outline, Icons.people, l10n.adminAccountsTab),
            _NavItem(Icons.storefront_outlined, Icons.storefront, l10n.adminBusinessesTab),
            _NavItem(Icons.history_outlined, Icons.history, l10n.adminLogsTab),
          ],
      };
}

class _NavItem {
  const _NavItem(this.icon, this.selectedIcon, this.label);

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}
