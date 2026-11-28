import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/network/api_client.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import 'admin_repository.dart';
import 'admin_widgets.dart';

/// Admin-side account provisioning: creates the business and its owner login in
/// one step, then shows the credentials to hand over to the owner.
class AdminCreateAccountScreen extends ConsumerStatefulWidget {
  const AdminCreateAccountScreen({super.key});

  @override
  ConsumerState<AdminCreateAccountScreen> createState() => _AdminCreateAccountScreenState();
}

class _AdminCreateAccountScreenState extends ConsumerState<AdminCreateAccountScreen> {
  final _tradeName = TextEditingController();
  final _legalName = TextEditingController();
  final _address = TextEditingController();
  final _ownerName = TextEditingController();
  final _ownerPhone = TextEditingController();
  final _ownerEmail = TextEditingController();
  final _password = TextEditingController();

  String _category = 'RESTAURANT';
  String _cityId = 'cty_tanta';
  bool _obscurePassword = true;
  bool _loading = false;
  String? _error;
  String? _fieldError;
  AdminProvisionedAccount? _result;

  static const _cities = ['cty_tanta', 'cty_mahalla'];

  @override
  void dispose() {
    _tradeName.dispose();
    _legalName.dispose();
    _address.dispose();
    _ownerName.dispose();
    _ownerPhone.dispose();
    _ownerEmail.dispose();
    _password.dispose();
    super.dispose();
  }

  String get _accountType => _category == 'SUPPLIER' ? 'SUPPLIER' : 'RESTAURANT';

  String _cityName(AppLocalizations l10n, String id) =>
      id == 'cty_mahalla' ? l10n.adminCityMahalla : l10n.adminCityTanta;

  String _kindName(AppLocalizations l10n, String category) => switch (category) {
        'CAFE' => l10n.adminKindCafe,
        'SUPPLIER' => l10n.adminKindSupplier,
        _ => l10n.adminKindRestaurant,
      };

  String _generatePassword() {
    const letters = 'abcdefghjkmnpqrstuvwxyz';
    const upper = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
    const digits = '23456789';
    final random = Random.secure();
    String pick(String source) => source[random.nextInt(source.length)];
    final tail = List.generate(7, (_) => pick('$letters$digits')).join();
    return '${pick(upper)}${pick(letters)}${pick(digits)}$tail';
  }

  bool _validPhone(String value) {
    final digits = value.replaceAll(RegExp(r'[^\d+]'), '');
    final local = digits.startsWith('+20')
        ? '0${digits.substring(3)}'
        : digits.startsWith('0020')
            ? '0${digits.substring(4)}'
            : digits;
    return RegExp(r'^01[0125]\d{8}$').hasMatch(local);
  }

  bool _validEmail(String value) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(value.trim());

  bool _validPassword(String value) =>
      value.length >= 8 && RegExp(r'[A-Za-z]').hasMatch(value) && RegExp(r'\d').hasMatch(value);

