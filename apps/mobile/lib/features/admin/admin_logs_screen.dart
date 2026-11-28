import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/l10n.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import 'admin_repository.dart';
import 'admin_widgets.dart';

class AdminLogsScreen extends ConsumerWidget {
  const AdminLogsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final logs = ref.watch(adminAuditLogProvider(120));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.adminLogsTab)),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(adminAuditLogProvider);
          await ref.read(adminAuditLogProvider(120).future);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            logs.when(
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
                onAction: () => ref.invalidate(adminAuditLogProvider),
              ),
              data: (entries) => entries.isEmpty
                  ? StateMessage(icon: Icons.history, title: l10n.adminLogsEmpty)
                  : Column(
                      children: [
                        for (final entry in entries)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: SectionCard(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AdminPill(
                                    label: entry.actorType,
                                    color: AppColors.brandPrimary,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          adminActionLabel(l10n, entry.action),
                                          style: Theme.of(context).textTheme.bodyMedium,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${entry.subjectType} · ${entry.subjectId}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(color: context.palette.textTertiary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  Text(
                                    adminTimestamp(entry.occurredAt),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(color: context.palette.textSecondary),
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
