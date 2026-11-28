import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/session_controller.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/formatting.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../jobs/jobs_repository.dart';

class FreelancerHomeScreen extends ConsumerWidget {
  const FreelancerHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final session = ref.watch(sessionControllerProvider).session;
    const query = (categoryId: '', query: '');
    final feed = ref.watch(jobsFeedProvider(query));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.appName)),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(jobsFeedProvider(query)),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          children: [
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    session?.user.fullName ?? '',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${l10n.freelancer} · ${session?.user.phoneMasked ?? ''}',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: context.palette.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    onPressed: () => context.go('/freelancer/jobs'),
                    child: Text(l10n.navJobs),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(l10n.navJobs, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            ...feed.when(
              loading: () => [const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))],
              error: (_, __) => [
                StateMessage(
                  icon: Icons.wifi_off_outlined,
                  title: l10n.errorGeneric,
                  body: l10n.errorNetwork,
                  actionLabel: l10n.retry,
                  onAction: () => ref.invalidate(jobsFeedProvider(query)),
                ),
              ],
              data: (feed) => feed.jobs.isEmpty
                  ? [
                      StateMessage(
                        icon: Icons.work_off_outlined,
                        title: l10n.noJobs,
                        body: l10n.noJobsBody,
                      ),
                    ]
                  : [
                      for (final job in feed.jobs.take(3))
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: SectionCard(
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(job.title, style: Theme.of(context).textTheme.titleLarge),
                                      Text(
                                        job.businessName,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(color: context.palette.textSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  formatMoney(job.salaryMinMinor),
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(color: context.palette.primaryOnSurface),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
            ),
          ],
        ),
      ),
    );
  }
}
