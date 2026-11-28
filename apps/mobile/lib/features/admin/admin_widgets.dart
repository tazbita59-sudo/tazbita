import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/app_widgets.dart';

String adminTypeLabel(AppLocalizations l10n, String type) => switch (type) {
      'FREELANCER' => l10n.adminFreelancer,
      'RESTAURANT' => l10n.adminRestaurant,
      'SUPPLIER' => l10n.adminSupplier,
      _ => type,
    };

String adminAccountStatusLabel(AppLocalizations l10n, String status) => switch (status) {
      'ACTIVE' => l10n.adminActive,
      'SUSPENDED' => l10n.adminSuspended,
      'INVITED' || 'PENDING_OTP' => l10n.adminInvited,
      _ => status,
    };

String adminVerificationLabel(AppLocalizations l10n, String status) => switch (status) {
      'VERIFIED' => l10n.adminVerified,
      'PENDING' => l10n.adminPending,
      _ => l10n.adminUnverified,
    };

String adminActionLabel(AppLocalizations l10n, String action) => switch (action) {
      'account.suspended' => l10n.adminActionAccountSuspended,
      'account.reactivated' => l10n.adminActionAccountReactivated,
      'business.verification.updated' => l10n.adminActionVerification,
      _ => l10n.adminActionOther,
    };

/// Short local timestamp for activity rows.
String adminTimestamp(DateTime value) {
  final local = value.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)} ${two(local.hour)}:${two(local.minute)}';
}

/// Search box used by the admin lists.
class AdminSearchField extends StatelessWidget {
  const AdminSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              ),
      ),
    );
  }
}

/// A single-select chip row: `null` always means "everything".
class AdminFilterRow extends StatelessWidget {
  const AdminFilterRow({super.key, required this.items, required this.selected, required this.onSelected});

  final List<(String label, String? value)> items;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        for (final item in items)
          ChoiceChip(
            label: Text(item.$1),
            selected: selected == item.$2,
            onSelected: (_) => onSelected(item.$2),
          ),
      ],
    );
  }
}

/// Small rounded label for a status or verification value.
class AdminPill extends StatelessWidget {
  const AdminPill({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withAlpha(90)),
      ),
      child: Text(
        label,
        style: Theme.of(context)
            .textTheme
            .bodySmall
            ?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class AdminSectionHeading extends StatelessWidget {
  const AdminSectionHeading({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Two KPI tiles side by side — [KpiTile] already expands itself.
class AdminKpiPair extends StatelessWidget {
  const AdminKpiPair({super.key, required this.first, required this.second});

  final KpiTile first;
  final KpiTile second;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [first, const SizedBox(width: AppSpacing.sm), second],
        ),
      ),
    );
  }
}

Color adminVerificationColor(String status) => switch (status) {
      'VERIFIED' => AppColors.success,
      'PENDING' => AppColors.warning,
      _ => AppColors.danger,
    };

Color adminAccountStatusColor(String status) => switch (status) {
      'ACTIVE' => AppColors.success,
      'SUSPENDED' => AppColors.danger,
      'INVITED' || 'PENDING_OTP' => AppColors.warning,
      _ => adminNeutral,
    };

/// Neutral grey for statuses without a dedicated colour.
const Color adminNeutral = Color(0xFF9AA3B4);
