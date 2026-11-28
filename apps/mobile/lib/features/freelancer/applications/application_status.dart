import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_theme.dart';

/// One place maps a backend status to its Arabic/English label and colour, so
/// the freelancer list and the restaurant inbox never disagree.
({String label, Color color}) applicationStatusStyle(BuildContext context, String status) {
  final l10n = context.l10n;
  return switch (status) {
    'UNDER_REVIEW' => (label: l10n.statusUnderReview, color: const Color(0xFF8A5A00)),
    'CONTACTED' => (label: l10n.statusContacted, color: const Color(0xFF1B6AC9)),
    'ACCEPTED' => (label: l10n.statusAccepted, color: AppColors.success),
    'REJECTED' => (label: l10n.statusRejected, color: AppColors.danger),
    'WITHDRAWN' => (label: l10n.statusWithdrawn, color: context.palette.textTertiary),
    _ => (label: l10n.statusNew, color: context.palette.textSecondary),
  };
}

class ApplicationStatusChip extends StatelessWidget {
  const ApplicationStatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final style = applicationStatusStyle(context, status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: style.color.withAlpha(24),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        style.label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: style.color),
      ),
    );
  }
}
