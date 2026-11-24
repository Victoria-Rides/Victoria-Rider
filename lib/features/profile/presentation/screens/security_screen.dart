import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_back_button.dart';
import '../../../../core/widgets/app_primary_button.dart';
import '../../../auth/data/two_factor_repository.dart';
import '../../../rider/presentation/widgets/rider_scaffold.dart';
import 'two_factor_setup_screen.dart';

/// Privacy & security settings — currently TOTP two-factor authentication.
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  final TwoFactorRepository _repo = TwoFactorRepository.instance;

  TwoFactorStatus? _status;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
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

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final status = await _repo.status();
      if (!mounted) return;
      setState(() {
        _status = status;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load your security settings.';
      });
    }
  }

  Future<void> _enable() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final setup = await _repo.setup();
      if (!mounted) return;
      setState(() => _busy = false);
      final enabled = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => TwoFactorSetupScreen(setup: setup),
        ),
      );
      if (enabled == true) {
        await _load();
        if (!mounted) return;
        _showMessage('Two-factor authentication is now on');
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage(e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage(
        'Could not start 2FA setup. Please try again.',
        isError: true,
      );
    }
  }

  Future<void> _disable() async {
    if (_busy) return;
    final secret = await _askSecret(
      title: 'Turn off two-factor authentication',
      hint: 'Password or 6-digit code',
    );
    if (secret == null || secret.isEmpty) return;
    setState(() => _busy = true);
    try {
      final isCode = RegExp(r'^\d{6}$').hasMatch(secret);
      await _repo.disable(
        code: isCode ? secret : null,
        password: isCode ? null : secret,
      );
      await _load();
      if (!mounted) return;
      _showMessage('Two-factor authentication disabled');
    } on ApiException catch (e) {
      if (!mounted) return;
      _showMessage(e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      _showMessage('Could not disable 2FA. Please try again.', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _regenerateRecoveryCodes() async {
    if (_busy) return;
    final password = await _askSecret(
      title: 'Regenerate recovery codes',
      hint: 'Account password',
      obscure: true,
    );
    if (password == null || password.isEmpty) return;
    setState(() => _busy = true);
    try {
      final codes = await _repo.regenerateRecoveryCodes(password);
      if (!mounted) return;
      await showRecoveryCodesDialog(
        context,
        codes,
        title: 'New recovery codes',
      );
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      _showMessage(e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      _showMessage('Could not regenerate recovery codes.', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askSecret({
    required String title,
    required String hint,
    bool obscure = false,
  }) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          obscureText: obscure,
          decoration: InputDecoration(hintText: hint),
          onSubmitted: (text) {
            final trimmed = text.trim();
            if (trimmed.isNotEmpty) Navigator.of(ctx).pop(trimmed);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final trimmed = controller.text.trim();
              if (trimmed.isNotEmpty) Navigator.of(ctx).pop(trimmed);
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    controller.dispose();
    return value;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RiderScaffold(
      currentIndex: 3,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
              child: Row(
                children: [
                  AppBackButton(
                    onPressed: () {
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Security',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_error != null)
                    _errorCard(theme)
                  else
                    _statusCard(theme),
                  const SizedBox(height: 24),
                  _infoCard(theme),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorCard(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _error!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.onErrorContainer,
            ),
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: _load, child: const Text('Retry')),
        ],
      ),
    );
  }

  Widget _statusCard(ThemeData theme) {
    final status = _status;
    final enabled = status?.isEnabled ?? false;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  enabled
                      ? Icons.verified_user_outlined
                      : Icons.shield_outlined,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Two-factor authentication',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      enabled ? 'On — your account is protected' : 'Off',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: enabled
                            ? AppColors.primary
                            : AppColors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            enabled
                ? 'Each sign-in requires a 6-digit code from your authenticator '
                      'app.'
                : 'Add a second step to every sign-in. Even if someone learns '
                      'your password, they cannot get in without your '
                      'authenticator app.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          if (enabled) ...[
            const SizedBox(height: 16),
            if (status?.confirmedAt != null)
              Text(
                'Enabled ${_formatDate(status!.confirmedAt!)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 4),
            Text(
              'Recovery codes remaining: '
              '${status?.remainingRecoveryCodes ?? 0}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 20),
          if (enabled) ...[
            OutlinedButton.icon(
              onPressed: _busy ? null : _regenerateRecoveryCodes,
              icon: const Icon(Icons.refresh),
              label: const Text('Regenerate recovery codes'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy ? null : _disable,
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Turn off 2FA'),
            ),
          ] else
            AppPrimaryButton(
              label: 'Enable 2FA',
              icon: Icons.shield_outlined,
              loading: _busy,
              onPressed: _enable,
            ),
        ],
      ),
    );
  }

  Widget _infoCard(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline,
            size: 20,
            color: AppColors.onSurfaceVariant,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'You will need an authenticator app such as Google '
              'Authenticator, 1Password or Authy. Recovery codes are shown '
              'once — keep them somewhere safe.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _formatDate(DateTime date) {
    final local = date.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }
}
