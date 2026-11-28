import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/analytics/analytics_controller.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/formatting.dart';
import '../../../shared/widgets/app_widgets.dart';
import 'jobs_repository.dart';

/// Category filter state lives here so switching tabs keeps the last choice.
final selectedCategoryProvider = StateProvider.autoDispose<String>((ref) => '');

class JobsScreen extends ConsumerStatefulWidget {
  const JobsScreen({super.key});

  @override
  ConsumerState<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends ConsumerState<JobsScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final categoryId = ref.watch(selectedCategoryProvider);
    final query = (categoryId: categoryId, query: _search.text.trim());
    final feed = ref.watch(jobsFeedProvider(query));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navJobs)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) {
                // The typed text itself is never sent: it can hold a name or a
                // phone number.
                ref.read(analyticsProvider.notifier).capture(
                  JourneyEvent.searchPerformed,
                  {
                    'category_id': categoryId,
                    'has_query': _search.text.trim().isNotEmpty,
                  },
                );
                setState(() {});
              },
              decoration: InputDecoration(
                hintText: l10n.searchJobsHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _search.clear();
                          setState(() {});
                        },
                      ),
              ),
            ),
          ),
          SizedBox(
            height: 56,
            child: feed.maybeWhen(
              data: (data) => ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
                children: [
                  _CategoryChip(
                    label: l10n.allCategories,
                    selected: categoryId.isEmpty,
                    onTap: () => ref.read(selectedCategoryProvider.notifier).state = '',
                  ),
                  for (final category in data.categories)
                    _CategoryChip(
                      label: category.label(isArabic),
                      selected: categoryId == category.id,
                      onTap: () => ref.read(selectedCategoryProvider.notifier).state = category.id,
                    ),
                ],
              ),
              orElse: () => const SizedBox.shrink(),
            ),
          ),
          Expanded(
            child: feed.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => StateMessage(
                icon: Icons.wifi_off_outlined,
                title: l10n.errorGeneric,
                body: error is ApiException
                    ? error.messageFor(Localizations.localeOf(context).languageCode)
                    : l10n.errorNetwork,
                actionLabel: l10n.retry,
                onAction: () => ref.invalidate(jobsFeedProvider(query)),
              ),
              data: (data) {
                final jobs = data.jobs;
                if (jobs.isEmpty) {
                  return StateMessage(
                    icon: Icons.work_off_outlined,
                    title: categoryId.isEmpty ? l10n.noJobs : l10n.noSearchResults,
                    body: categoryId.isEmpty ? l10n.noJobsBody : l10n.noSearchResultsBody,
                    actionLabel: l10n.retry,
                    onAction: () => ref.invalidate(jobsFeedProvider(query)),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(jobsFeedProvider(query)),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    itemCount: jobs.length,
                    separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
                    itemBuilder: (context, index) {
                      final job = jobs[index];
                      return InkWell(
                        borderRadius: BorderRadius.circular(AppRadii.card),
                        onTap: () => context.go('/freelancer/jobs/${job.id}'),
                        child: _JobCard(job: job),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
      child: ChoiceChip(label: Text(label), selected: selected, onSelected: (_) => onTap()),
    );
  }
}

class _JobCard extends StatelessWidget {
  const _JobCard({required this.job});

  final JobSummary job;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final salaryLabel = job.salaryNegotiable
        ? l10n.jobSalary
        : '${formatMoney(job.salaryMinMinor)} – ${formatMoney(job.salaryMaxMinor)}';

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(job.title, style: textTheme.titleLarge)),
              if (job.hasApplied)
                const Icon(Icons.check_circle, size: 18, color: AppColors.success),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Flexible(
                child: Text(
                  job.businessName,
                  style: textTheme.bodyMedium?.copyWith(color: context.palette.textSecondary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (job.businessVerified) ...const [
                SizedBox(width: AppSpacing.xs),
                Icon(Icons.verified, size: 16, color: AppColors.success),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              if (job.categoryLabel.isNotEmpty) _Chip(icon: Icons.category_outlined, label: job.categoryLabel),
              if (job.cityLabel.isNotEmpty) _Chip(icon: Icons.place_outlined, label: job.cityLabel),
              _Chip(icon: Icons.payments_outlined, label: salaryLabel),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: context.palette.surfaceSunken,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: context.palette.textSecondary),
          const SizedBox(width: AppSpacing.xs),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
