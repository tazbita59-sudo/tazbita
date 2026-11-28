import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../freelancer/applications/application_status.dart';
import 'applicant_avatar.dart';
import 'applicants_repository.dart';

class ApplicantsScreen extends ConsumerWidget {
  const ApplicantsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final applicants = ref.watch(applicantsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navApplicants)),
      body: applicants.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => StateMessage(
          icon: Icons.wifi_off_outlined,
          title: l10n.errorGeneric,
          body: error is ApiException
              ? error.messageFor(Localizations.localeOf(context).languageCode)
              : l10n.errorNetwork,
          actionLabel: l10n.retry,
          onAction: () => ref.invalidate(applicantsProvider),
        ),
        data: (data) {
          if (data.isEmpty) {
            return StateMessage(
              icon: Icons.person_search_outlined,
              title: l10n.applicantsEmpty,
              body: l10n.applicantsEmptyBody,
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(applicantsProvider),
            child: ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.gutter),
              itemCount: data.length,
              separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, index) {
                final applicant = data[index];
                return InkWell(
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  onTap: () => context.go('/restaurant/applicants/${applicant.id}'),
                  child: SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ApplicantAvatar(
                              applicationId: applicant.id,
                              initial: applicant.fullName,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    applicant.fullName,
                                    style: Theme.of(context).textTheme.titleLarge,
                                  ),
                                  if (applicant.headline.isNotEmpty)
                                    Text(
                                      applicant.headline,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: context.palette.textSecondary),
                                    ),
                                ],
                              ),
                            ),
                            ApplicationStatusChip(status: applicant.status),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            Icon(Icons.work_outline, size: 14, color: context.palette.textSecondary),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Text(
                                applicant.jobTitle,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            Text(
                              '${l10n.experienceLabel}: ${applicant.experienceYears} ${l10n.yearsUnit}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: context.palette.textSecondary),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
