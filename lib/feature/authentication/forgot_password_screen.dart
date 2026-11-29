import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/common/utils/validators.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_button.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_brand.dart';
import 'package:pocket_studio/feature/authentication/auth_background.dart';

/// Forgot-password flow. Honest in demo builds: no email is actually sent.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _email = TextEditingController();
  String? _emailError;
  bool _submitted = false;
  bool _busy = false;
  String? _requestError;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = Validators.email(_email.text);
    setState(() {
      _emailError = email.error;
    });
    if (!email.isValid) return;
    if (_busy) return;
    setState(() { _busy = true; _requestError = null; _submitted = false; });
    try {
      await ref.read(authStateProvider.notifier)
          .sendPasswordReset(email: _email.text.trim());
      if (mounted) setState(() => _submitted = true);
    } catch (_) {
      if (mounted) setState(() => _requestError = 'Could not submit the reset request. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AuthBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    onPressed: () => context.go('/auth/login'),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                ),
                const SizedBox(height: 8),
                const Center(child: PsBrandMark(size: 48, borderRadius: 14)),
                const SizedBox(height: 20),
                Text(
                  'Reset your password',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Enter the email address associated with your account.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Email',
                    prefixIcon: const Icon(
                      Icons.mail_outline_rounded,
                      size: 20,
                    ),
                    errorText: _emailError,
                  ),
                ),
                const SizedBox(height: 18),
                PsButton.primary(
                  label: 'Send reset link',
                  icon: Icons.send_rounded,
                  loading: _busy,
                  onPressed: _busy ? null : _submit,
                ),
                const SizedBox(height: 16),
                if (_requestError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(_requestError!, style: TextStyle(color: theme.colorScheme.error)),
                  ),
                if (_submitted)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: AppColors.amber.withValues(alpha: 0.12),
                      border: Border.all(
                        color: AppColors.amber.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: AppColors.amber,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            const String.fromEnvironment('CF_AUTH_URL').isEmpty
                                ? 'Demo mode: no reset email was sent.'
                                : 'Reset request submitted. Follow the configured recovery process.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.amber,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
