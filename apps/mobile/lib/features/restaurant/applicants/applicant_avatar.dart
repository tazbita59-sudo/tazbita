import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import 'applicants_repository.dart';

/// The applicant's photo, falling back to their initial until (or unless) they
/// upload one. The bytes are private, so they come through the session token.
class ApplicantAvatar extends ConsumerWidget {
  const ApplicantAvatar({
    super.key,
    required this.applicationId,
    required this.initial,
    this.radius = 18,
  });

  final String applicationId;
  final String initial;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final avatar = ref.watch(applicantAvatarProvider(applicationId));
    final fallback = _InitialAvatar(initial: initial, radius: radius);

    return avatar.maybeWhen(
      data: (bytes) => bytes.isEmpty
          ? fallback
          : CircleAvatar(
              radius: radius,
              backgroundColor: AppColors.brandPrimary.withAlpha(28),
              backgroundImage: MemoryImage(Uint8List.fromList(bytes)),
            ),
      orElse: () => fallback,
    );
  }
}

class _InitialAvatar extends StatelessWidget {
  const _InitialAvatar({required this.initial, required this.radius});

  final String initial;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.brandPrimary.withAlpha(28),
      child: Text(
        initial.trim().isEmpty ? ' ' : initial.substring(0, 1),
        style: radius >= 24
            ? Theme.of(context).textTheme.titleLarge
            : Theme.of(context).textTheme.titleMedium,
      ),
    );
  }
}
