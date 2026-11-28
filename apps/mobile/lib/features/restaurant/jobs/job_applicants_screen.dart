import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/formatting.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../freelancer/applications/application_status.dart';
import 'restaurant_jobs_repository.dart';

/// Applicants of one job, with the five decision states from the spec.
class JobApplicantsScreen extends ConsumerStatefulWidget {
  const JobApplicantsScreen({super.key, required this.jobId, this.jobTitle});

  final String jobId;
  final String? jobTitle;

  @override
  ConsumerState<JobApplicantsScreen> createState() => _JobApplicantsScreenState();
}

class _JobApplicantsScreenState extends ConsumerState<JobApplicantsScreen> {
  String _filter = 'ALL';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final applicants = ref.watch(jobApplicantsProvider(widget.jobId));

    return Scaffold(
      appBar: AppBar(title: Text(widget.jobTitle ?? l10n.viewApplicants)),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(jobApplicantsProvider(widget.jobId)),
        child: applicants.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => StateMessage(
            icon: Icons.wifi_off_outlined,
            title: l10n.errorGeneric,
            body: error is ApiException
                ? error.messageFor(Localizations.localeOf(context).languageCode)
                : l10n.errorNetwork,
            actionLabel: l10n.retry,
            onAction: () => ref.invalidate(jobApplicantsProvider(widget.jobId)),
          ),
          data: (all) {
            final visible = _filter == 'ALL' ? all : all.where((a) => a.status == _filter).toList(growable: false);
            return ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, 32),
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (value, label) in [
                        ('ALL', l10n.filterAll),
                        ('NEW', l10n.statusNew),
                        ('UNDER_REVIEW', l10n.statusUnderReview),
                        ('CONTACTED', l10n.statusContacted),
                        ('ACCEPTED', l10n.statusAccepted),
                        ('REJECTED', l10n.statusRejected),
                      ])
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
                          child: ChoiceChip(
                            label: Text(label),
                            selected: _filter == value,
                            onSelected: (_) => setState(() => _filter = value),
                            backgroundColor: context.palette.surface,
                            selectedColor: AppColors.brandPrimary.withAlpha(28),
                            side: BorderSide(color: _filter == value ? AppColors.brandPrimary : context.palette.border),
                            labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: _filter == value
                                      ? context.palette.primaryOnSurface
                                      : context.palette.textSecondary,
                                ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (visible.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxl),
                    child: StateMessage(
                      icon: Icons.person_search_outlined,
                      title: l10n.applicantsEmpty,
                      body: l10n.applicantsEmptyBody,
                    ),
                  )
                else
                  for (final applicant in visible) ...[
                    _ApplicantCard(applicant: applicant, jobId: widget.jobId),
                    const SizedBox(height: AppSpacing.md),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ApplicantCard extends ConsumerWidget {
  const _ApplicantCard({required this.applicant, required this.jobId});

  final JobApplicant applicant;
  final String jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final details = [
      if (applicant.age != null) '${l10n.applicantAge}: ${formatCount(applicant.age!)}',
      '${l10n.experienceLabel}: ${formatCount(applicant.experienceYears)} ${l10n.yearsUnit}',
      if (applicant.educationLevel != null && applicant.educationLevel!.isNotEmpty)
        '${l10n.applicantEducation}: ${applicant.educationLevel}',
    ];

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(applicant.fullName, style: Theme.of(context).textTheme.titleMedium)),
              ApplicationStatusChip(status: applicant.status),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            applicant.phone,
            textDirection: TextDirection.ltr,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.palette.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            details.join(' · '),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.palette.textSecondary),
          ),
          if (applicant.skills.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              applicant.skills.take(4).join(' · '),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => context.push('/restaurant/applicants/${applicant.id}'),
                  child: Text(l10n.viewApplicant),
                ),
              ),
              if (applicant.allowedTransitions.isNotEmpty) ...[
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: FilledButton(
                    onPressed: () => _pickStatus(context, ref),
                    child: Text(l10n.changeStatus),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickStatus(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final status in applicant.allowedTransitions)
              ListTile(
                leading: Icon(_statusIcon(status)),
                title: Text(_statusLabel(context, status)),
                onTap: () => Navigator.of(context).pop(status),
              ),
          ],
        ),
      ),
    );
    if (chosen == null || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    try {
      await ref.read(restaurantJobsRepositoryProvider).setApplicantStatus(applicant.id, chosen);
      ref.invalidate(jobApplicantsProvider(jobId));
      ref.invalidate(restaurantJobsProvider);
      messenger.showSnackBar(SnackBar(content: Text(l10n.statusUpdated)));
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.messageFor(languageCode))));
    }
  }

  String _statusLabel(BuildContext context, String status) {
    final l10n = context.l10n;
    return switch (status) {
      'CONTACTED' => l10n.markContacted,
      'ACCEPTED' => l10n.markAccepted,
      'REJECTED' => l10n.markRejected,
      _ => l10n.markUnderReview,
    };
  }

  IconData _statusIcon(String status) => switch (status) {
        'CONTACTED' => Icons.call_outlined,
        'ACCEPTED' => Icons.check_circle_outline,
        'REJECTED' => Icons.cancel_outlined,
        _ => Icons.hourglass_empty,
      };
}
