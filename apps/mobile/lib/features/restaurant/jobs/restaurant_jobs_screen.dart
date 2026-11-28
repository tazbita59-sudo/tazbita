import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/formatting.dart';
import '../../../shared/widgets/app_widgets.dart';
import 'restaurant_jobs_repository.dart';

class RestaurantJobsScreen extends ConsumerWidget {
  const RestaurantJobsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final feed = ref.watch(restaurantJobsProvider);
    final filter = ref.watch(jobFilterProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.myJobs)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/restaurant/jobs/new'),
        icon: const Icon(Icons.add),
        label: Text(l10n.postJob),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(restaurantJobsProvider),
        child: feed.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => StateMessage(
            icon: Icons.wifi_off_outlined,
            title: l10n.errorGeneric,
            body: error is ApiException
                ? error.messageFor(Localizations.localeOf(context).languageCode)
                : l10n.errorNetwork,
            actionLabel: l10n.retry,
            onAction: () => ref.invalidate(restaurantJobsProvider),
          ),
          data: (data) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.md, AppSpacing.gutter, 96),
              children: [
                Text(
                  l10n.myJobsBody,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: context.palette.textSecondary),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    KpiTile(value: formatCount(data.counts.published), label: l10n.activeJobs),
                    const SizedBox(width: AppSpacing.md),
                    KpiTile(value: formatCount(data.counts.applicants), label: l10n.totalApplicants),
                    const SizedBox(width: AppSpacing.md),
                    KpiTile(value: formatCount(data.counts.newApplicants), label: l10n.newApplicants),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _filterChip(context, ref, 'ALL', l10n.filterAll, filter),
                      _filterChip(context, ref, 'PUBLISHED', l10n.jobStatusPublished, filter),
                      _filterChip(context, ref, 'DRAFT', l10n.jobStatusDraft, filter),
                      _filterChip(context, ref, 'CLOSED', l10n.jobStatusClosed, filter),
                      _filterChip(context, ref, 'ARCHIVED', l10n.jobStatusArchived, filter),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (data.jobs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxl),
                    child: StateMessage(
                      icon: Icons.work_outline,
                      title: l10n.noJobsYet,
                      body: l10n.noJobsYetBody,
                    ),
                  )
                else
                  for (final job in data.jobs) ...[
                    _JobCard(job: job),
                    const SizedBox(height: AppSpacing.md),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _filterChip(BuildContext context, WidgetRef ref, String value, String label, String active) {
    final selected = active == value;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => ref.read(jobFilterProvider.notifier).state = value,
        backgroundColor: context.palette.surface,
        selectedColor: AppColors.brandPrimary.withAlpha(28),
        side: BorderSide(color: selected ? AppColors.brandPrimary : context.palette.border),
        labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: selected ? context.palette.primaryOnSurface : context.palette.textSecondary,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
      ),
    );
  }
}

class _JobCard extends ConsumerWidget {
  const _JobCard({required this.job});

  final RestaurantJob job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final status = _statusStyle(context, job.status);

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(job.title, style: Theme.of(context).textTheme.titleLarge),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
                decoration: BoxDecoration(
                  color: status.color.withAlpha(24),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  status.label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: status.color),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              _meta(context, Icons.people_outline, '${formatCount(job.applicantsCount)} ${l10n.applicantsCount}'),
              if (job.newApplicantsCount > 0)
                _meta(context, Icons.fiber_new_outlined, '${formatCount(job.newApplicantsCount)} ${l10n.newApplicants}'),
              _meta(context, Icons.work_outline, _workTypeLabel(context, job.workType)),
              if (job.publishedAt != null)
                _meta(context, Icons.event_outlined, _date(job.publishedAt!)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            _salaryLabel(context, job),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: context.palette.textSecondary),
          ),
          if (job.isLocked) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Icon(Icons.lock_outline, size: 16, color: context.palette.textTertiary),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    l10n.jobLockedTitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.palette.textTertiary),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.push('/restaurant/jobs/${job.id}/applicants'),
                  icon: const Icon(Icons.person_search_outlined, size: 18),
                  label: Text(l10n.viewApplicants),
                ),
              ),
              if (job.canPublish || job.canClose || job.canArchive)
                PopupMenuButton<String>(
                  onSelected: (value) => _runAction(context, ref, value),
                  itemBuilder: (context) => [
                    if (job.canPublish)
                      PopupMenuItem(value: 'publish', child: Text(l10n.publishNow)),
                    PopupMenuItem(value: 'duplicate', child: Text(l10n.duplicateJob)),
                    if (job.canClose)
                      PopupMenuItem(value: 'close', child: Text(l10n.closeJob)),
                    if (job.canArchive)
                      PopupMenuItem(value: 'archive', child: Text(l10n.archiveJob)),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _runAction(BuildContext context, WidgetRef ref, String action) async {
    final l10n = context.l10n;
    final repo = ref.read(restaurantJobsRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    try {
      switch (action) {
        case 'publish':
          await repo.publish(job.id);
        case 'close':
          await repo.close(job.id);
        case 'archive':
          await repo.archive(job.id);
        case 'duplicate':
          await repo.duplicate(job.id);
      }
      ref.invalidate(restaurantJobsProvider);
      final message = switch (action) {
        'publish' => l10n.jobPublishedMsg,
        'close' => l10n.jobClosedMsg,
        'archive' => l10n.jobArchivedMsg,
        _ => l10n.jobDuplicatedMsg,
      };
      messenger.showSnackBar(SnackBar(content: Text(message)));
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.messageFor(languageCode))));
    }
  }

  Widget _meta(BuildContext context, IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: context.palette.textTertiary),
        const SizedBox(width: AppSpacing.xs),
        Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.palette.textSecondary)),
      ],
    );
  }

  String _date(DateTime value) => '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  String _workTypeLabel(BuildContext context, String value) => switch (value) {
        'PART_TIME' => context.l10n.partTime,
        'SHIFT_BASED' => context.l10n.shiftWork,
        _ => context.l10n.fullTime,
      };

  String _salaryLabel(BuildContext context, RestaurantJob job) {
    final l10n = context.l10n;
    if (job.salaryType == 'NEGOTIABLE') return l10n.salaryNegotiable;
    if (job.salaryType == 'BASED_ON_EXPERIENCE') return l10n.salaryExperience;
    final min = job.salaryMinMinor;
    final max = job.salaryMaxMinor;
    if (min == null) return l10n.salaryNegotiable;
    if (max == null || max == min) return formatMoney(min);
    return '${formatMoney(min)} – ${formatMoney(max)}';
  }

  ({String label, Color color}) _statusStyle(BuildContext context, String status) {
    final l10n = context.l10n;
    return switch (status) {
      'PUBLISHED' => (label: l10n.jobStatusPublished, color: AppColors.success),
      'CLOSED' => (label: l10n.jobStatusClosed, color: context.palette.textSecondary),
      'ARCHIVED' => (label: l10n.jobStatusArchived, color: context.palette.textTertiary),
      'EXPIRED' => (label: l10n.jobStatusExpired, color: AppColors.warning),
      _ => (label: l10n.jobStatusDraft, color: context.palette.textSecondary),
    };
  }
}