  Future<void> _submit() async {
    final l10n = context.l10n;
    final tradeName = _tradeName.text.trim();
    final ownerName = _ownerName.text.trim();
    final phone = _ownerPhone.text.trim();
    final email = _ownerEmail.text.trim();

    String? error;
    if (tradeName.length < 2 || ownerName.length < 2) {
      error = l10n.adminFieldRequired;
    } else if (!_validPhone(phone)) {
      error = l10n.adminInvalidPhone;
    } else if (!_validEmail(email)) {
      error = l10n.adminInvalidEmail;
    } else if (!_validPassword(_password.text)) {
      error = l10n.adminPasswordWeak;
    }
    if (error != null) {
      setState(() {
        _fieldError = error;
        _error = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _fieldError = null;
      _error = null;
    });
    try {
      final account = await ref.read(adminRepositoryProvider).provisionAccount(
            accountType: _accountType,
            businessCategory: _category,
            tradeName: tradeName,
            cityId: _cityId,
            legalName: _legalName.text,
            address: _address.text,
            ownerFullName: ownerName,
            ownerPhone: phone,
            ownerEmail: email,
            password: _password.text,
          );
      ref.invalidate(adminAccountsProvider);
      ref.invalidate(adminBusinessesProvider);
      ref.invalidate(adminStatsProvider);
      if (!mounted) return;
      setState(() => _result = account);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.messageFor(Localizations.localeOf(context).languageCode));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _reset() {
    setState(() {
      _result = null;
      _tradeName.clear();
      _legalName.clear();
      _address.clear();
      _ownerName.clear();
      _ownerPhone.clear();
      _ownerEmail.clear();
      _password.clear();
      _error = null;
      _fieldError = null;
    });
  }

  String _receipt(AppLocalizations l10n) {
    final account = _result!;
    return [
      '${l10n.adminBusinessLabel}: ${account.tradeName} (${_kindName(l10n, account.businessCategory)})',
      '${l10n.adminOwnerLabel}: ${account.fullName}',
      '${l10n.adminLoginEmail}: ${account.email}',
      '${l10n.adminLoginPhone}: ${account.phone}',
      '${l10n.password}: ${_password.text}',
      '${l10n.adminAccountId}: ${account.userId}',
      l10n.adminCredentialsNote,
    ].join('\n');
  }

  Future<void> _copyAll() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: _receipt(l10n)));
    messenger.showSnackBar(SnackBar(content: Text(l10n.adminCopied)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final result = _result;

    return Scaffold(
      appBar: AppBar(
        title: Text(result == null ? l10n.adminNewAccountTitle : l10n.adminCredentialsTitle),
        leading: BackButton(
          onPressed: () => context.canPop() ? context.pop() : context.go('/admin'),
        ),
      ),
      body: SafeArea(
        child: result == null
            ? ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  Text(
                    l10n.adminNewAccountIntro,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: context.palette.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AdminSectionHeading(title: l10n.adminBusinessKind),
                        AdminFilterRow(
                          selected: _category,
                          items: [
                            (l10n.adminKindRestaurant, 'RESTAURANT'),
                            (l10n.adminKindCafe, 'CAFE'),
                            (l10n.adminKindSupplier, 'SUPPLIER'),
                          ],
                          onSelected: (value) => setState(() => _category = value ?? 'RESTAURANT'),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          label: l10n.adminTradeName,
                          controller: _tradeName,
                          helperText: l10n.adminTradeNameHint,
                          maxLength: 120,
                          textInputAction: TextInputAction.next,
                        ),
                        AppTextField(
                          label: l10n.adminLegalName,
                          controller: _legalName,
                          maxLength: 160,
                          textInputAction: TextInputAction.next,
                        ),
                        DropdownButtonFormField<String>(
                          initialValue: _cityId,
                          decoration: InputDecoration(labelText: l10n.city),
                          items: [
                            for (final id in _cities)
                              DropdownMenuItem(value: id, child: Text(_cityName(l10n, id))),
                          ],
                          onChanged: (value) => setState(() => _cityId = value ?? _cityId),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          label: l10n.adminAddress,
                          controller: _address,
                          maxLength: 200,
                          textInputAction: TextInputAction.next,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AdminSectionHeading(title: l10n.adminOwnerSection),
                        AppTextField(
                          label: l10n.adminOwnerName,
                          controller: _ownerName,
                          maxLength: 120,
                          textInputAction: TextInputAction.next,
                        ),
                        AppTextField(
                          label: l10n.adminLoginPhone,
                          controller: _ownerPhone,
                          keyboardType: TextInputType.phone,
                          helperText: '01xxxxxxxxx',
                          textInputAction: TextInputAction.next,
                        ),
                        AppTextField(
                          label: l10n.adminOwnerEmail,
                          controller: _ownerEmail,
                          keyboardType: TextInputType.emailAddress,
                          helperText: l10n.adminOwnerEmailHint,
                          textInputAction: TextInputAction.next,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: TextField(
                            controller: _password,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            decoration: InputDecoration(
                              labelText: l10n.password,
                              helperText: l10n.adminPasswordPolicy,
                              suffixIcon: IconButton(
                                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                tooltip: _obscurePassword
                                    ? l10n.adminShowPassword
                                    : l10n.adminHidePassword,
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: OutlinedButton.icon(
                            onPressed: () => setState(() => _password.text = _generatePassword()),
                            icon: const Icon(Icons.autorenew, size: 18),
                            label: Text(l10n.adminGeneratePassword),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_fieldError != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      _fieldError!,
                      style: const TextStyle(color: AppColors.danger),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      _error!,
                      style: const TextStyle(color: AppColors.danger),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  PrimaryButton(
                    label: l10n.adminCreateAccount,
                    loading: _loading,
                    onPressed: _submit,
                  ),
                ],
              )
            : _CredentialsView(
                account: result,
                password: _password.text,
                kindName: _kindName(l10n, result.businessCategory),
                cityName: _cityName(l10n, result.cityId),
                onCopy: _copyAll,
                onAnother: _reset,
                onDone: () => context.canPop() ? context.pop() : context.go('/admin'),
              ),
      ),
    );
  }
}

class _CredentialsView extends StatelessWidget {
  const _CredentialsView({
    required this.account,
    required this.password,
    required this.kindName,
    required this.cityName,
    required this.onCopy,
    required this.onAnother,
    required this.onDone,
  });

  final AdminProvisionedAccount account;
  final String password;
  final String kindName;
  final String cityName;
  final VoidCallback onCopy;
  final VoidCallback onAnother;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final titleStyle = Theme.of(context).textTheme.bodySmall?.copyWith(color: context.palette.textSecondary);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Row(
          children: [
            const Icon(Icons.check_circle, color: AppColors.success, size: 28),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(l10n.adminCreateAccountDone, style: Theme.of(context).textTheme.titleMedium),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminSectionHeading(title: l10n.adminCredentialsTitle),
              _Row(label: l10n.adminBusinessLabel, value: '${account.tradeName} · $kindName'),
              _Row(label: l10n.city, value: cityName),
              _Row(label: l10n.adminOwnerLabel, value: account.fullName),
              _Row(label: l10n.adminLoginEmail, value: account.email, selectable: true),
              _Row(label: l10n.adminLoginPhone, value: account.phone, selectable: true),
              _Row(label: l10n.password, value: password, selectable: true),
              _Row(label: l10n.adminAccountId, value: account.userId),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.adminCredentialsNote,
                style: titleStyle,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        PrimaryButton(label: l10n.adminCopyAll, onPressed: onCopy),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton(onPressed: onAnother, child: Text(l10n.adminCreateAnother)),
        TextButton(onPressed: onDone, child: Text(l10n.adminBackToAccounts)),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.selectable = false});

  final String label;
  final String value;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final valueStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: context.palette.textSecondary),
            ),
          ),
          Expanded(
            child: selectable
                ? SelectableText(value, style: valueStyle)
                : Text(value, style: valueStyle),
          ),
        ],
      ),
    );
  }
}
