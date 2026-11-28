import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/session_controller.dart';
import '../../core/l10n/l10n.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';

class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key, required this.verificationId});

  final String verificationId;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  final _code = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(sessionControllerProvider.notifier).verifyOtp(
            verificationId: widget.verificationId,
            code: _code.text.trim(),
          );
      // Guard redirects to the freelancer shell on the session change.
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
      appBar: AppBar(leading: BackButton(onPressed: () => context.go('/auth/freelancer-signup'))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.otpTitle, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.otpBody,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: context.palette.textSecondary),
              ),
              const SizedBox(height: AppSpacing.xl),
              AppTextField(
                label: l10n.code,
                controller: _code,
                keyboardType: TextInputType.number,
                maxLength: 6,
                errorText: _error,
              ),
              PrimaryButton(label: l10n.verify, loading: _loading, onPressed: _verify),
              const SizedBox(height: AppSpacing.lg),
              Text(
                l10n.closedSignupNote,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.palette.textTertiary),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
