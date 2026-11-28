import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';

/// This build ships three account types: job seeker, restaurant and café.
/// Only the freelancer card leads to a registration path; restaurant and café
/// cards lead to login only — those accounts are created by the platform team
/// (docs/02 §2.1). Café login uses the restaurant role because a café is a
/// restaurant business tagged with the «كافيه» category.
class AccountSelectionScreen extends StatelessWidget {
  const AccountSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSpacing.lg),
              Text(l10n.chooseAccountType, style: Theme.of(context).textTheme.displaySmall),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.welcomeBody,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: context.palette.textSecondary),
              ),
              const SizedBox(height: AppSpacing.xl),
              _RoleCard(
                accent: AppColors.roleFreelancer,
                icon: Icons.person_search_outlined,
                title: l10n.freelancerCardTitle,
                body: l10n.freelancerCardBody,
                action: FilledButton(
                  onPressed: () => context.go('/auth/freelancer-login'),
                  child: Text(l10n.freelancerCta),
                ),
                secondary: TextButton(
                  onPressed: () => context.go('/auth/freelancer-signup'),
                  child: Text(l10n.createAccount),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _RoleCard(
                accent: AppColors.roleRestaurant,
                icon: Icons.storefront_outlined,
                title: l10n.restaurantCardTitle,
                body: l10n.restaurantCardBody,
                action: OutlinedButton(
                  onPressed: () => context.go('/auth/restaurant-login'),
                  child: Text(l10n.restaurantCta),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _RoleCard(
                accent: AppColors.roleRestaurant,
                icon: Icons.local_cafe_outlined,
                title: l10n.cafeCardTitle,
                body: l10n.cafeCardBody,
                action: OutlinedButton(
                  onPressed: () => context.go('/auth/cafe-login'),
                  child: Text(l10n.cafeCta),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 18, color: context.palette.textTertiary),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.closedSignupNote,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: context.palette.textTertiary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.accent,
    required this.icon,
    required this.title,
    required this.body,
    required this.action,
    this.secondary,
  });

  final Color accent;
  final IconData icon;
  final String title;
  final String body;
  final Widget action;
  final Widget? secondary;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 44,
                width: 44,
                decoration: BoxDecoration(color: accent.withAlpha(28), shape: BoxShape.circle),
                child: Icon(icon, color: accent),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(title, style: Theme.of(context).textTheme.titleLarge),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            body,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: context.palette.textSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          action,
          if (secondary != null) secondary!,
        ],
      ),
    );
  }
}
