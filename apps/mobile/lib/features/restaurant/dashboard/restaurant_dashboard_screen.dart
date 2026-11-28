import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/auth/session_controller.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/formatting.dart';
import '../../../shared/widgets/app_widgets.dart';

final restaurantDashboardProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final token = await ref.watch(tokenStoreProvider).accessToken;
  return api.get('/restaurant/dashboard', token: token);
});

/// Restaurant home (spec §2): real KPIs from the backend, quick actions and the
/// latest activity — no placeholder numbers anywhere on this screen.
class RestaurantDashboardScreen extends ConsumerWidget {
  const RestaurantDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final languageCode = Localizations.localeOf(context).languageCode;
    final dashboard = ref.watch(restaurantDashboardProvider);
    final session = ref.watch(sessionControllerProvider).session;

    return Scaffold(
      appBar: AppBar(title: Text(session?.business?.name ?? l10n.navDashboard)),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(sessionControllerProvider.notifier).refreshSession();
          ref.invalidate(restaurantDashboardProvider);
        },
        child: dashboard.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => StateMessage(
            icon: Icons.wifi_off_outlined,
            title: l10n.errorGeneric,
            body: error is ApiException ? error.messageFor(languageCode) : l10n.errorNetwork,
            actionLabel: l10n.retry,
            onAction: () => ref.invalidate(restaurantDashboardProvider),
          ),
          data: (data) {
            final kpi = (data['kpi'] as Map<String, dynamic>?) ?? const {};
            final subscription = session?.subscription;
            final activity = (data['recentActivity'] as List<dynamic>? ?? const [])
                .whereType<Map<String, dynamic>>()
                .toList(growable: false);
            int value(String key) => (kpi[key] as num?)?.toInt() ?? 0;

            return ListView(
              padding: const EdgeInsets.all(AppSpacing.gutter),
              children: [
                Text(
                  l10n.dashboardWelcome,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  session?.business?.name ?? '',
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: context.palette.textSecondary),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    KpiTile(value: formatCount(value('activeJobs')), label: l10n.activeJobs),
                    const SizedBox(width: AppSpacing.md),
                    KpiTile(value: formatCount(value('totalApplicants')), label: l10n.totalApplicants),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    KpiTile(value: formatCount(value('newApplicants')), label: l10n.newApplicantsKpi),
                    const SizedBox(width: AppSpacing.md),
                    KpiTile(value: formatCount(value('underReview')), label: l10n.pendingReviewKpi),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.subscriptionStatus,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: context.palette.textSecondary),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              subscription?.planName ?? '—',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                          Text(
                            '${l10n.daysRemaining}: ${subscription?.daysRemaining ?? 0}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ),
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
    final isApplication = item['type'] == 'APPLICATION';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          isApplication ? Icons.person_add_alt : Icons.work_outline,
          size: 18,
          color: context.palette.textSecondary,
        ),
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
