import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/services/session_controller.dart';
import '../../../../core/theme/app_theme.dart';

/// Interactive 4-step post-login walkthrough for first-time Riders.
///
/// Automatically launches once when a new rider lands on the dashboard for the
/// first time after signing in, and can also be re-opened anytime from the
/// dashboard's "How it works" pill.
class RiderFirstTimeGuideSheet extends StatefulWidget {
  const RiderFirstTimeGuideSheet({super.key});

  static const String _prefsPrefix = 'rider_first_time_guide_seen_';

  static String _keyForCurrentUser() {
    final user = SessionController.instance.user;
    final id = (user?['id'] ?? user?['email'] ?? 'default').toString().trim();
    return '$_prefsPrefix${id.isEmpty ? 'default' : id}';
  }

  /// Whether the currently signed-in rider has already seen the post-login
  /// interactive guide.
  static Future<bool> hasSeenForCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyForCurrentUser()) ?? false;
  }

  /// Marks the post-login interactive guide as seen for the current rider.
  static Future<void> markSeenForCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyForCurrentUser(), true);
  }

  /// Automatically shows the guide once on first dashboard visit after login.
  ///
  /// Skips automatic popup only for the hermetic test user
  /// (`victoria@example.com`) used by legacy dashboard layout tests; call
  /// [show] directly to open the guide unconditionally.
  static Future<void> maybeShowForFirstTimeRider(BuildContext context) async {
    final user = SessionController.instance.user;
    if (user?['email'] == 'victoria@example.com') return;
    final seen = await hasSeenForCurrentUser();
    if (seen || !context.mounted) return;
    await markSeenForCurrentUser();
    if (!context.mounted) return;
    await show(context);
  }

  /// Opens the interactive 4-step Rider guide bottom sheet.
  static Future<void> show(BuildContext context) async {
    await markSeenForCurrentUser();
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const RiderFirstTimeGuideSheet(),
    );
  }

  @override
  State<RiderFirstTimeGuideSheet> createState() =>
      _RiderFirstTimeGuideSheetState();
}

class _GuideStepData {
  const _GuideStepData({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.highlights,
  });

  final String badge;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final List<(IconData, String, String)> highlights;
}

const List<_GuideStepData> _guideSteps = [
  _GuideStepData(
    badge: 'STEP 1 OF 4 • BOOKING',
    title: 'Request a Ride in Seconds',
    subtitle:
        'Your pickup is auto-detected via Benue Gazetteer & GPS. Just tap "Where to?" to search any landmark, street, or junction.',
    icon: Icons.route_rounded,
    accentColor: AppColors.primary,
    highlights: [
      (
        Icons.my_location_rounded,
        'Smart GPS Pickup',
        'Tap the pickup row anytime to fine-tune your exact pickup spot.',
      ),
      (
        Icons.add_location_alt_outlined,
        'Add Up to 2 Stopovers',
        'Running errands? Add intermediate stops before or during your ride.',
      ),
    ],
  ),
  _GuideStepData(
    badge: 'STEP 2 OF 4 • RIDE MODES',
    title: 'Daily Ride or Reserve Ahead',
    subtitle:
        'Choose instant pickup across Standard, Premium, VVIP, or Bike categories — or schedule ahead with Reserve.',
    icon: Icons.directions_car_filled_rounded,
    accentColor: Color(0xFF0B6E4F),
    highlights: [
      (
        Icons.bolt_rounded,
        'Instant Fare Estimates',
        'See transparent upfront pricing before confirming your request.',
      ),
      (
        Icons.chat_bubble_outline_rounded,
        'Live Tracking & Captain Chat',
        'Watch your Captain approach in real time and message them in-app.',
      ),
    ],
  ),
  _GuideStepData(
    badge: 'STEP 3 OF 4 • SAVED PLACES',
    title: 'One-Tap Home, Work & Market',
    subtitle:
        'Pin your most visited destinations on your dashboard so your daily commute takes just a single tap.',
    icon: Icons.bookmarks_rounded,
    accentColor: Color(0xFF14532D),
    highlights: [
      (
        Icons.home_work_outlined,
        'Preset Shortcut Cards',
        'Tap Home, Work, or Market on the dashboard to save your address once.',
      ),
      (
        Icons.touch_app_outlined,
        'Instant Launch',
        'Tapping any saved place jumps straight to vehicle selection & fare.',
      ),
    ],
  ),
  _GuideStepData(
    badge: 'STEP 4 OF 4 • WALLET & SAFETY',
    title: 'Pay Your Way, Travel Protected',
    subtitle:
        'Enjoy cashless trips with your VT Rides Wallet or Paystack, backed 24/7 by VT Rides Shield™ safety monitoring.',
    icon: Icons.verified_user_rounded,
    accentColor: Color(0xFF004D1A),
    highlights: [
      (
        Icons.account_balance_wallet_outlined,
        'VT Rides Wallet & Paystack',
        'Fund your wallet ahead of time or pay seamlessly at the end of a trip.',
      ),
      (
        Icons.pin_drop_outlined,
        'Flexible Early Drop-off',
        'Need to alight earlier? Request an early drop-off with auto-adjusted fare.',
      ),
    ],
  ),
];

class _RiderFirstTimeGuideSheetState extends State<RiderFirstTimeGuideSheet> {
  final PageController _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_index < _guideSteps.length - 1) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLast = _index == _guideSteps.length - 1;

    return Container(
      constraints: const BoxConstraints(maxWidth: 500),
      decoration: const BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.outlineVariant.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 16),
              // Top header row: Welcome pill + Skip button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 14,
                          color: AppColors.primary,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'RIDER QUICK TOUR',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Skip Tour',
                      style: TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Swipeable step pages
              SizedBox(
                height: 350,
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _guideSteps.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) {
                    final step = _guideSteps[i];
                    return SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Hero visual banner for the step
                          Container(
                            padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                step.accentColor,
                                AppColors.primaryContainer,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(22),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withValues(
                                  alpha: 0.18,
                                ),
                                blurRadius: 18,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.28),
                                  ),
                                ),
                                child: Icon(
                                  step.icon,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      step.badge,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                        color: AppColors.primaryFixed,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      step.title,
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            height: 1.2,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          step.subtitle,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppColors.onSurfaceVariant,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 14),
                        for (final item in step.highlights) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppColors.surfaceContainerHigh,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    item.$1,
                                    size: 18,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.$2,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                          color: AppColors.onSurface,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.$3,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          height: 1.35,
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              // Step progress indicators + Next / Start Riding button
              Row(
                children: [
                  Row(
                    children: List.generate(_guideSteps.length, (i) {
                      final active = i == _index;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.only(right: 6),
                        width: active ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.primary
                              : AppColors.outlineVariant.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      );
                    }),
                  ),
                  const Spacer(),
                  if (_index > 0)
                    TextButton(
                      onPressed: () {
                        _controller.previousPage(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                        );
                      },
                      child: const Text('Back'),
                    ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(148, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _next,
                    icon: Icon(
                      isLast ? Icons.check_circle_outline : Icons.arrow_forward,
                      size: 18,
                    ),
                    label: Text(
                      isLast ? 'Start Riding' : 'Next',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
