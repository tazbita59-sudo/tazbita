import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/google_auth_service.dart';
import '../../core/auth/session_controller.dart';
import '../../core/l10n/l10n.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/google_sign_in_button.dart';

/// The only self-serve registration in the app (docs/02 §1.1).
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _fullName = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _acceptedTerms = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _fullName.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  static final _emailPattern = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$');

  Future<void> _submit() async {
    final l10n = context.l10n;
    if (_fullName.text.trim().length < 2 ||
        _phone.text.trim().isEmpty ||
        !_emailPattern.hasMatch(_email.text.trim())) {
      setState(() => _error = l10n.errorGeneric);
      return;
    }
    if (_password.text != _confirm.text) {
      setState(() => _error = l10n.confirmPassword);
      return;
    }
    if (!_acceptedTerms) {
      setState(() => _error = l10n.acceptTerms);
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // The API creates the account as ACTIVE and returns a session, so the
      // router takes over as soon as the state changes.
      await ref.read(sessionControllerProvider.notifier).registerFreelancer(
            fullName: _fullName.text.trim(),
            phone: _phone.text.trim(),
            password: _password.text,
            email: _email.text.trim(),
          );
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

    return Scaffold(
      appBar: AppBar(leading: BackButton(onPressed: () => context.go('/select-account-type'))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.freelancerSignup, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.xl),
              AppTextField(label: l10n.fullName, controller: _fullName),
              AppTextField(
                label: l10n.phone,
                controller: _phone,
                keyboardType: TextInputType.phone,
                helperText: l10n.phoneHint,
              ),
              AppTextField(
                label: l10n.emailLabel,
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                helperText: l10n.emailInvalid,
              ),
              AppTextField(
                label: l10n.password,
                controller: _password,
                obscure: true,
                helperText: l10n.passwordRule,
              ),
              AppTextField(
                label: l10n.confirmPassword,
                controller: _confirm,
                obscure: true,
                errorText: _error,
              ),
              CheckboxListTile(
                value: _acceptedTerms,
                onChanged: (value) => setState(() => _acceptedTerms = value ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.acceptTerms, style: Theme.of(context).textTheme.bodySmall),
              ),
              const SizedBox(height: AppSpacing.sm),
              PrimaryButton(label: l10n.createAccount, loading: _loading, onPressed: _submit),
              if (GoogleAuthService.isConfigured) ...[
                const SizedBox(height: AppSpacing.md),
                const GoogleSignInButton(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
