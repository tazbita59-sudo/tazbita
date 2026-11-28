import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/google_auth_service.dart';
import '../../core/auth/models.dart';
import '../../core/auth/session_controller.dart';
import '../../core/l10n/l10n.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/google_sign_in_button.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, required this.accountType});

  final AccountType accountType;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    if (_phone.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _error = l10n.errorGeneric);
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await ref.read(sessionControllerProvider.notifier).login(
            identifier: _phone.text.trim(),
            password: _password.text,
            accountType: widget.accountType,
          );
      // The router guard reacts to the session change and sends the user to
      // the dashboard for this account type.
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.messageFor(Localizations.localeOf(context).languageCode));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isFreelancer = widget.accountType == AccountType.freelancer;
    final isAdmin = widget.accountType == AccountType.admin;
    final accent = switch (widget.accountType) {
      AccountType.freelancer => AppColors.roleFreelancer,
      AccountType.restaurant => AppColors.roleRestaurant,
      AccountType.supplier => AppColors.roleSupplier,
      AccountType.admin => AppColors.roleAdmin,
    };

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.go('/select-account-type')),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(
                isFreelancer
                    ? Icons.person_search_outlined
                    : isAdmin
                        ? Icons.admin_panel_settings_outlined
                        : widget.accountType == AccountType.restaurant
                            ? Icons.storefront_outlined
                            : Icons.local_shipping_outlined,
                size: 40,
                color: accent,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.login,
                style: Theme.of(context).textTheme.headlineMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              if (!isFreelancer)
                Text(
                  isAdmin ? l10n.adminLoginNote : l10n.closedSignupNote,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: context.palette.textSecondary),
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: AppSpacing.xl),
              AppTextField(
                label: l10n.phoneOrEmail,
                controller: _phone,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                helperText: l10n.phoneOrEmailHint,
              ),
              AppTextField(
                label: l10n.password,
                controller: _password,
                obscure: true,
                textInputAction: TextInputAction.done,
                errorText: _error,
              ),
              const SizedBox(height: AppSpacing.sm),
              PrimaryButton(label: l10n.signIn, loading: _loading, onPressed: _submit),
              if (isFreelancer && GoogleAuthService.isConfigured) ...[
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(child: Divider(color: context.palette.border)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                      child: Text(
                        l10n.orDivider,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: context.palette.textTertiary),
                      ),
                    ),
                    Expanded(child: Divider(color: context.palette.border)),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                const GoogleSignInButton(),
              ],
              if (isFreelancer) ...[
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  onPressed: () => context.go('/auth/freelancer-signup'),
                  child: Text(l10n.signUp),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              TextButton(
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.comingSoon)),
                ),
                child: Text(l10n.forgotPassword),
              ),
              const PoweredBy(),
            ],
          ),
        ),
      ),
    );
  }
}
