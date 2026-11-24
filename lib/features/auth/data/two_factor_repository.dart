import '../../../core/config/api_config.dart';
import '../../../core/network/api_client.dart';

/// Current TOTP 2FA state for the signed-in rider.
class TwoFactorStatus {
  const TwoFactorStatus({
    required this.isEnabled,
    this.confirmedAt,
    this.remainingRecoveryCodes = 0,
  });

  final bool isEnabled;
  final DateTime? confirmedAt;
  final int remainingRecoveryCodes;
}

/// Temporary authenticator enrollment data from `POST /auth/2fa/setup`.
class TwoFactorSetup {
  const TwoFactorSetup({
    required this.secret,
    required this.otpauthUrl,
    this.qrCode,
  });

  final String secret;
  final String otpauthUrl;

  /// Base64 data URL (`data:image/png;base64,...`) when the backend
  /// returns a renderable QR image.
  final String? qrCode;
}

/// Result of `POST /auth/2fa/enable`.
class TwoFactorEnableResult {
  const TwoFactorEnableResult({
    required this.isEnabled,
    required this.recoveryCodes,
  });

  final bool isEnabled;
  final List<String> recoveryCodes;
}

/// Maps the TOTP 2FA endpoints under `/auth/2fa/*`.
class TwoFactorRepository {
  TwoFactorRepository._();

  static final TwoFactorRepository instance = TwoFactorRepository._();

  final ApiClient _api = ApiClient.instance;

  /// GET /auth/2fa/status
  Future<TwoFactorStatus> status() async {
    final data = _unwrap(await _api.get(ApiConfig.twoFactorStatus));
    final confirmedRaw = _string(data, const [
      'confirmedAt',
      'enabledAt',
      'twoFactorConfirmedAt',
    ]);
    var remaining =
        _int(data, const [
          'remainingRecoveryCodes',
          'recoveryCodesRemaining',
          'unusedRecoveryCodes',
          'remainingCodes',
        ]) ??
        0;
    final codes = data['recoveryCodes'];
    if (remaining == 0 && codes is List) remaining = codes.length;
    return TwoFactorStatus(
      isEnabled:
          _bool(data, const ['isEnabled', 'twoFactorEnabled', 'enabled']) ??
          false,
      confirmedAt: confirmedRaw == null
          ? null
          : DateTime.tryParse(confirmedRaw),
      remainingRecoveryCodes: remaining,
    );
  }

  /// POST /auth/2fa/setup — creates a temporary secret, otpauth URI and QR.
  Future<TwoFactorSetup> setup() async {
    final data = _unwrap(await _api.post(ApiConfig.twoFactorSetup));
    final secret = _string(data, const ['secret', 'base32Secret']) ?? '';
    final otpauthUrl =
        _string(data, const [
          'otpauthUrl',
          'otpauthUri',
          'otpauthURL',
          'otpauth_url',
        ]) ??
        '';
    if (secret.isEmpty && otpauthUrl.isEmpty) {
      throw ApiException('Could not start two-factor setup. Please try again.');
    }
    return TwoFactorSetup(
      secret: secret,
      otpauthUrl: otpauthUrl,
      qrCode: _string(data, const ['qrCode', 'qrCodeDataUrl', 'qrCodeUrl']),
    );
  }

  /// POST /auth/2fa/enable — verifies the first TOTP code and activates 2FA.
  Future<TwoFactorEnableResult> enable(String code) async {
    final data = _unwrap(
      await _api.post(ApiConfig.twoFactorEnable, body: {'code': code.trim()}),
    );
    return TwoFactorEnableResult(
      isEnabled:
          _bool(data, const ['isEnabled', 'enabled', 'twoFactorEnabled']) ??
          true,
      recoveryCodes: _stringList(
        data['recoveryCodes'] ?? data['backupCodes'] ?? data['codes'],
      ),
    );
  }

  /// POST /auth/2fa/disable — accepts either the account password or a
  /// current 6-digit authenticator code.
  Future<void> disable({String? password, String? code}) async {
    final body = <String, dynamic>{};
    if (code != null && code.trim().isNotEmpty) body['code'] = code.trim();
    if (password != null && password.isNotEmpty) body['password'] = password;
    if (body.isEmpty) {
      throw ApiException('Enter your password or a 6-digit code.');
    }
    await _api.post(ApiConfig.twoFactorDisable, body: body);
  }

  /// POST /auth/2fa/recovery-codes/regenerate — invalidates old codes and
  /// returns ten new ones. Requires the account password.
  Future<List<String>> regenerateRecoveryCodes(String password) async {
    final data = _unwrap(
      await _api.post(
        ApiConfig.twoFactorRegenerateRecoveryCodes,
        body: {'password': password},
      ),
    );
    return _stringList(
      data['recoveryCodes'] ?? data['backupCodes'] ?? data['codes'],
    );
  }

  static Map<String, dynamic> _unwrap(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      final data = raw['data'];
      if (data is Map<String, dynamic>) return data;
      return raw;
    }
    return const <String, dynamic>{};
  }

  static bool? _bool(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key];
      if (value is bool) return value;
      if (value is String) {
        final lower = value.toLowerCase();
        if (lower == 'true' || lower == 'enabled') return true;
        if (lower == 'false' || lower == 'disabled') return false;
      }
    }
    return null;
  }

  static String? _string(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  static int? _int(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key];
      if (value is int) return value;
      if (value is num) return value.toInt();
      if (value is String) {
        final parsed = int.tryParse(value);
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  static List<String> _stringList(dynamic raw) {
    if (raw is List) {
      return raw
          .whereType<String>()
          .map((code) => code.trim())
          .where((code) => code.isNotEmpty)
          .toList(growable: false);
    }
    return const [];
  }
}
