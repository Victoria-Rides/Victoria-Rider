import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/gazetteer_sync_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_back_button.dart';
import '../../../rider/presentation/widgets/rider_scaffold.dart';

/// Legal hub for rider app — Privacy Policy, Terms, and Map & Place Data Attribution.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RiderScaffold(
      currentIndex: 3,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  AppBackButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Legal',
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
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.gavel_outlined,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Legal documents will be supplied. Sections below are ready.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _LegalTile(
                    icon: Icons.privacy_tip_outlined,
                    title: 'Privacy Policy',
                    subtitle: 'How we collect and protect your data',
                    onTap: () => _open(context, 'Privacy Policy'),
                  ),
                  _LegalTile(
                    icon: Icons.description_outlined,
                    title: 'Terms & Conditions',
                    subtitle: AppConstants.termsSubtitle,
                    onTap: () => _open(context, 'Terms & Conditions'),
                  ),
                  _LegalTile(
                    icon: Icons.receipt_long_outlined,
                    title: 'Rider Terms',
                    subtitle: 'Rights and responsibilities as a rider',
                    onTap: () => _open(context, 'Rider Terms'),
                  ),
                  _LegalTile(
                    icon: Icons.security_outlined,
                    title: 'Safety & Community Guidelines',
                    subtitle: 'Safe and respectful rides',
                    onTap: () => _open(context, 'Community Guidelines'),
                  ),
                  _LegalTile(
                    icon: Icons.cookie_outlined,
                    title: 'Cookie Policy',
                    onTap: () => _open(context, 'Cookie Policy'),
                  ),
                  _LegalTile(
                    icon: Icons.local_shipping_outlined,
                    title: 'Package Delivery Terms of Use',
                    subtitle: 'Terms governing package delivery shipments',
                    onTap: () => _open(context, 'Package Delivery Terms'),
                  ),
                  _LegalTile(
                    icon: Icons.copyright_outlined,
                    title: 'Intellectual Property & Copyright Policy',
                    subtitle: 'Ownership of content and intellectual property',
                    onTap: () => _open(context, 'Intellectual Property & Copyright Policy'),
                  ),
                  _LegalTile(
                    icon: Icons.local_offer_outlined,
                    title: 'Promotions, Discounts & Referral Program Terms',
                    subtitle: 'Rules for promos, discounts and referrals',
                    onTap: () => _open(context, 'Promotions, Discounts & Referral Program Terms'),
                  ),
                  _LegalTile(
                    icon: Icons.accessibility_outlined,
                    title: 'Accessibility Policy',
                    subtitle: 'Accessibility commitments and accommodations',
                    onTap: () => _open(context, 'Accessibility Policy'),
                  ),
                  _LegalTile(
                    icon: Icons.map_outlined,
                    title: 'Map & Place Data Attribution',
                    subtitle:
                        'Data source licenses & attribution (GeoNames, Overture, Wikidata)',
                    onTap: () => _openAttribution(context),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Last updated: —  Final copy will replace placeholders. Contact support@victoriarides.com',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _open(BuildContext context, String title) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => _LegalDetail(title: title)),
    );
  }

  void _openAttribution(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const _GazetteerAttributionDetail(),
      ),
    );
  }
}

class _GazetteerAttributionDetail extends StatefulWidget {
  const _GazetteerAttributionDetail();

  @override
  State<_GazetteerAttributionDetail> createState() =>
      _GazetteerAttributionDetailState();
}

class _GazetteerAttributionDetailState
    extends State<_GazetteerAttributionDetail> {
  late final Future<List<GazetteerAttributionSource>> _future =
      GazetteerSyncService.instance.fetchAttribution();

  Future<void> _launch(String url) async {
    if (url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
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
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  AppBackButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Map & Place Data Attribution',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<GazetteerAttributionSource>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final sources = snapshot.data ?? const [];
                  if (sources.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Place data is provided by Victoria Rides Curated Gazetteer, GeoNames (CC BY 4.0), Wikidata (CC0 1.0), and Overture Maps Foundation (CDLA Permissive 2.0).',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: sources.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final src = sources[index];
                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.outlineVariant),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    src.name.toUpperCase(),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (src.license.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryContainer,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      src.license,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: AppColors.onPrimaryContainer,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                              ],
                            ),
                            if (src.attribution.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                src.attribution,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                  height: 1.4,
                                ),
                              ),
                            ],
                            if (src.note != null && src.note!.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                src.note!,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                            if (src.url.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              InkWell(
                                onTap: () => _launch(src.url),
                                child: Text(
                                  src.url,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: AppColors.primary,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegalDetail extends StatelessWidget {
  const _LegalDetail({required this.title});
  final String title;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RiderScaffold(
      currentIndex: 3,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  AppBackButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.description_outlined,
                      size: 48,
                      color: AppColors.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppConstants.legalPlaceholder,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.outlineVariant),
                      ),
                      child: Text(
                        'Placeholder • Final legal copy will replace this.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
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

class _LegalTile extends StatelessWidget {
  const _LegalTile({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.primaryContainer,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppColors.onPrimaryContainer, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: subtitle != null
            ? Text(
                subtitle!,
                style: const TextStyle(
                  color: AppColors.onSurfaceVariant,
                  fontSize: 12,
                ),
              )
            : null,
        trailing: const Icon(
          Icons.chevron_right,
          size: 18,
          color: AppColors.outline,
        ),
        onTap: onTap,
      ),
    );
  }
}
