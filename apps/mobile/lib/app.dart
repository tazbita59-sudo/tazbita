import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/analytics/analytics_controller.dart';
import 'core/router/app_router.dart';
import 'core/settings/locale_controller.dart';
import 'core/settings/theme_controller.dart';
import 'core/theme/app_theme.dart';
import 'l10n/generated/app_localizations.dart';

class MarketplaceApp extends ConsumerWidget {
  const MarketplaceApp({super.key, this.adminOnly = false});

  /// True for the standalone admin build: the router then serves only the
  /// platform sign-in and the /admin shell.
  final bool adminOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider(adminOnly));
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final fontFamily = AppTheme.fontFamilyFor(locale);
    // Keeps the session-replay client (and its consent state) alive app-wide.
    ref.watch(analyticsProvider);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      theme: AppTheme.light(fontFamily: fontFamily),
      darkTheme: AppTheme.dark(fontFamily: fontFamily),
      themeMode: themeMode,
      routerConfig: router,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
    );
  }
}
