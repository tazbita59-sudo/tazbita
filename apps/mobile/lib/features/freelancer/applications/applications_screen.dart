import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../jobs/jobs_repository.dart';
import 'application_status.dart';

class ApplicationsScreen extends ConsumerWidget {
  const ApplicationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final applications = ref.watch(myApplicationsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navApplications)),
      body: applications.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => StateMessage(
          icon: Icons.wifi_off_outlined,
          title: l10n.errorGeneric,
          body: error is ApiException
              ? error.messageFor(Localizations.localeOf(context).languageCode)
              : l10n.errorNetwork,
          actionLabel: l10n.retry,
          onAction: () => ref.invalidate(myApplicationsProvider),
        ),
        data: (data) {
          if (data.isEmpty) {
            return StateMessage(
              icon: Icons.inbox_outlined,
              title: l10n.noApplications,
              body: l10n.noApplicationsBody,
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(myApplicationsProvider),
            child: ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.gutter),
              itemCount: data.length,
              separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, index) {
                final application = data[index];
                return SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              application.jobTitle,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                          ApplicationStatusChip(status: application.status),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        application.businessName,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: context.palette.textSecondary),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '${l10n.appliedAt}: ${application.createdAt.toLocal().toString().split(' ').first}',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: context.palette.textSecondary),
                      ),
                    ],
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
