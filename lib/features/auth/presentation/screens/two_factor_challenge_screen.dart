import 'package:flutter/material.dart';

import '../../../../core/navigation/app_router.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/session_controller.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_primary_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../data/auth_repository.dart';
import 'login_screen.dart';

/// Second step of a 2FA-protected login.
///
/// Receives the short-lived challenge token issued by `/auth/login` and
/// exchanges a 6-digit authenticator code (or one-time recovery code) for a
/// full session via `/auth/2fa/verify-login`.
class TwoFactorChallengeScreen extends StatefulWidget {
  const TwoFactorChallengeScreen({
    super.key,
    required this.challengeToken,
    this.user,
    this.email,
    this.password,
    this.rememberMe = true,
  });

  final String challengeToken;
  final Map<String, dynamic>? user;
  final String? email;
  final String? password;
  final bool rememberMe;

  @override
  State<TwoFactorChallengeScreen> createState() =>
      _TwoFactorChallengeScreenState();
}

class _TwoFactorChallengeScreenState extends State<TwoFactorChallengeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final AuthRepository _auth = AuthRepository.instance;

  bool _loading = false;
  bool _recoveryMode = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  String get _displayName {
    final user = widget.user;
    final first = (user?['firstName'] ?? '').toString().trim();
    if (first.isNotEmpty) return first;
    final email = (user?['email'] ?? widget.email ?? '').toString().trim();
    if (email.isNotEmpty) return email;
    return 'your account';
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.error : null,
        ),
      );
  }

  Future<void> _verify() async {
    if (!_formKey.currentState!.validate() || _loading) return;
    setState(() => _loading = true);
    try {
      await _auth.verifyTwoFactorLogin(
        challengeToken: widget.challengeToken,
        code: _codeController.text,
      );
      final email = widget.email?.trim();
      final password = widget.password;
      if (email != null && email.isNotEmpty && password != null) {
        await SessionController.instance.saveRememberPrefs(
          rememberMe: widget.rememberMe,
          email: email,
          password: password,
        );
      }
      final destination = await AppRouter.resolveDestination();
      if (!mounted) return;
      AppRouter.pushAndClearStack(context, destination);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showMessage(e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showMessage('Something went wrong. Please try again.', isError: true);
    }
  }

  void _toggleRecoveryMode() {
    setState(() {
      _recoveryMode = !_recoveryMode;
      _codeController.clear();
    });
  }

  void _backToLogin() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    AppRouter.pushAndClearStack(context, const LoginScreen());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.shield_outlined,
                            size: 32,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Two-factor authentication',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _recoveryMode
                            ? 'Enter one of the recovery codes you saved when '
                                  'you enabled 2FA for $_displayName.'
                            : 'Enter the 6-digit code from your authenticator '
                                  'app to finish signing in as $_displayName.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 24),
                      AppTextField(
                        label: _recoveryMode ? 'Recovery code' : '6-digit code',
                        controller: _codeController,
                        hintText: _recoveryMode ? 'A1B2-C3D4' : '123456',
                        icon: _recoveryMode
                            ? Icons.key_outlined
                            : Icons.lock_clock_outlined,
                        keyboardType: _recoveryMode
                            ? TextInputType.text
                            : TextInputType.number,
                        textInputAction: TextInputAction.done,
                        onChanged: (_) {
                          if (!_recoveryMode) {
                            final digits = _codeController.text.replaceAll(
                              RegExp(r'\D'),
                              '',
                            );
                            if (digits.length > 6) {
                              _codeController.text = digits.substring(0, 6);
                              _codeController.selection =
                                  TextSelection.collapsed(offset: 6);
                            }
                          }
                        },
                        validator: (value) {
                          final code = (value ?? '').trim();
                          if (code.isEmpty) {
                            return _recoveryMode
                                ? 'Enter a recovery code'
                                : 'Enter the 6-digit code';
                          }
                          if (_recoveryMode) {
                            final stripped = code.replaceAll('-', '');
                            if (!RegExp(
                                  r'^[A-Za-z0-9]{4,12}(-[A-Za-z0-9]{4,12})*$',
                                ).hasMatch(code) ||
                                stripped.length < 6) {
                              return 'Recovery codes look like A1B2-C3D4';
                            }
                          } else if (!RegExp(r'^\d{6}$').hasMatch(code)) {
                            return 'Code must be 6 digits';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      AppPrimaryButton(
                        label: 'Verify',
                        loading: _loading,
                        onPressed: _verify,
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _loading ? null : _toggleRecoveryMode,
                        child: Text(
                          _recoveryMode
                              ? 'Use an authenticator code instead'
                              : 'Use a recovery code instead',
                        ),
                      ),
                      TextButton(
                        onPressed: _loading ? null : _backToLogin,
                        child: const Text('Back to sign in'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
