import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/common/utils/validators.dart';
import 'package:pocket_studio/core/designsystem/widgets/demo_banner.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_button.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_brand.dart';
import 'package:pocket_studio/feature/authentication/auth_background.dart';
import 'package:pocket_studio/feature/authentication/auth_switch_tabs.dart';

/// Email/password registration with confirm-password. No phone registration.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _email = TextEditingController();
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _waiting = false;
  String? _emailError;
  String? _nameError;
  String? _passwordError;
  String? _confirmError;

  @override
  void dispose() {
    _email.dispose();
    _name.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = Validators.email(_email.text);
    final name = Validators.notEmpty(_name.text, label: 'Name');
    final pass = Validators.password(_password.text);
    final confirm = Validators.confirmPassword(_confirm.text, _password.text);
    setState(() {
      _emailError = email.error;
      _nameError = name.error;
      _passwordError = pass.error;
      _confirmError = confirm.error;
    });
    if (!email.isValid || !name.isValid || !pass.isValid || !confirm.isValid) {
      return;
    }
    final ok = await ref
        .read(authStateProvider.notifier)
        .register(
          email: _email.text.trim(),
          password: _password.text,
          displayName: _name.text.trim(),
        );
    if (ok) {
      // Router redirects to the dashboard for a local/demo account.
      return;
    }
    final err = (ref.read(authStateProvider).error ?? '');
    final lower = err.toLowerCase();
    if (lower.contains('approve') ||
        lower.contains('pending') ||
        err.contains('အတည်ပြု')) {
      setState(() => _waiting = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    final theme = Theme.of(context);

    if (_waiting) {
      return _RegisterWaiting(onBack: () => context.go('/auth/login'));
    }

    return AuthBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    onPressed: () => context.go('/auth'),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                ),
                const SizedBox(height: 8),
                const Center(child: PsBrandMark(size: 48, borderRadius: 14)),
                const SizedBox(height: 18),
                const AuthSwitchTabs(selectedIndex: 0),
                const SizedBox(height: 14),
                const PsBrandTitle(),
                const SizedBox(height: 6),
                Text(
                  'Create your account',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Register with your email — no phone number needed.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 8),
                if (const String.fromEnvironment('CF_AUTH_URL').isEmpty)
                const DemoBanner(
                  text:
                      'Demo build: accounts are stored on-device and '
                      'password-hashed. Wire a backend (see README) for real '
                      'email verification and recovery.',
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _name,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'Display name',
                    prefixIcon: const Icon(
                      Icons.person_outline_rounded,
                      size: 20,
                    ),
                    errorText: _nameError,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'Email',
                    prefixIcon: const Icon(
                      Icons.mail_outline_rounded,
                      size: 20,
                    ),
                    errorText: _emailError,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _password,
                  autofillHints: const [AutofillHints.password],
                  obscureText: _obscure,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'Password (8+ characters)',
                    prefixIcon: const Icon(
                      Icons.lock_outline_rounded,
                      size: 20,
                    ),
                    suffixIcon: IconButton(
                      tooltip: _obscure ? 'Show password' : 'Hide password',
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                    errorText: _passwordError,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _confirm,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Confirm password',
                    prefixIcon: const Icon(
                      Icons.lock_outline_rounded,
                      size: 20,
                    ),
                    errorText: _confirmError,
                  ),
                ),
                if (auth.error != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: AppColors.danger.withValues(alpha: 0.12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 18,
                          color: AppColors.danger,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            auth.error!,
                            style: const TextStyle(
                              color: AppColors.danger,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                PsButton.primary(
                  label: 'Create account',
                  icon: Icons.person_add_alt_1_rounded,
                  loading: auth.busy,
                  onPressed: auth.busy ? null : _submit,
                ),
                const SizedBox(height: 18),
                Center(
                  child: Tooltip(
                    message: 'Back to login',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => context.go('/auth/login'),
                      child: const Padding(
                        padding: EdgeInsets.all(8),
                        child: PsBrandMark(size: 44, borderRadius: 12),
                      ),
                    ),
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

/// Shown after registration when the backend requires admin approval
/// (Telegram-gated). Nothing is logged in until the admin approves.
class _RegisterWaiting extends StatelessWidget {
  const _RegisterWaiting({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AuthBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const PsBrandTitle(),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        color: theme.colorScheme.surface.withValues(alpha: 0.6),
                        border: Border.all(
                          color: AppColors.violet.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.hourglass_top_rounded,
                            size: 42,
                            color: AppColors.violetBright,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Admin အတည်ပြုမှုအား စောင့်ပါ',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Your account was submitted for approval. You can '
                            'log in once the admin approves it via Telegram.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.65,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    PsButton.secondary(
                      label: 'Back to login',
                      icon: Icons.arrow_back_rounded,
                      onPressed: onBack,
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
