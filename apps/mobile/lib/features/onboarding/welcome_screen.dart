import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Icon(Icons.storefront, size: 56, color: context.palette.primaryOnSurface),
              const SizedBox(height: AppSpacing.xl),
              Text(l10n.welcomeTitle, style: Theme.of(context).textTheme.displaySmall),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.welcomeBody,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: context.palette.textSecondary),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () => context.go('/select-account-type'),
                child: Text(l10n.getStarted),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                onPressed: () => context.go('/select-account-type'),
                child: Text(l10n.alreadyHaveAccount),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }
}
