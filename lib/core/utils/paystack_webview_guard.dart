import 'package:webview_flutter/webview_flutter.dart';

/// Security guard for the embedded in-app Paystack checkout WebView.
///
/// Keeps checkout cleanly inside the app while preventing:
/// - plaintext (`http://`) or local-scheme (`file://`, `javascript:`, `intent://`)
///   navigations inside the WebView,
/// - spoofing `authorization_url` to non-Paystack origins, and
/// - premature completion signals from third-party 3D-Secure bank pages.
abstract final class PaystackWebViewGuard {
  static bool isPaystackHost(String host) {
    final h = host.toLowerCase();
    return h == 'paystack.com' ||
        h.endsWith('.paystack.com') ||
        h == 'paystack.co' ||
        h.endsWith('.paystack.co');
  }

  static bool isTrustedCallbackHost(String host) {
    final h = host.toLowerCase();
    return isPaystackHost(h) ||
        h == 'victoriatravels.com.ng' ||
        h.endsWith('.victoriatravels.com.ng') ||
        h == 'historical-irma-easyclickictltd-90ebad9c.koyeb.app';
  }

  /// Validates the initial Paystack checkout URL before loading it inside
  /// the in-app WebView. Requires `https://` and a Paystack host.
  static Uri? parseCheckoutUri(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null) return null;
    if (uri.scheme.toLowerCase() != 'https') return null;
    if (!isPaystackHost(uri.host)) return null;
    return uri;
  }

  static bool isTrustedOriginUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.isEmpty) return false;
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || uri.scheme.toLowerCase() != 'https') return false;
    return isTrustedCallbackHost(uri.host);
  }

  static bool isCancelUrl(String rawUrl) {
    final url = rawUrl.toLowerCase();
    return url.contains('cancelurl.com') ||
        url.contains('paystack.co/close') ||
        url.contains('cancel_action');
  }

  /// Returns true when navigation indicates Paystack checkout has completed.
  static bool isSuccessRedirect(NavigationRequest request) {
    final uri = Uri.tryParse(request.url);
    final url = request.url.toLowerCase();
    if (url.contains('standard.paystack.co/close') ||
        url.contains('payment-success') ||
        url.contains('standard/redirect')) {
      return true;
    }
    final isTrusted = uri != null && isTrustedCallbackHost(uri.host);
    if (!request.isMainFrame && !isTrusted) {
      return false;
    }
    return (isTrusted && uri.path.toLowerCase().contains('callback')) ||
        url.contains('trxref=') ||
        url.contains('reference=') ||
        url.contains('status=success');
  }

  /// Allows HTTPS checkout & 3D-Secure bank pages inside the in-app WebView
  /// (plus `about:blank` subframes) while blocking insecure schemes.
  static bool shouldAllowInAppNavigation(NavigationRequest request) {
    final lower = request.url.trim().toLowerCase();
    if (!request.isMainFrame && lower == 'about:blank') {
      return true;
    }
    final uri = Uri.tryParse(request.url);
    return uri != null && uri.scheme.toLowerCase() == 'https';
  }
}
