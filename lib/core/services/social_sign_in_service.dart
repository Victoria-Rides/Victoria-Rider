import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../features/auth/data/auth_repository.dart';

/// Bridge between the platform identity SDKs and `/auth/social-login`.
///
/// The backend contract is already wired through
/// [AuthRepository.socialLogin]; this class only needs to hand back the
/// provider `idToken`.
class SocialSignInService {
  SocialSignInService._();

  /// Web client ID used to request an ID token the backend can verify.
  ///
  /// Obtained from `android/app/google-services.json` > `oauth_client`
  /// (client_type 3). The backend team must register this client ID for
  /// ID-token verification.
  static const String _googleWebClientId =
      '359279437178-e61hgu4ug9vu344kga3qqv50r88es5qc.apps.googleusercontent.com';

  /// Returns the OIDC id token for [provider], or null when no platform
  /// sign-in flow has been configured for it yet.
  static Future<String?> getIdToken(SocialProvider provider) async {
    switch (provider) {
      case SocialProvider.google:
        return _getGoogleIdToken();
      case SocialProvider.apple:
        debugPrint(
          'SocialSignInService: Apple native SDK not configured — '
          'add sign_in_with_apple and return its identityToken here.',
        );
        return null;
    }
  }

  static Future<String?> _getGoogleIdToken() async {
    try {
      final googleSignIn = GoogleSignIn(
        serverClientId: _googleWebClientId,
        scopes: <String>['email', 'profile'],
      );
      final account = await googleSignIn.signIn();
      if (account == null) return null;
      final authentication = await account.authentication;
      if (authentication.idToken == null || authentication.idToken!.isEmpty) {
        debugPrint('SocialSignInService: Google sign-in returned no idToken.');
        return null;
      }
      return authentication.idToken;
    } catch (error) {
      debugPrint('SocialSignInService: Google sign-in error: $error');
      return null;
    }
  }
}
