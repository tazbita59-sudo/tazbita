import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/l10n.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import 'admin_repository.dart';
import 'admin_widgets.dart';

class AdminBusinessesScreen extends ConsumerStatefulWidget {
  const AdminBusinessesScreen({super.key});

  @override
  ConsumerState<AdminBusinessesScreen> createState() => _AdminBusinessesScreenState();
}

class _AdminBusinessesScreenState extends ConsumerState<AdminBusinessesScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  AdminBusinessesQuery _query = const AdminBusinessesQuery();
  String? _busyId;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _query = _query.copyWith(q: value));
    });
  }

  Future<void> _setVerification(AdminBusiness business, String status) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    setState(() => _busyId = business.id);
    try {
      await ref.read(adminRepositoryProvider).setVerification(business.id, status);
      ref.invalidate(adminBusinessesProvider);
      ref.invalidate(adminStatsProvider);
      messenger.showSnackBar(SnackBar(content: Text(l10n.adminVerificationUpdated)));
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.messageFor(languageCode))));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final businesses = ref.watch(adminBusinessesProvider(_query));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.adminBusinessesTab)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          AdminSearchField(
            controller: _search,
            hint: l10n.adminSearchBusinesses,
            onChanged: _onSearch,
          ),
          const SizedBox(height: AppSpacing.md),
          AdminFilterRow(
            selected: _query.kind,
            items: [
              (l10n.adminFilterAll, null),
              (l10n.adminRestaurant, 'RESTAURANT'),
              (l10n.adminSupplier, 'SUPPLIER'),
            ],
            onSelected: (value) => setState(
              () => _query = value == null
                  ? _query.copyWith(clearKind: true)
                  : _query.copyWith(kind: value),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AdminFilterRow(
            selected: _query.verification,
            items: [
              (l10n.adminFilterAll, null),
              (l10n.adminVerified, 'VERIFIED'),
              (l10n.adminPending, 'PENDING'),
              (l10n.adminUnverified, 'UNVERIFIED'),
            ],
            onSelected: (value) => setState(
              () => _query = value == null
                  ? _query.copyWith(clearVerification: true)
                  : _query.copyWith(verification: value),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          businesses.when(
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
              onAction: () => ref.invalidate(adminBusinessesProvider(_query)),
            ),
            data: (items) => items.isEmpty
                ? StateMessage(icon: Icons.storefront_outlined, title: l10n.adminBusinessesEmpty)
                : Column(
                    children: [
                      for (final business in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: _BusinessCard(
                            business: business,
                            busy: _busyId == business.id,
                            onSelect: (status) => _setVerification(business, status),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _BusinessCard extends StatelessWidget {
  const _BusinessCard({required this.business, required this.busy, required this.onSelect});

  final AdminBusiness business;
  final bool busy;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final secondary = context.palette.textSecondary;
    final meta = [
      adminTypeLabel(l10n, business.kind),
      business.phone,
      if (business.ownerName != null) '${l10n.adminOwner}: ${business.ownerName}',
    ].join(' · ');

    return SectionCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(business.tradeName, style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      business.legalName.isEmpty ? business.id : business.legalName,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: context.palette.textTertiary),
                    ),
                  ],
                ),
              ),
              AdminPill(
                label: adminVerificationLabel(l10n, business.verificationStatus),
                color: adminVerificationColor(business.verificationStatus),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(meta, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: secondary)),
          const SizedBox(height: AppSpacing.sm),
          if (busy)
            const Align(
              alignment: AlignmentDirectional.centerEnd,
              child: SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final status in const ['VERIFIED', 'PENDING', 'UNVERIFIED'])
                  ChoiceChip(
                    label: Text(adminVerificationLabel(l10n, status)),
                    selected: business.verificationStatus == status,
                    onSelected: business.verificationStatus == status ? null : (_) => onSelect(status),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
