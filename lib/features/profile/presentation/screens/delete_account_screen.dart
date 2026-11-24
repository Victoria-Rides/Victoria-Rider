import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_back_button.dart';
import '../../../../core/widgets/app_primary_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/presentation/screens/login_screen.dart';
import '../../../rider/presentation/widgets/rider_scaffold.dart';

/// Account deletion with the backend-required reason and optional feedback.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  static const String _otherReason = 'Other';
  static const List<String> _reasons = [
    'I no longer use Victoria Rides',
    'Found an alternative ride app',
    'Fares are too high',
    'Privacy or security concerns',
    'Poor experience with the app',
    _otherReason,
  ];

  final _formKey = GlobalKey<FormState>();
  final _customReasonController = TextEditingController();
  final _feedbackController = TextEditingController();

  String? _selectedReason;
  bool _loading = false;

  @override
  void dispose() {
    _customReasonController.dispose();
    _feedbackController.dispose();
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

  String? get _effectiveReason {
    if (_selectedReason == _otherReason) {
      return _customReasonController.text.trim();
    }
    return _selectedReason;
  }

  Future<void> _confirmAndDelete() async {
    if (!_formKey.currentState!.validate() || _loading) return;
    final reason = _effectiveReason;
    if (reason == null || reason.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete account permanently?'),
        content: Text(
          '${AppConstants.deleteAccountMessage}\n\nReason: $reason',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _loading = true);
    try {
      await AuthRepository.instance.deleteAccount(
        reason: reason,
        feedback: _feedbackController.text,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => PopScope(
          canPop: false,
          child: AlertDialog(
            title: const Text('Account deleted'),
            content: const Text(
              'Your account and all related data have been permanently '
              'deleted.',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Done'),
              ),
            ],
          ),
        ),
      );
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showMessage(e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showMessage(
        'Could not delete your account. Please try again.',
        isError: true,
      );
    }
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
                    'Delete Account',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.error,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.warning_amber_rounded,
                            color: AppColors.onErrorContainer,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              AppConstants.deleteAccountMessage,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppColors.onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Why are you leaving?',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'This is required so we can improve Victoria Rides.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedReason,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Reason',
                        border: OutlineInputBorder(),
                      ),
                      items: _reasons
                          .map(
                            (reason) => DropdownMenuItem<String>(
                              value: reason,
                              child: Text(reason),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: _loading
                          ? null
                          : (value) {
                              setState(() => _selectedReason = value);
                            },
                      validator: (value) => value == null || value.isEmpty
                          ? 'Please select a reason'
                          : null,
                    ),
                    if (_selectedReason == _otherReason) ...[
                      const SizedBox(height: 16),
                      AppTextField(
                        label: 'Your reason',
                        controller: _customReasonController,
                        hintText: 'Tell us why you are leaving',
                        icon: Icons.edit_outlined,
                        textInputAction: TextInputAction.next,
                        validator: (value) {
                          if (_selectedReason != _otherReason) return null;
                          if ((value ?? '').trim().isEmpty) {
                            return 'Please tell us your reason';
                          }
                          return null;
                        },
                      ),
                    ],
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _feedbackController,
                      enabled: !_loading,
                      maxLines: 4,
                      maxLength: 500,
                      decoration: const InputDecoration(
                        labelText: 'Additional feedback (optional)',
                        hintText: 'Anything else you would like us to know?',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    AppPrimaryButton(
                      label: 'Delete my account',
                      icon: Icons.delete_outline,
                      loading: _loading,
                      onPressed: _confirmAndDelete,
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _loading
                          ? null
                          : () => Navigator.of(context).maybePop(),
                      child: const Text('Keep my account'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
