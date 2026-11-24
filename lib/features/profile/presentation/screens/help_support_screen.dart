import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_back_button.dart';
import '../../../rider/presentation/widgets/rider_scaffold.dart';

/// Regional or branch office entry returned inside `data.offices` from
/// `GET /api/v1/support` (`/api/v1/support/contact`, `/api/v1/users/support/contact`).
class SupportOfficeInfo {
  const SupportOfficeInfo({
    required this.id,
    required this.name,
    required this.email,
    required this.mobileNumber,
    required this.whatsappNumber,
    required this.location,
    required this.address,
    required this.operatingHours,
    this.isPrimary = false,
  });

  final String id;
  final String name;
  final String email;
  final String mobileNumber;
  final String whatsappNumber;
  final String location;
  final String address;
  final String operatingHours;
  final bool isPrimary;

  factory SupportOfficeInfo.fromJson(Map<String, dynamic> json) {
    return SupportOfficeInfo(
      id: (json['id'] ?? '').toString().trim(),
      name: (json['name'] ?? '').toString().trim(),
      email: (json['email'] ?? '').toString().trim(),
      mobileNumber:
          (json['mobileNumber'] ?? json['phone'] ?? '').toString().trim(),
      whatsappNumber:
          (json['whatsappNumber'] ?? json['whatsapp'] ?? '').toString().trim(),
      location: (json['location'] ?? '').toString().trim(),
      address: (json['address'] ?? '').toString().trim(),
      operatingHours:
          (json['operatingHours'] ?? json['hours'] ?? '').toString().trim(),
      isPrimary: json['isPrimary'] == true,
    );
  }
}

/// Emergency contact entry returned inside `data.emergencyContacts`.
class EmergencyContactInfo {
  const EmergencyContactInfo({
    required this.id,
    required this.name,
    required this.number,
  });

  final String id;
  final String name;
  final String number;

  factory EmergencyContactInfo.fromJson(Map<String, dynamic> json) {
    return EmergencyContactInfo(
      id: (json['id'] ?? '').toString().trim(),
      name: (json['name'] ?? '').toString().trim(),
      number: (json['number'] ?? json['phone'] ?? '').toString().trim(),
    );
  }
}

/// Structured support payload returned by `GET /api/v1/support`
/// (or `/api/v1/support/contact` / `/api/v1/users/support/contact`).
class SupportContactInfo {
  const SupportContactInfo({
    required this.supportEmail,
    required this.supportPhone,
    this.supportPhoneAlt,
    this.whatsappNumber,
    required this.physicalAddress,
    this.city,
    this.state,
    this.country,
    this.operatingHours,
    this.websiteUrl,
    this.faqUrl,
    this.offices = const [],
    this.emergencyContacts = const [],
  });

  final String supportEmail;
  final String supportPhone;
  final String? supportPhoneAlt;
  final String? whatsappNumber;
  final String physicalAddress;
  final String? city;
  final String? state;
  final String? country;
  final String? operatingHours;
  final String? websiteUrl;
  final String? faqUrl;
  final List<SupportOfficeInfo> offices;
  final List<EmergencyContactInfo> emergencyContacts;

  String get formattedLocation {
    final parts = [city, state, country]
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.join(', ');
  }

  /// Formats a raw phone number with clear spacing between digit groups:
  /// - `+2348000000000` -> `+234 800 000 0000`
  /// - `+2348164790120` -> `+234 816 479 0120`
  /// - `08164790120`    -> `0816 479 0120`
  /// - `112`            -> `112`
  static String formatPhone(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return trimmed;
    final hasPlus = trimmed.startsWith('+');
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return trimmed;

    if (digits.length <= 4) return digits;

    if (digits.startsWith('234')) {
      var rest = digits.substring(3);
      if (rest.startsWith('0') && rest.length == 11) {
        rest = rest.substring(1);
      }
      if (rest.length == 10) {
        return '+234 ${rest.substring(0, 3)} ${rest.substring(3, 6)} ${rest.substring(6)}';
      }
    }

    if (!hasPlus && digits.length == 11 && digits.startsWith('0')) {
      return '${digits.substring(0, 4)} ${digits.substring(4, 7)} ${digits.substring(7)}';
    }

    if (!hasPlus && digits.length == 10) {
      return '${digits.substring(0, 3)} ${digits.substring(3, 6)} ${digits.substring(6)}';
    }

    final buffer = StringBuffer(hasPlus ? '+' : '');
    var i = 0;
    while (i < digits.length) {
      if (i > 0) buffer.write(' ');
      final remaining = digits.length - i;
      final chunk = remaining == 4 ? 4 : (remaining < 3 ? remaining : 3);
      buffer.write(digits.substring(i, i + chunk));
      i += chunk;
    }
    return buffer.toString();
  }

