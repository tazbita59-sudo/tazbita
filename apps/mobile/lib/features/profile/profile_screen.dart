import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics_controller.dart';
import '../../core/auth/models.dart';
import '../../core/auth/session_controller.dart';
import '../account/account_header.dart';
import '../../core/l10n/l10n.dart';
import '../../core/settings/locale_controller.dart';
import '../../core/settings/theme_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final session = ref.watch(sessionControllerProvider).session;
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final recording = ref.watch(analyticsProvider);

    final roleLabel = switch (session?.user.accountType) {
      AccountType.freelancer => l10n.freelancer,
      AccountType.restaurant => l10n.restaurant,
      AccountType.supplier => l10n.supplier,
      _ => l10n.admin,
    };

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navProfile)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        children: [
          if (session?.business != null) ...[
            AccountHeader(
              editRoute: session!.user.accountType == AccountType.supplier
                  ? '/supplier/profile/edit'
                  : '/restaurant/profile/edit',
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          SectionCard(
            child: Row(
              children: [
                if (session?.business == null)
                  CircleAvatar(
                    radius: 26,
                    backgroundColor:
                        AppTheme.roleAccent(session?.user.accountType.name.toUpperCase() ?? '')
                            .withAlpha(38),
                    child: Text(
                      (session == null || session.user.fullName.isEmpty)
                          ? ' '
                          : session.user.fullName.substring(0, 1),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                if (session?.business == null) const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(session?.user.fullName ?? '', style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '$roleLabel · ${session?.user.phoneMasked ?? ''}',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: context.palette.textSecondary),
                      ),
                      if (session?.business != null) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          '${session!.business!.name} · ${session.business!.memberRole}',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: context.palette.textSecondary),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.language, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    ChoiceChip(
                      label: Text(l10n.arabic),
                      selected: locale.languageCode == 'ar',
                      onSelected: (_) => ref.read(localeProvider.notifier).setLanguage('ar'),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    ChoiceChip(
                      label: Text(l10n.english),
                      selected: locale.languageCode == 'en',
                      onSelected: (_) => ref.read(localeProvider.notifier).setLanguage('en'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.appearance, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    ChoiceChip(
                      label: Text(l10n.themeSystem),
                      selected: themeMode == ThemeMode.system,
                      onSelected: (_) =>
                          ref.read(themeModeProvider.notifier).setMode(ThemeMode.system),
                    ),
                    ChoiceChip(
                      label: Text(l10n.themeLight),
                      selected: themeMode == ThemeMode.light,
                      onSelected: (_) =>
                          ref.read(themeModeProvider.notifier).setMode(ThemeMode.light),
                    ),
                    ChoiceChip(
                      label: Text(l10n.themeDark),
                      selected: themeMode == ThemeMode.dark,
                      onSelected: (_) =>
                          ref.read(themeModeProvider.notifier).setMode(ThemeMode.dark),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.privacyTitle, style: Theme.of(context).textTheme.titleLarge),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.analyticsConsentLabel),
                  subtitle: Text(
                    l10n.analyticsConsentBody,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: context.palette.textSecondary),
                  ),
                  value: recording,
                  onChanged: (value) => ref.read(analyticsProvider.notifier).setConsent(value),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          OutlinedButton(
            onPressed: () => ref.read(sessionControllerProvider.notifier).logout(),
            child: Text(l10n.logout),
          ),
        ],
      ),
    );
  }
}
