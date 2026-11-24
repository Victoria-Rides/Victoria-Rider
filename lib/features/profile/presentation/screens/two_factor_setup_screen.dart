import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_back_button.dart';
import '../../../../core/widgets/app_primary_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../auth/data/two_factor_repository.dart';

/// Authenticator enrollment: shows the QR/secret, verifies the first TOTP
/// code, then hands the user ten one-time recovery codes.
class TwoFactorSetupScreen extends StatefulWidget {
  const TwoFactorSetupScreen({super.key, required this.setup});

  final TwoFactorSetup setup;

  @override
  State<TwoFactorSetupScreen> createState() => _TwoFactorSetupScreenState();
}

class _TwoFactorSetupScreenState extends State<TwoFactorSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final TwoFactorRepository _repo = TwoFactorRepository.instance;

  bool _loading = false;
  List<String>? _recoveryCodes;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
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

  Future<void> _enable() async {
    if (!_formKey.currentState!.validate() || _loading) return;
    setState(() => _loading = true);
    try {
      final result = await _repo.enable(_codeController.text);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _recoveryCodes = result.recoveryCodes;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showMessage(e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showMessage('Could not enable 2FA. Please try again.', isError: true);
    }
  }

  Future<void> _copySecret() async {
    if (widget.setup.secret.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: widget.setup.secret));
    _showMessage('Setup key copied');
  }

  Widget _buildQr() {
    final raw = widget.setup.qrCode;
    if (raw == null || raw.isEmpty) return const SizedBox.shrink();
    final comma = raw.indexOf(',');
    if (!raw.startsWith('data:image') || comma < 0) {
      return const SizedBox.shrink();
    }
    try {
      final bytes = base64Decode(raw.substring(comma + 1));
      return Image.memory(
        bytes,
        width: 200,
        height: 200,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    } catch (_) {
      return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recoveryCodes = _recoveryCodes;
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(
                  bottom: BorderSide(color: AppColors.outlineVariant),
                ),
              ),
              child: Row(
                children: [
                  AppBackButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  Text(
                    recoveryCodes == null ? 'Set up 2FA' : 'Recovery codes',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: recoveryCodes == null
                        ? _buildEnrollment(theme)
                        : _buildRecoveryCodes(theme, recoveryCodes),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEnrollment(ThemeData theme) {
    final qr = _buildQr();
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Scan with your authenticator app',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Open Google Authenticator, 1Password, Authy or any TOTP app and '
            'scan this code.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          if (qr is! SizedBox)
            Center(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.outlineVariant),
                ),
                child: qr,
              ),
            ),
          if (qr is SizedBox) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.outlineVariant),
              ),
              child: Text(
                'Use the setup key below in your authenticator app.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
          if (widget.setup.secret.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'SETUP KEY',
              style: theme.textTheme.labelMedium?.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.outlineVariant),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      widget.setup.secret,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontFamily: 'monospace',
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _copySecret,
                    tooltip: 'Copy setup key',
                    icon: const Icon(Icons.copy_outlined),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          AppTextField(
            label: '6-digit code',
            controller: _codeController,
            hintText: '123456',
            icon: Icons.lock_clock_outlined,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              final digits = _codeController.text.replaceAll(RegExp(r'\D'), '');
              if (digits.length > 6) {
                _codeController.text = digits.substring(0, 6);
                _codeController.selection = TextSelection.collapsed(offset: 6);
              }
            },
            validator: (value) {
              final code = (value ?? '').trim();
              if (!RegExp(r'^\d{6}$').hasMatch(code)) {
                return 'Enter the 6-digit code from your app';
              }
              return null;
            },
          ),
          const SizedBox(height: 20),
          AppPrimaryButton(
            label: 'Verify & enable',
            loading: _loading,
            onPressed: _enable,
          ),
        ],
      ),
    );
  }

  Widget _buildRecoveryCodes(ThemeData theme, List<String> codes) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.check_circle_outline, size: 64, color: AppColors.primary),
        const SizedBox(height: 12),
        Text(
          'Two-factor authentication enabled',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Save these one-time recovery codes somewhere safe. Each code can '
          'be used once if you lose access to your authenticator app.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        if (codes.isEmpty)
          const Text(
            'The server did not return recovery codes. Contact support if you '
            'need help recovering your account.',
            textAlign: TextAlign.center,
          )
        else ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: SelectableText(
              codes.join('\n'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontFamily: 'monospace',
                height: 1.6,
              ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: codes.join('\n')));
              _showMessage('Recovery codes copied');
            },
            icon: const Icon(Icons.copy_outlined),
            label: const Text('Copy all codes'),
          ),
        ],
        const SizedBox(height: 20),
        AppPrimaryButton(
          label: 'I have saved my codes',
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}

/// Shows a scrollable list of recovery codes with a copy-all action.
Future<void> showRecoveryCodesDialog(
  BuildContext context,
  List<String> codes, {
  String title = 'Recovery codes',
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: double.maxFinite,
        height: 320,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Store these somewhere safe. Old codes no longer work.'),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                child: SelectableText(
                  codes.join('\n'),
                  style: const TextStyle(fontFamily: 'monospace', height: 1.6),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: codes.join('\n')));
          },
          child: const Text('Copy all'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}
