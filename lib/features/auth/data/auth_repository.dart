import 'dart:async';

import '../../../../core/config/api_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/fcm_service.dart';
import '../../../../core/services/rider_socket_service.dart';
import '../../../../core/services/session_controller.dart';

/// Social identity providers supported by `/auth/social-login`.
enum SocialProvider { google, apple }

/// Result of an authentication call that yields a session.
class AuthSession {
  const AuthSession({this.accessToken, this.refreshToken, this.user});

  final String? accessToken;
  final String? refreshToken;
  final Map<String, dynamic>? user;
}

/// Result of `/auth/login` — either a full session or a 2FA challenge that
/// must be resolved with `POST /auth/2fa/verify-login`.
class LoginResult {
  const LoginResult({this.session, this.challengeToken, this.challengeUser});

  final AuthSession? session;
  final String? challengeToken;
  final Map<String, dynamic>? challengeUser;

  bool get requiresTwoFactor =>
      challengeToken != null && challengeToken!.isNotEmpty;
}

/// Result of `/auth/social-login` — the backend returns an
/// `onboardingToken` when the phone number still needs verification, or a
/// 2FA challenge when the account has two-factor authentication enabled.
class SocialLoginResult {
  const SocialLoginResult({
    this.session,
    this.onboardingToken,
    this.challengeToken,
    this.challengeUser,
  });

  final AuthSession? session;
  final String? onboardingToken;
  final String? challengeToken;
  final Map<String, dynamic>? challengeUser;

  bool get requiresTwoFactor =>
      challengeToken != null && challengeToken!.isNotEmpty;

  bool get requiresPhoneVerification =>
      !requiresTwoFactor && (session == null || session!.accessToken == null);
}

/// Authentication repository — maps the Victoria Ride API auth endpoints.
class AuthRepository {
  AuthRepository._();

  static final AuthRepository instance = AuthRepository._();

  final ApiClient _api = ApiClient.instance;

  /// POST /auth/register — creates a user account (defaults to a rider).
  Future<void> register({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    required String phone,
    String role = 'RIDER',
  }) async {
    await _api.post(
      ApiConfig.register,
      body: {
        'firstName': firstName.trim(),
        'lastName': lastName.trim(),
        'email': email.trim(),
        'password': password,
        'phone': normalizePhone(phone),
        'role': role,
      },
    );
  }

  /// POST /auth/login — exchanges credentials for tokens.
  ///
  /// When the account has 2FA enabled the backend returns a challenge token
  /// instead of a session; callers must resolve it with
  /// [verifyTwoFactorLogin]. Tokens are persisted in [SessionController]
  /// before returning.
  Future<LoginResult> login({
    required String email,
    required String password,
  }) async {
    final data = await _api.post(
      ApiConfig.login,
      body: {'email': email.trim(), 'password': password},
    );
    final payload = _unwrapMap(data);
    final challenge = _extractChallengeToken(payload);
    if (challenge != null) {
      return LoginResult(
        challengeToken: challenge,
        challengeUser: payload?['user'] is Map<String, dynamic>
            ? payload!['user'] as Map<String, dynamic>
            : null,
      );
    }
    return LoginResult(session: await _persistSession(data));
  }

  /// POST /auth/2fa/verify-login — resolves a login 2FA challenge with a
  /// 6-digit authenticator code or a one-time recovery code.
  Future<AuthSession> verifyTwoFactorLogin({
    required String challengeToken,
    required String code,
  }) async {
    final data = await _api.post(
      ApiConfig.twoFactorVerifyLogin,
      body: {'challengeToken': challengeToken, 'code': code.trim()},
    );
    return _persistSession(data);
  }