  factory SupportContactInfo.fromJson(Map<String, dynamic> raw) {
    final data = raw['data'] is Map<String, dynamic>
        ? raw['data'] as Map<String, dynamic>
        : raw;

    String? nonEmpty(dynamic v) {
      if (v == null) return null;
      final s = v.toString().trim();
      return s.isEmpty ? null : s;
    }

    final rawOffices = data['offices'];
    final offices = <SupportOfficeInfo>[];
    if (rawOffices is List) {
      for (final item in rawOffices) {
        if (item is Map<String, dynamic>) {
          offices.add(SupportOfficeInfo.fromJson(item));
        }
      }
    }

    final rawEmergency = data['emergencyContacts'];
    final emergencyContacts = <EmergencyContactInfo>[];
    if (rawEmergency is List) {
      for (final item in rawEmergency) {
        if (item is Map<String, dynamic>) {
          emergencyContacts.add(EmergencyContactInfo.fromJson(item));
        }
      }
    }

    return SupportContactInfo(
      supportEmail: nonEmpty(data['supportEmail']) ?? fallback.supportEmail,
      supportPhone: nonEmpty(data['supportPhone']) ?? fallback.supportPhone,
      supportPhoneAlt: nonEmpty(data['supportPhoneAlt']),
      whatsappNumber: nonEmpty(data['whatsappNumber']),
      physicalAddress:
          nonEmpty(data['physicalAddress']) ?? fallback.physicalAddress,
      city: nonEmpty(data['city']),
      state: nonEmpty(data['state']),
      country: nonEmpty(data['country']),
      operatingHours: nonEmpty(data['operatingHours']),
      websiteUrl: nonEmpty(data['websiteUrl']),
      faqUrl: nonEmpty(data['faqUrl']),
      offices: offices,
      emergencyContacts: emergencyContacts,
    );
  }

  static const SupportContactInfo fallback = SupportContactInfo(
    supportEmail: 'support@victoriatravels.com.ng',
    supportPhone: '+2348000000000',
    supportPhoneAlt: '+2348164790120',
    whatsappNumber: '+2348164790120',
    physicalAddress:
        'Victoria Travels Head Office, Central Business District, Abuja, Nigeria',
    city: 'Abuja',
    state: 'FCT',
    country: 'Nigeria',
    operatingHours: '24/7 Customer Support',
    websiteUrl: 'https://victoriatravels.com.ng',
    offices: [
      SupportOfficeInfo(
        id: '385d54e3-281f-46cc-8ec1-3025c081259a',
        name: 'PATIENCE TYOUGH',
        email: 'makurdi@victoriatravels.com.ng',
        mobileNumber: '08164790120',
        whatsappNumber: '08164790120',
        location: 'MAKURDI',
        address: 'Makurdi Office, Benue State',
        operatingHours: 'Mon - Sun: 8:00 AM - 6:00 PM',
        isPrimary: false,
      ),
    ],
    emergencyContacts: [
      EmergencyContactInfo(
        id: 'police-112',
        name: 'Police Control Room',
        number: '112',
      ),
    ],
  );
}

