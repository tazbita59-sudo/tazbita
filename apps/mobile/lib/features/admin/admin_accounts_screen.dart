import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import 'admin_repository.dart';
import 'admin_widgets.dart';

class AdminAccountsScreen extends ConsumerStatefulWidget {
  const AdminAccountsScreen({super.key});

  @override
  ConsumerState<AdminAccountsScreen> createState() => _AdminAccountsScreenState();
}

class _AdminAccountsScreenState extends ConsumerState<AdminAccountsScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  AdminAccountsQuery _query = const AdminAccountsQuery();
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

  Future<void> _toggle(AdminAccount account) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    setState(() => _busyId = account.id);
    try {
      await ref
          .read(adminRepositoryProvider)
          .setAccountStatus(account.id, suspend: !account.isSuspended);
      ref.invalidate(adminAccountsProvider);
      ref.invalidate(adminStatsProvider);
      messenger.showSnackBar(
        SnackBar(
          content: Text(account.isSuspended ? l10n.adminReactivatedDone : l10n.adminSuspendedDone),
        ),
      );
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.messageFor(languageCode))));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final accounts = ref.watch(adminAccountsProvider(_query));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.adminAccountsTab)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/admin/create-account'),
        icon: const Icon(Icons.person_add_alt_1),
        label: Text(l10n.adminNewAccount),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, 96),
        children: [
          AdminSearchField(
            controller: _search,
            hint: l10n.adminSearchAccounts,
            onChanged: _onSearch,
          ),
          const SizedBox(height: AppSpacing.md),
          AdminFilterRow(
            selected: _query.type,
            items: [
              (l10n.adminFilterAll, null),
              (l10n.adminFreelancer, 'FREELANCER'),
              (l10n.adminRestaurant, 'RESTAURANT'),
              (l10n.adminSupplier, 'SUPPLIER'),
            ],
            onSelected: (value) => setState(
              () => _query = value == null
                  ? _query.copyWith(clearType: true)
                  : _query.copyWith(type: value),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AdminFilterRow(
            selected: _query.status,
            items: [
              (l10n.adminFilterAll, null),
              (l10n.adminActive, 'ACTIVE'),
              (l10n.adminSuspended, 'SUSPENDED'),
              (l10n.adminInvited, 'INVITED'),
            ],
            onSelected: (value) => setState(
              () => _query = value == null
                  ? _query.copyWith(clearStatus: true)
                  : _query.copyWith(status: value),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          accounts.when(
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
              onAction: () => ref.invalidate(adminAccountsProvider(_query)),
            ),
            data: (items) => items.isEmpty
                ? StateMessage(
                    icon: Icons.people_outline,
                    title: l10n.adminAccountsEmpty,
                  )
                : Column(
                    children: [
                      for (final account in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: _AccountCard(
                            account: account,
                            busy: _busyId == account.id,
                            onToggle: () => _toggle(account),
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

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.account, required this.busy, required this.onToggle});

  final AdminAccount account;
  final bool busy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final secondary = context.palette.textSecondary;
    final meta = [
      account.phone,
      if (account.businessName != null) account.businessName!,
      if (account.email != null) account.email!,
    ].join(' · ');

    return SectionCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(account.fullName, style: Theme.of(context).textTheme.titleSmall),
              ),
              AdminPill(
                label: adminAccountStatusLabel(l10n, account.status),
                color: adminAccountStatusColor(account.status),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${adminTypeLabel(l10n, account.accountType)} · $meta',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: secondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: busy
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : TextButton.icon(
                    onPressed: onToggle,
                    icon: Icon(
                      account.isSuspended ? Icons.play_arrow : Icons.block,
                      size: 18,
                      color: account.isSuspended ? AppColors.success : AppColors.danger,
                    ),
                    label: Text(
                      account.isSuspended ? l10n.adminReactivate : l10n.adminSuspend,
                      style: TextStyle(
                        color: account.isSuspended ? AppColors.success : AppColors.danger,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
