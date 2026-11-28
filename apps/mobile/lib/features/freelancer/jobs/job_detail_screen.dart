import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/formatting.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'jobs_repository.dart';

class JobDetailScreen extends ConsumerStatefulWidget {
  const JobDetailScreen({super.key, required this.jobId});

  final String jobId;

  @override
  ConsumerState<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends ConsumerState<JobDetailScreen> {
  final _coverNote = TextEditingController();
  bool _submitting = false;
  bool _appliedLocally = false;
  String? _error;

  @override
  void dispose() {
    _coverNote.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.applyConfirmTitle),
        content: Text(l10n.applyConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(jobsRepositoryProvider).apply(
            widget.jobId,
            coverNote: _coverNote.text,
          );
      ref.invalidate(jobDetailProvider(widget.jobId));
      ref.invalidate(myApplicationsProvider);
      if (!mounted) return;
      setState(() => _appliedLocally = true);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.applied)));
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.messageFor(Localizations.localeOf(context).languageCode));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final detail = ref.watch(jobDetailProvider(widget.jobId));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navJobs)),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => StateMessage(
          icon: Icons.wifi_off_outlined,
          title: l10n.errorGeneric,
          body: error is ApiException
              ? error.messageFor(Localizations.localeOf(context).languageCode)
              : l10n.errorNetwork,
          actionLabel: l10n.retry,
          onAction: () => ref.invalidate(jobDetailProvider(widget.jobId)),
        ),
        data: (data) => _buildBody(context, l10n, data),
      ),
    );
  }

  Widget _buildBody(BuildContext context, AppLocalizations l10n, JobDetail data) {
    final theme = Theme.of(context);
    final job = data.job;
    final applied = _appliedLocally || data.applicationStatus != null;
    final avatarMissing = !data.eligibility.hasAvatar;
    final salaryLabel = job.salaryNegotiable
        ? l10n.jobSalary
        : '${formatMoney(job.salaryMinMinor)} – ${formatMoney(job.salaryMaxMinor)}';
    final deadline = data.deadline.toLocal().toString().split(' ').first;

    final pending = <Widget>[
      SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(job.title, style: theme.textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Flexible(
                  child: Text(
                    job.businessName,
                    style: theme.textTheme.bodyMedium?.copyWith(color: context.palette.textSecondary),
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
                if (job.categoryLabel.isNotEmpty)
                  _Meta(icon: Icons.category_outlined, label: job.categoryLabel),
                if (job.cityLabel.isNotEmpty)
                  _Meta(icon: Icons.place_outlined, label: job.cityLabel),
                _Meta(icon: Icons.payments_outlined, label: salaryLabel),
                _Meta(icon: Icons.groups_outlined, label: '${l10n.jobVacancies}: ${data.vacancies}'),
                _Meta(icon: Icons.event_outlined, label: '${l10n.jobDeadline}: $deadline'),
              ],
            ),
          ],
        ),
      ),
    ];

    if (data.description.trim().isNotEmpty) {
      pending.add(const SizedBox(height: AppSpacing.md));
      pending.add(
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.jobAbout, style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              Text(data.description, style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
      );
    }

    if (!applied) {
      pending.add(const SizedBox(height: AppSpacing.md));
      pending.add(SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.coverNote, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _coverNote,
              maxLines: 3,
              maxLength: 1000,
              decoration: InputDecoration(hintText: l10n.coverNoteHint, counterText: ''),
            ),
          ],
        ),
      ));
      if (avatarMissing) {
        pending.add(const SizedBox(height: AppSpacing.md));
        pending.add(SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.person_add_alt_outlined, size: 16, color: AppColors.danger),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      l10n.applyNeedsAvatar,
                      style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.danger),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                onPressed: () => context.go('/freelancer/profile'),
                child: Text(l10n.goToProfile),
              ),
            ],
          ),
        ));
      }
      if (!data.eligibility.canApply) {
        pending.add(const SizedBox(height: AppSpacing.md));
        pending.add(SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data.eligibility.hasCv ? l10n.applyNeedsProfile : l10n.applyNeedsCv,
                style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.danger),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                onPressed: () => context.go('/freelancer/profile'),
                child: Text(l10n.goToProfile),
              ),
            ],
          ),
        ));
      }
    }
    if (_error != null) {
      pending.add(const SizedBox(height: AppSpacing.md));
      pending.add(Text(_error!, style: const TextStyle(color: AppColors.danger)));
    }
    pending.add(const SizedBox(height: AppSpacing.xl));
    if (applied) {
      pending.add(Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.success.withAlpha(20),
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle, color: AppColors.success, size: 20),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(l10n.applied, style: theme.textTheme.bodyMedium)),
          ],
        ),
      ));
    } else {
      pending.add(PrimaryButton(
        label: l10n.apply,
        loading: _submitting,
        onPressed: data.eligibility.canApply ? _apply : null,
      ));
    }
    pending.add(const SizedBox(height: AppSpacing.xl));
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.gutter),
      children: pending,
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.label});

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
