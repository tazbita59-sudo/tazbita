import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import 'account_repository.dart';

/// Facebook-style profile header: cover banner, photo overlapping its edge,
/// then the business name and contact number. Restaurant and supplier accounts
/// only — freelancers keep the standard profile.
class AccountHeader extends ConsumerWidget {
  const AccountHeader({super.key, required this.editRoute});

  final String editRoute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final account = ref.watch(accountProfileProvider);

    return account.when(
      loading: () => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (profile) {
        final cover = ref.watch(accountCoverProvider(profile.coverUpdatedAt)).valueOrNull;
        final photo = ref.watch(accountAvatarProvider(profile.avatarUpdatedAt)).valueOrNull;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  child: SizedBox(
                    height: 132,
                    width: double.infinity,
                    child: cover == null
                        ? _CoverFallback(kind: profile.kind)
                        : Image.memory(
                            cover,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                          ),
                  ),
                ),
                PositionedDirectional(
                  top: AppSpacing.sm,
                  end: AppSpacing.sm,
                  child: Material(
                    color: Colors.black.withAlpha(90),
                    borderRadius: BorderRadius.circular(24),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () => context.push(editRoute),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.edit_outlined, size: 16, color: Colors.white),
                            const SizedBox(width: 6),
                            Text(
                              l10n.editAccount,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                PositionedDirectional(
                  bottom: -34,
                  start: AppSpacing.lg,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: context.palette.surface, width: 3),
                    ),
                    child: CircleAvatar(
                      radius: 34,
                      backgroundColor: context.palette.surfaceSunken,
                      backgroundImage: photo == null ? null : MemoryImage(photo),
                      child: photo != null
                          ? null
                          : Text(
                              profile.name.isEmpty ? ' ' : profile.name.substring(0, 1),
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxl + AppSpacing.xs),
            Text(profile.name, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              profile.phone,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: context.palette.textSecondary),
              textDirection: TextDirection.ltr,
            ),
          ],
        );
      },
    );
  }
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback({required this.kind});

  final String kind;

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.roleAccent(kind);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [accent.withAlpha(210), accent.withAlpha(120)],
        ),
      ),
      child: Align(
        alignment: AlignmentDirectional.bottomEnd,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Icon(
            kind == 'SUPPLIER' ? Icons.storefront_outlined : Icons.restaurant_outlined,
            color: Colors.white.withAlpha(120),
            size: 56,
          ),
        ),
      ),
    );
  }
}
