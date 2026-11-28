import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/network/api_client.dart';
import '../../../core/platform/document_opener.dart' as document_opener;
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../freelancer/applications/application_status.dart';
import 'applicant_avatar.dart';
import 'applicants_repository.dart';

class ApplicantDetailScreen extends ConsumerWidget {
  const ApplicantDetailScreen({super.key, required this.applicationId});

  final String applicationId;

  /// The CV is private, so the API hands back a signed link that the device
  /// browser renders (view) or saves (download).
  Future<void> _openLink(BuildContext context, String? url) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    if (url == null || url.isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.cvOpenFailed)));
      return;
    }
    final opened = await document_opener.openDocumentUrl(absoluteApiUrl(url));
    if (!opened) messenger.showSnackBar(SnackBar(content: Text(l10n.cvOpenFailed)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final detail = ref.watch(applicantDetailProvider(applicationId));

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.applicant),
        leading: BackButton(onPressed: () => context.go('/restaurant/applicants')),
      ),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => StateMessage(
          icon: Icons.wifi_off_outlined,
          title: l10n.errorGeneric,
          body: error is ApiException
              ? error.messageFor(Localizations.localeOf(context).languageCode)
              : l10n.errorNetwork,
          actionLabel: l10n.retry,
          onAction: () => ref.invalidate(applicantDetailProvider(applicationId)),
        ),
        data: (data) => ListView(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          children: [
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ApplicantAvatar(
                        applicationId: data.id,
                        initial: data.fullName,
                        radius: 24,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(data.fullName, style: theme.textTheme.titleLarge),
                            if (data.headline.isNotEmpty)
                              Text(
                                data.headline,
                                style: theme.textTheme.bodySmall?.copyWith(color: context.palette.textSecondary),
                              ),
                          ],
                        ),
                      ),
                      ApplicationStatusChip(status: data.status),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _Line(icon: Icons.work_outline, value: data.jobTitle),
                  _Line(icon: Icons.call_outlined, value: data.phone),
                  if (data.email != null && data.email!.isNotEmpty)
                    _Line(icon: Icons.mail_outline, value: data.email!),
                  _Line(
                    icon: Icons.timeline,
                    value: '${l10n.experienceLabel}: ${data.experienceYears} ${l10n.yearsUnit}',
                  ),
                  _Line(
                    icon: Icons.event_outlined,
                    value: '${l10n.appliedAt}: ${data.createdAt.toLocal().toString().split(' ').first}',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // ── CV ────────────────────────────────────────────────────────
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.candidateCv, style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.sm),
                  if (data.cvPath == null)
                    Text(
                      l10n.cvMissing,
                      style: theme.textTheme.bodyMedium?.copyWith(color: context.palette.textSecondary),
                    )
                  else
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _openLink(context, data.cvViewUrl),
                          icon: const Icon(Icons.open_in_new, size: 18),
                          label: Text(l10n.openCv),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () => _openLink(context, data.cvDownloadUrl),
                          icon: const Icon(Icons.download_outlined, size: 18),
                          label: Text(l10n.downloadCv),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            if (data.bio.isNotEmpty) ...[
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.aboutYou, style: theme.textTheme.titleLarge),
                    const SizedBox(height: AppSpacing.sm),
                    Text(data.bio, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],

            if (data.skills.isNotEmpty) ...[
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.skills, style: theme.textTheme.titleLarge),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final skill in data.skills)
                          Chip(
                            label: Text(skill),
                            backgroundColor: context.palette.surfaceSunken,
                            side: BorderSide(color: context.palette.border),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],

            if (data.coverNote.isNotEmpty)
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.coverNote, style: theme.textTheme.titleLarge),
                    const SizedBox(height: AppSpacing.sm),
                    Text(data.coverNote, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        children: [
          Icon(icon, size: 16, color: context.palette.textSecondary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(value, style: Theme.of(context).textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
