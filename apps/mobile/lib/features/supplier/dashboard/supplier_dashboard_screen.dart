import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/auth/session_controller.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/formatting.dart';
import '../../../shared/widgets/app_widgets.dart';

final supplierDashboardProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final token = await ref.watch(tokenStoreProvider).accessToken;
  return api.get('/supplier/dashboard', token: token);
});

/// Supplier home (Supplier §3): catalogue stats and recent activity.
class SupplierDashboardScreen extends ConsumerWidget {
  const SupplierDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final languageCode = Localizations.localeOf(context).languageCode;
    final dashboard = ref.watch(supplierDashboardProvider);
    final session = ref.watch(sessionControllerProvider).session;

    return Scaffold(
      appBar: AppBar(title: Text(session?.business?.name ?? l10n.navDashboard)),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(sessionControllerProvider.notifier).refreshSession();
          ref.invalidate(supplierDashboardProvider);
        },
        child: dashboard.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => StateMessage(
            icon: Icons.wifi_off_outlined,
            title: l10n.errorGeneric,
            body: error is ApiException ? error.messageFor(languageCode) : l10n.errorNetwork,
            actionLabel: l10n.retry,
            onAction: () => ref.invalidate(supplierDashboardProvider),
          ),
          data: (data) {
            final kpi = (data['kpi'] as Map<String, dynamic>?) ?? const {};
            final activity = (data['recentActivity'] as List<dynamic>? ?? const [])
                .whereType<Map<String, dynamic>>()
                .toList(growable: false);
            int value(String key) => (kpi[key] as num?)?.toInt() ?? 0;

            return ListView(
              padding: const EdgeInsets.all(AppSpacing.gutter),
              children: [
                Text(l10n.supplierWelcome, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    KpiTile(value: formatCount(value('totalProducts')), label: l10n.productsTotal),
                    const SizedBox(width: AppSpacing.md),
                    KpiTile(value: formatCount(value('activeProducts')), label: l10n.activeListings),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    KpiTile(value: formatCount(value('profileViews')), label: l10n.profileViews),
                    const SizedBox(width: AppSpacing.md),
                    KpiTile(value: formatCount(value('productViews')), label: l10n.productViews),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(l10n.recentActivity, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                if (activity.isEmpty)
                  SectionCard(
                    child: Text(
                      l10n.noActivity,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: context.palette.textSecondary),
                    ),
                  )
                else
                  SectionCard(
                    child: Column(
                      children: [
                        for (final item in activity) ...[
                          _ActivityRow(item: item, languageCode: languageCode),
                          if (item != activity.last)
                            Divider(height: AppSpacing.lg, color: context.palette.border),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.xxl),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.item, required this.languageCode});

  final Map<String, dynamic> item;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final isArabic = languageCode == 'ar';
    final title = (isArabic ? item['titleAr'] : item['titleEn']) as String? ?? '';
    final detail = (isArabic ? item['detailAr'] : item['detailEn']) as String? ?? '';
    final at = DateTime.tryParse(item['at'] as String? ?? '');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.inventory_2_outlined, size: 18, color: context.palette.textSecondary),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.bodyMedium),
              if (detail.isNotEmpty)
                Text(
                  detail,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: context.palette.textSecondary),
                ),
            ],
          ),
        ),
        if (at != null)
          Text(
            DateFormat('d MMM · HH:mm', languageCode).format(at.toLocal()),
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: context.palette.textTertiary),
          ),
      ],
    );
  }
}
