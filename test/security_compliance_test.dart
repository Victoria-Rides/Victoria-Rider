import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vtrides/core/config/api_config.dart';
import 'package:vtrides/core/constants/app_constants.dart';
import 'package:vtrides/core/constants/legal_texts.dart';
import 'package:vtrides/core/services/crash_reporting_service.dart';
import 'package:vtrides/core/services/session_controller.dart';
import 'package:vtrides/core/utils/paystack_webview_guard.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:vtrides/features/auth/presentation/screens/legal_document_screen.dart';
import 'package:vtrides/features/profile/presentation/screens/legal_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SessionController.tokenStore = InMemoryTokenStore();
    CrashReportingService.instance.resetForTesting();
  });

  group('Rider Security & Play Store Compliance', () {
    test('ApiConfig does not embed a Paystack secret key in source', () {
      expect(ApiConfig.paystackSecretKey, isEmpty);
      expect(ApiConfig.paystackSecretKey.startsWith('sk_'), isFalse);
    });

    test('CrashReportingService redacts Paystack keys, Mapbox tokens, emails, and phones', () async {
      http.Request? captured;
      CrashReportingService.setTestClient(
        MockClient((request) async {
          captured = request;
          return http.Response('{"success":true}', 201);
        }),
      );

      await CrashReportingService.instance.report(
        StateError(
          'Leak sk_test_abc123def456 pk.eyJ1IjoidGVzdCJ9.abc rider@example.com +2348012345678 08164790120',
        ),
        null,
      );

      expect(captured, isNotNull);
      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      final err = body['errorMessage'] as String;
      expect(err, contains('[paystack-key redacted]'));
      expect(err, contains('[mapbox-token redacted]'));
      expect(err, contains('[email redacted]'));
      expect(err, contains('[phone redacted]'));
      expect(err, isNot(contains('sk_test_abc123def456')));
      expect(err, isNot(contains('rider@example.com')));
      expect(err, isNot(contains('+2348012345678')));
      expect(err, isNot(contains('08164790120')));
    });

    test('LegalTexts and AppConstants contain complete policies with no placeholder text', () {
      final docs = [
        AppConstants.legalPlaceholder,
        LegalTexts.termsAndConditions,
        LegalTexts.privacyPolicy,
        LegalTexts.communityGuidelines,
        LegalTexts.cookiePolicy,
        LegalTexts.packageDeliveryTerms,
        LegalTexts.intellectualProperty,
        LegalTexts.promotionsTerms,
        LegalTexts.accessibilityPolicy,
        LegalTexts.fareAndRefundPolicy,
        LegalTexts.lostAndFoundPolicy,
      ];
      for (final text in docs) {
        expect(text.trim(), isNotEmpty);
        expect(text.toLowerCase(), isNot(contains('placeholder')));
        expect(text.toLowerCase(), isNot(contains('will be supplied')));
        expect(text.toLowerCase(), isNot(contains('victoriarides.com')));
      }
      expect(LegalTexts.privacyPolicy, contains('support@victoriatravels.com.ng'));
    });

    testWidgets('LegalDocumentScreen and LegalScreen render real policy copy without placeholders',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: PrivacyPolicyScreen()),
      );
      expect(find.text('Privacy Policy'), findsWidgets);
      expect(find.textContaining('Placeholder'), findsNothing);
      expect(find.textContaining('NDPA 2023'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(home: LegalScreen()),
      );
      await tester.pump();
      expect(find.textContaining('will be supplied'), findsNothing);
      expect(find.text('Privacy Policy'), findsOneWidget);
      await tester.tap(find.text('Privacy Policy'));
      await tester.pumpAndSettle();
      expect(find.textContaining('NDPA 2023'), findsOneWidget);
    });

    test('PaystackWebViewGuard keeps HTTPS checkout & 3DS in-app while blocking spoofed/insecure schemes', () {
      expect(
        PaystackWebViewGuard.parseCheckoutUri('https://checkout.paystack.com/abc123'),
        isNotNull,
      );
      expect(
        PaystackWebViewGuard.parseCheckoutUri('http://checkout.paystack.com/abc123'),
        isNull,
      );
      expect(
        PaystackWebViewGuard.parseCheckoutUri('https://evil.example/pay'),
        isNull,
      );

      expect(
        PaystackWebViewGuard.shouldAllowInAppNavigation(
          const NavigationRequest(
            url: 'https://acs.bank.ng/3ds/challenge',
            isMainFrame: true,
          ),
        ),
        isTrue,
      );
      expect(
        PaystackWebViewGuard.shouldAllowInAppNavigation(
          const NavigationRequest(url: 'about:blank', isMainFrame: false),
        ),
        isTrue,
      );
      expect(
        PaystackWebViewGuard.shouldAllowInAppNavigation(
          const NavigationRequest(url: 'http://checkout.paystack.com', isMainFrame: true),
        ),
        isFalse,
      );
      expect(
        PaystackWebViewGuard.shouldAllowInAppNavigation(
          const NavigationRequest(url: 'javascript:alert(1)', isMainFrame: true),
        ),
        isFalse,
      );
      expect(
        PaystackWebViewGuard.shouldAllowInAppNavigation(
          const NavigationRequest(url: 'file:///etc/passwd', isMainFrame: true),
        ),
        isFalse,
      );
      expect(
        PaystackWebViewGuard.isTrustedOriginUrl('https://checkout.paystack.com/x'),
        isTrue,
      );
      expect(
        PaystackWebViewGuard.isTrustedOriginUrl('https://acs.bank.ng/3ds'),
        isFalse,
      );
    });

    test('Rider app omits background location and foreground location service declarations', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, isNot(contains('ACCESS_BACKGROUND_LOCATION')));
      expect(manifest, isNot(contains('FOREGROUND_SERVICE_LOCATION')));
      expect(manifest, contains('com.baseflow.geolocator.GeolocatorLocationService'));
      expect(manifest, contains('tools:node="remove"'));
      expect(
        File('lib/core/services/background_location_service.dart').existsSync(),
        isFalse,
      );
    });
  });
}
