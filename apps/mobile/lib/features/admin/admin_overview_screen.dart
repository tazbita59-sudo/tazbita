import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/l10n.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import 'admin_repository.dart';
import 'admin_widgets.dart';

class AdminOverviewScreen extends ConsumerWidget {
  const AdminOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final stats = ref.watch(adminStatsProvider);
    final activity = ref.watch(adminRecentAuditsProvider);

    Future<void> refresh() async {
      ref.invalidate(adminStatsProvider);
      ref.invalidate(adminRecentAuditsProvider);
      await ref.read(adminStatsProvider.future);
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.adminPanel)),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            stats.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(AppSpacing.xxl),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, __) => StateMessage(
                title: l10n.errorGeneric,
                body: error is ApiException
                    ? error.messageFor(Localizations.localeOf(context).languageCode)
                    : null,
                actionLabel: l10n.retry,
                onAction: refresh,
              ),
              data: (data) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AdminSectionHeading(title: l10n.adminAccountsTab),
                  AdminKpiPair(
                    first: KpiTile(value: '${data.accountsTotal}', label: l10n.adminKpiAccounts),
                    second: KpiTile(value: '${data.suspended}', label: l10n.adminKpiSuspended),
                  ),
                  AdminKpiPair(
                    first: KpiTile(value: '${data.restaurants}', label: l10n.adminKpiRestaurants),
                    second: KpiTile(value: '${data.suppliers}', label: l10n.adminKpiSuppliers),
                  ),
                  AdminKpiPair(
                    first: KpiTile(value: '${data.freelancers}', label: l10n.adminKpiFreelancers),
                    second: KpiTile(value: '${data.invited}', label: l10n.adminInvited),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AdminSectionHeading(title: l10n.adminBusinessesTab),
                  AdminKpiPair(
                    first: KpiTile(value: '${data.verifiedBusinesses}', label: l10n.adminKpiVerified),
                    second: KpiTile(
                      value: '${data.pendingVerification}',
                      label: l10n.adminKpiPendingVerification,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AdminSectionHeading(title: l10n.adminKpiJobs),
                  AdminKpiPair(
                    first: KpiTile(value: '${data.jobsPublished}', label: l10n.adminKpiJobs),
                    second: KpiTile(value: '${data.applications}', label: l10n.adminKpiApplications),
                  ),
                  AdminKpiPair(
                    first: KpiTile(value: '${data.productsPublished}', label: l10n.adminKpiProducts),
                    second: KpiTile(
                      value: '${data.activeSubscriptions}',
                      label: l10n.adminKpiSubscriptions,
                    ),
                  ),
                  if (data.expiringSoon > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Row(
                        children: [
                          const Icon(Icons.schedule, size: 16, color: AppColors.warning),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            '${l10n.adminKpiExpiring}: ${data.expiringSoon}',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppColors.warning),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AdminSectionHeading(title: l10n.adminRecentActivity),
            activity.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, __) => SectionCard(
                child: Text(
                  error is ApiException
                      ? error.messageFor(Localizations.localeOf(context).languageCode)
                      : l10n.errorGeneric,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: context.palette.textSecondary),
                ),
              ),
              data: (entries) => entries.isEmpty
                  ? SectionCard(
                      child: Text(
                        l10n.adminLogsEmpty,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: context.palette.textSecondary),
                      ),
                    )
                  : Column(
                      children: [
                        for (final entry in entries)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: SectionCard(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Row(
                                children: [
                                  const Icon(Icons.history, size: 18),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          adminActionLabel(l10n, entry.action),
                                          style: Theme.of(context).textTheme.bodyMedium,
                                        ),
                                        Text(
                                          '${entry.subjectType} · ${adminTimestamp(entry.occurredAt)}',
                                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                                color: context.palette.textTertiary,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