/// Help & Support screen populated from `GET /api/v1/support`
/// (with fallbacks to `/api/v1/support/contact` and
/// `/api/v1/users/support/contact`).
class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key});

  static Future<SupportContactInfo> fetchSupportInfo() async {
    const endpoints = [
      ApiConfig.support,
      ApiConfig.supportContact,
      ApiConfig.usersSupportContact,
    ];
    for (final endpoint in endpoints) {
      try {
        final response = await ApiClient.instance.get(endpoint);
        if (response is Map<String, dynamic>) {
          return SupportContactInfo.fromJson(response);
        }
      } catch (_) {
        // Try next alias endpoint.
      }
    }
    return SupportContactInfo.fallback;
  }

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  SupportContactInfo _info = SupportContactInfo.fallback;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadSupportInfo();
  }

  Future<void> _loadSupportInfo() async {
    setState(() => _loading = true);
    try {
      final fetched = await HelpSupportScreen.fetchSupportInfo();
      if (!mounted) return;
      setState(() => _info = fetched);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _copyToClipboard(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$label copied to clipboard'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _openPolicy(BuildContext context, String title) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => _PolicyDetail(title: title)),
    );
  }

  Future<void> _launchEmail(String email) async {
    final uri = Uri(
      scheme: 'mailto',
      path: email,
      queryParameters: const {'subject': 'Victoria Rides Support'},
    );
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        await _copyToClipboard('Email address', email);
      }
    } catch (_) {
      await _copyToClipboard('Email address', email);
    }
  }

  Future<void> _launchPhone(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (cleaned.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: cleaned);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        await _copyToClipboard('Phone number', phone);
      }
    } catch (_) {
      await _copyToClipboard('Phone number', phone);
    }
  }

  Future<void> _launchWhatsApp(String number) async {
    var digits = number.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0') && digits.length == 11) {
      digits = '234${digits.substring(1)}';
    }
    if (digits.isEmpty) return;
    final uri = Uri.parse('https://wa.me/$digits');
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        await _copyToClipboard('WhatsApp number', number);
      }
    } catch (_) {
      await _copyToClipboard('WhatsApp number', number);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final info = _info;
    final phoneLines = [
      SupportContactInfo.formatPhone(info.supportPhone),
      if (info.supportPhoneAlt != null &&
          info.supportPhoneAlt != info.supportPhone)
        SupportContactInfo.formatPhone(info.supportPhoneAlt!),
    ];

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
                    onPressed: () {
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Help & Support',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  if (_loading)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    IconButton(
                      onPressed: _loadSupportInfo,
                      icon: const Icon(
                        Icons.refresh,
                        color: AppColors.primary,
                      ),
                      tooltip: 'Refresh support info',
                    ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadSupportInfo,
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.support_agent,
                          size: 48,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'How can we help you?',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      info.operatingHours ??
                          'Our support team is available 24/7. Contact us directly or visit an office.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    _HelpTile(
                      icon: Icons.location_on_outlined,
                      title: 'Head Office Address',
                      subtitle: info.physicalAddress,
                      onTap: () => _copyToClipboard(
                        'Office address',
                        info.physicalAddress,
                      ),
                    ),
                    _HelpTile(
                      icon: Icons.email_outlined,
                      title: 'Email Support',
                      subtitle: info.supportEmail,
                      onTap: () => _launchEmail(info.supportEmail),
                    ),
                    _HelpTile(
                      icon: Icons.call_outlined,
                      title: 'Call Us',
                      subtitle: phoneLines.join(' · '),
                      onTap: () => _launchPhone(
                        info.supportPhoneAlt ?? info.supportPhone,
                      ),
                    ),
                    if (info.whatsappNumber != null &&
                        info.whatsappNumber!.isNotEmpty)
                      _HelpTile(
                        icon: Icons.chat_bubble_outline,
                        title: 'WhatsApp Support',
                        subtitle: SupportContactInfo.formatPhone(
                          info.whatsappNumber!,
                        ),
                        onTap: () => _launchWhatsApp(info.whatsappNumber!),
                      ),
                    for (final office in info.offices)
                      _HelpTile(
                        icon: Icons.business_outlined,
                        title:
                            '${office.location} Office${office.name.isNotEmpty ? ' · ${office.name}' : ''}',
                        subtitle: [
                          if (office.address.isNotEmpty) office.address,
                          if (office.mobileNumber.isNotEmpty)
                            SupportContactInfo.formatPhone(office.mobileNumber),
                          if (office.email.isNotEmpty) office.email,
                          if (office.operatingHours.isNotEmpty)
                            office.operatingHours,
                        ].join(' • '),
                        onTap: () => office.mobileNumber.isNotEmpty
                            ? _launchPhone(office.mobileNumber)
                            : _launchEmail(office.email),
                      ),
                    for (final emergency in info.emergencyContacts)
                      _HelpTile(
                        icon: Icons.emergency_outlined,
                        title: emergency.name,
                        subtitle:
                            'Emergency: ${SupportContactInfo.formatPhone(emergency.number)}',
                        onTap: () => _launchPhone(emergency.number),
                      ),
                    _HelpTile(
                      icon: Icons.payments_outlined,
                      title: 'Fare & Refund Policy',
                      subtitle: 'Fares, cancellations and refund rules',
                      onTap: () => _openPolicy(context, 'Fare & Refund Policy'),
                    ),
                    _HelpTile(
                      icon: Icons.report_outlined,
                      title: 'Lost & Found Policy',
                      subtitle: 'How to report and recover lost items',
                      onTap: () => _openPolicy(context, 'Lost & Found Policy'),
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

class _PolicyDetail extends StatelessWidget {
  const _PolicyDetail({required this.title});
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
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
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
                      Icons.payments_outlined,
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

class _HelpTile extends StatelessWidget {
  const _HelpTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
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
        leading: Icon(icon, color: AppColors.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          subtitle,
          style: const TextStyle(
            color: AppColors.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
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