  /// DELETE /users/me — permanently deletes the account and all related data.
  ///
  /// A reason is mandatory; feedback is optional. The local session is always
  /// cleared afterwards.
  Future<void> deleteAccount({required String reason, String? feedback}) async {
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw ApiException(
        'Please select a reason before deleting your account.',
      );
    }
    final trimmedFeedback = feedback?.trim();
    await _api.delete(
      ApiConfig.deleteAccount,
      body: {
        'reason': trimmedReason,
        if (trimmedFeedback != null && trimmedFeedback.isNotEmpty)
          'feedback': trimmedFeedback,
      },
    );
    await SessionController.instance.clear();
    await SessionController.instance.saveRememberPrefs(rememberMe: false);
    RiderSocketService.instance.disconnect();
  }

  /// POST /auth/social-login — Google or Apple sign-in.
  ///
  /// [idToken] comes from the platform identity SDK. When the account's
  /// phone is not yet verified the backend responds with an
  /// `onboardingToken` instead of a full session.
  Future<SocialLoginResult> socialLogin({
    required SocialProvider provider,
    required String idToken,
  }) async {
    final data = await _api.post(
      ApiConfig.socialLogin,
      body: {
        'provider': provider == SocialProvider.google ? 'GOOGLE' : 'APPLE',
        'idToken': idToken,
      },
    );
    final payload = _unwrapMap(data);
    final challenge = _extractChallengeToken(payload);
    if (challenge != null) {
      return SocialLoginResult(
        challengeToken: challenge,
        challengeUser: payload?['user'] is Map<String, dynamic>
            ? payload!['user'] as Map<String, dynamic>
            : null,
      );
    }
    if (payload != null) {
      final onboardingToken = payload['onboardingToken'];
      final hasTokens =
          payload['token'] != null ||
          payload['accessToken'] != null ||
          (payload['tokens'] is Map &&
              (payload['tokens'] as Map)['accessToken'] != null);
      if (!hasTokens &&
          onboardingToken is String &&
          onboardingToken.isNotEmpty) {
        SessionController.instance.onboardingToken = onboardingToken;
        return SocialLoginResult(onboardingToken: onboardingToken);
      }
    }
    return SocialLoginResult(session: await _persistSession(data));
  }

  /// GET /auth/me — validates the current access token and returns the user.
  Future<Map<String, dynamic>?> me() async {
    final data = await _api.get(ApiConfig.me);
    if (data is Map<String, dynamic>) {
      final user = data['user'];
      return user is Map<String, dynamic> ? user : data;
    }
    return null;
  }

  /// POST /auth/verify-email — confirms the driver's email address with
  /// the 6-digit OTP emailed at registration.
  Future<void> verifyEmail({required String email, required String otp}) async {
    await _api.post(
      ApiConfig.verifyEmail,
      body: {'email': email.trim(), 'otp': otp},
    );
  }

  /// POST /auth/email/send-otp — emails a fresh 6-digit verification code,
  /// used when the original code expires. The backend does not expose this
  /// endpoint yet; callers surface the failure gracefully.
  Future<void> sendEmailOtp(String email) async {
    await _api.post(ApiConfig.emailSendOtp, body: {'email': email.trim()});
  }

  /// POST /auth/refresh — rotates tokens using the stored refresh token.
  Future<bool> refreshSession() async {
    final refresh = SessionController.instance.refreshToken;
    if (refresh == null || refresh.isEmpty) return false;
    try {
      final data = await _api.post(
        ApiConfig.refresh,
        body: {'refreshToken': refresh},
      );
      await _persistSession(data);
      return SessionController.instance.hasSession;
    } on ApiException {
      return false;
    }
  }

  /// POST /auth/logout — invalidates the refresh token server-side and
  /// clears local state.
  Future<void> logout() async {
    final refresh = SessionController.instance.refreshToken;
    try {
      if (refresh != null && refresh.isNotEmpty) {
        await _api.post(ApiConfig.logout, body: {'refreshToken': refresh});
      }
    } finally {
      await SessionController.instance.clear();
      // Drop the authenticated socket — it must not outlive the session.
      RiderSocketService.instance.disconnect();
    }
  }

  /// Normalizes a phone number to E.164 for the selected country code.
  ///
  /// Handles the values users actually type: spaces/dashes/parens,
  /// leading zeros (`0803...`), embedded country codes with or without
  /// a `00` prefix (`234803...`, `00234803...`) and stray `+` signs.
  /// The result is always `<countryCode><10 digits>` (no `+`), which is
  /// what the auth endpoints expect.
  static String normalizePhone(String raw, {String countryCode = '+234'}) {
    final cc = countryCode.replaceFirst(RegExp(r'^\+'), '');
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    // Strip international prefixes and duplicate country codes.
    if (digits.startsWith('00')) digits = digits.substring(2);
    while (digits.startsWith(cc)) {
      digits = digits.substring(cc.length);
    }
    // Local trunk zero(s): 0803... -> 803...
    while (digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    return '$cc$digits';
  }

  /// POST /auth/phone/send-otp — requests a phone verification OTP.
  ///
  /// Retries on transient server errors (5xx) with backoff; the endpoint
  /// has been seen to fail intermittently ("illegal length" Prisma 500s)
  /// before succeeding on immediate subsequent attempts.
  ///
  /// Returns the OTP echoed by the server. THIS IS DEV-ONLY — the backend
  /// returns `otp` in the response solely for app testing during development
  /// and must be removed/reversed in production. Do not rely on, log, or
  /// ship this value in a release build.
  ///
  // TODO(dev-only): strip this before release. In production the caller must
  // NOT receive the OTP from the API — the code should arrive only via the
  // actual SMS. Gate this return on !kReleaseMode (see otp_verification_screen)
  // and delete it once the backend stops echoing otp.
  Future<String?> sendPhoneOtp(String phone, {String? onboardingToken}) async {
    final normalized = normalizePhone(phone);
    final token = onboardingToken ?? SessionController.instance.onboardingToken;
    final data = await _postWithRetry(ApiConfig.phoneSendOtp, {
      'phone': normalized,
    }, token: token);
    if (data is Map<String, dynamic>) {
      final otp = data['otp'];
      return otp is String && otp.isNotEmpty ? otp : null;
    }
    return null;
  }

  /// POST /auth/phone/verify-otp — confirms the phone number.
  ///
  /// Uses the same normalization as [sendPhoneOtp] so both calls hit
  /// the server with an identical value.
  Future<void> verifyPhoneOtp({
    required String phone,
    required String otp,
    String? onboardingToken,
  }) async {
    final normalized = normalizePhone(phone);
    final token = onboardingToken ?? SessionController.instance.onboardingToken;
    await _postWithRetry(ApiConfig.phoneVerifyOtp, {
      'phone': normalized,
      'otp': otp,
    }, token: token);
  }

  /// POSTs [body] once, retrying up to [maxRetries] times with backoff
  /// when the server answers 5xx (transient database / Prisma errors).
  /// Client errors (4xx) surface immediately.
  Future<dynamic> _postWithRetry(
    String path,
    Map<String, dynamic> body, {
    String? token,
    int maxRetries = 3,
  }) async {
    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      try {
        return await _api.post(path, body: body, token: token);
      } on ApiException catch (e) {
        if (!e.isServerError || attempt == maxRetries) rethrow;
        await Future<void>.delayed(Duration(milliseconds: 250 * (attempt + 1)));
      }
    }
  }

  /// POST /auth/forgot-password — requests a reset OTP/link.
  Future<void> forgotPassword(String email) async {
    await _api.post(ApiConfig.forgotPassword, body: {'email': email.trim()});
  }

  /// POST /auth/reset-password — resets the password with an emailed OTP.
  Future<void> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    await _api.post(
      ApiConfig.resetPassword,
      body: {'email': email.trim(), 'otp': otp, 'newPassword': newPassword},
    );
  }

  static Map<String, dynamic>? _unwrapMap(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      final nested = raw['data'];
      if (nested is Map<String, dynamic>) return nested;
      return raw;
    }
    return null;
  }

  static String? _extractChallengeToken(Map<String, dynamic>? payload) {
    if (payload == null) return null;
    final challenge =
        payload['twoFactorChallengeToken'] ??
        payload['challengeToken'] ??
        payload['tempToken'];
    if (challenge is! String || challenge.isEmpty) return null;
    final hasSessionTokens =
        payload['token'] != null ||
        payload['accessToken'] != null ||
        (payload['tokens'] is Map &&
            (payload['tokens'] as Map)['accessToken'] != null);
    final requires2fa =
        payload['requiresTwoFactor'] == true ||
        payload['twoFactorRequired'] == true ||
        !hasSessionTokens;
    return requires2fa ? challenge : null;
  }

  /// Normalizes the different token payload shapes returned by the API
  /// (`token`, `tokens.accessToken`, `accessToken`) and persists them.
  Future<AuthSession> _persistSession(dynamic data) async {
    String? access;
    String? refresh;
    Map<String, dynamic>? user;
    final payload = _unwrapMap(data);
    if (payload != null) {
      access = payload['token'] as String?;
      final tokens = payload['tokens'];
      if (tokens is Map<String, dynamic>) {
        access ??= tokens['accessToken'] as String?;
        refresh = tokens['refreshToken'] as String?;
      }
      access ??= payload['accessToken'] as String?;
      refresh ??= payload['refreshToken'] as String?;
      user = payload['user'] is Map<String, dynamic>
          ? payload['user'] as Map<String, dynamic>
          : null;
    }
    await SessionController.instance.save(
      accessToken: access,
      refreshToken: refresh,
      user: user,
    );
    unawaited(FcmService.instance.syncToken());
    return AuthSession(accessToken: access, refreshToken: refresh, user: user);
  }
}
