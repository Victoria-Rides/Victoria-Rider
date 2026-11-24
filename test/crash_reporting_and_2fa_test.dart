import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vtrides/core/network/api_client.dart';
import 'package:vtrides/core/services/crash_reporting_service.dart';
import 'package:vtrides/core/services/session_controller.dart';
import 'package:vtrides/features/auth/data/auth_repository.dart';
import 'package:vtrides/features/auth/data/two_factor_repository.dart';
import 'package:vtrides/features/auth/presentation/screens/two_factor_challenge_screen.dart';
import 'package:vtrides/features/profile/presentation/screens/delete_account_screen.dart';
import 'package:vtrides/features/profile/presentation/screens/security_screen.dart';
import 'package:vtrides/features/profile/presentation/screens/two_factor_setup_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SessionController.tokenStore = InMemoryTokenStore();
    CrashReportingService.instance.resetForTesting();
  });

  group('CrashReportingService', () {
    test('records breadcrumbs up to ring buffer limit and sanitizes tokens', () {
      final crash = CrashReportingService.instance;
      for (var i = 0; i < 45; i++) {
        crash.addBreadcrumb(
          category: 'test',
          message:
              'Step $i Bearer secret_token_123 '
              'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c',
        );
      }

      expect(crash.breadcrumbs.length, 40);
      expect(crash.breadcrumbs.first['message'], startsWith('Step 5'));
      expect(crash.breadcrumbs.last['message'], contains('Bearer [redacted]'));
      expect(crash.breadcrumbs.last['message'], contains('[jwt redacted]'));
      expect(crash.breadcrumbs.last['message'], isNot(contains('secret_token_123')));
    });

    test('posts crash payload with route metadata and optional bearer token', () async {
      await SessionController.instance.save(
        accessToken: 'rider_access_token',
        refreshToken: 'rider_refresh_token',
      );

      http.Request? captured;
      CrashReportingService.setTestClient(
        MockClient((request) async {
          captured = request;
          return http.Response(jsonEncode({'success': true}), 201);
        }),
      );

      CrashReportingService.instance.recordNavigation('/home');
      await CrashReportingService.instance.report(
        StateError('Failed with Bearer secret_abc'),
        StackTrace.fromString('#0 main (file.dart:1:1)'),
        fatal: true,
      );

      expect(captured, isNotNull);
      expect(captured!.url.path, '/api/v1/crash-reports');
      expect(captured!.headers['Authorization'], 'Bearer rider_access_token');

      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['errorMessage'], contains('Bearer [redacted]'));
      expect(body['isFatal'], isTrue);
      expect(body['breadcrumbs'], isA<List<dynamic>>());
      final metadata = body['metadata'] as Map<String, dynamic>;
      expect(metadata['app'], 'rider');
      expect(metadata['screen'], '/home');
      expect(metadata['route'], '/home');
    });
  });

  group('TwoFactorRepository & AuthRepository 2FA / Delete Account', () {
    test('status, setup, enable, disable, and regenerateRecoveryCodes map API payloads', () async {
      await SessionController.instance.save(accessToken: 'active_token');

      final requests = <http.Request>[];
      ApiClient.setTestClient(
        MockClient((request) async {
          requests.add(request);
          final path = request.url.path;
          if (path.endsWith('/auth/2fa/status')) {
            return http.Response(
              jsonEncode({
                'data': {
                  'isEnabled': true,
                  'confirmedAt': '2026-10-29T08:00:00.000Z',
                  'remainingRecoveryCodes': 8,
                },
              }),
              200,
            );
          }
          if (path.endsWith('/auth/2fa/setup')) {
            return http.Response(
              jsonEncode({
                'data': {
                  'secret': 'JBSWY3DPEHPK3PXP',
                  'otpauthUrl': 'otpauth://totp/VictoriaRides:rider@example.com?secret=JBSWY3DPEHPK3PXP',
                  'qrCode': 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
                },
              }),
              200,
            );
          }
          if (path.endsWith('/auth/2fa/enable')) {
            return http.Response(
              jsonEncode({
                'data': {
                  'isEnabled': true,
                  'recoveryCodes': ['A1B2-C3D4', 'E5F6-G7H8'],
                },
              }),
              200,
            );
          }
          if (path.endsWith('/auth/2fa/disable')) {
            return http.Response(jsonEncode({'success': true}), 200);
          }
          if (path.endsWith('/auth/2fa/recovery-codes/regenerate')) {
            return http.Response(
              jsonEncode({
                'data': {
                  'recoveryCodes': ['N1E2-W3C4', 'N5E6-W7C8'],
                },
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      final repo = TwoFactorRepository.instance;
      final status = await repo.status();
      expect(status.isEnabled, isTrue);
      expect(status.remainingRecoveryCodes, 8);
      expect(status.confirmedAt, isNotNull);

      final setup = await repo.setup();
      expect(setup.secret, 'JBSWY3DPEHPK3PXP');
      expect(setup.otpauthUrl, contains('otpauth://totp/'));
      expect(setup.qrCode, startsWith('data:image/png;base64,'));

      final enabled = await repo.enable('123456');
      expect(enabled.isEnabled, isTrue);
      expect(enabled.recoveryCodes, ['A1B2-C3D4', 'E5F6-G7H8']);

      await repo.disable(code: '654321');
      final disableBody =
          jsonDecode(requests.last.body) as Map<String, dynamic>;
      expect(disableBody['code'], '654321');

      final regenerated = await repo.regenerateRecoveryCodes('MyPass!123');
      expect(regenerated, ['N1E2-W3C4', 'N5E6-W7C8']);
    });

    test('login detects 2FA challenge and verifyTwoFactorLogin persists session without sending stale bearer token', () async {
      await SessionController.instance.save(accessToken: 'stale_token');

      http.Request? verifyRequest;
      ApiClient.setTestClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/auth/login')) {
            return http.Response(
              jsonEncode({
                'requiresTwoFactor': true,
                'challengeToken': 'chal_tok_999',
                'user': {'id': 'u1', 'firstName': 'Ada', 'email': 'ada@example.com'},
              }),
              200,
            );
          }
          if (request.url.path.endsWith('/auth/2fa/verify-login')) {
            verifyRequest = request;
            return http.Response(
              jsonEncode({
                'accessToken': 'fresh_2fa_access',
                'refreshToken': 'fresh_2fa_refresh',
                'user': {'id': 'u1', 'firstName': 'Ada', 'email': 'ada@example.com'},
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
      );

      final loginResult = await AuthRepository.instance.login(
        email: 'ada@example.com',
        password: 'Password1!',
      );
      expect(loginResult.requiresTwoFactor, isTrue);
      expect(loginResult.challengeToken, 'chal_tok_999');

      final session = await AuthRepository.instance.verifyTwoFactorLogin(
        challengeToken: loginResult.challengeToken!,
        code: '123456',
      );
      expect(verifyRequest, isNotNull);
      expect(verifyRequest!.headers.containsKey('Authorization'), isFalse);
      expect(session.accessToken, 'fresh_2fa_access');
      expect(SessionController.instance.accessToken, 'fresh_2fa_access');
    });

    test('deleteAccount sends DELETE /users/me with reason & feedback and clears session', () async {
      await SessionController.instance.save(
        accessToken: 'valid_token',
        refreshToken: 'valid_refresh',
      );

      http.Request? deleteReq;
      ApiClient.setTestClient(
        MockClient((request) async {
          deleteReq = request;
          return http.Response(jsonEncode({'success': true}), 200);
        }),
      );

      await AuthRepository.instance.deleteAccount(
        reason: 'Privacy or security concerns',
        feedback: 'Testing account deletion',
      );

      expect(deleteReq, isNotNull);
      expect(deleteReq!.method, 'DELETE');
      expect(deleteReq!.url.path, '/api/v1/users/me');
      final body = jsonDecode(deleteReq!.body) as Map<String, dynamic>;
      expect(body['reason'], 'Privacy or security concerns');
      expect(body['feedback'], 'Testing account deletion');
      expect(SessionController.instance.hasSession, isFalse);
    });
  });

  group('2FA & Delete Account Screens', () {
    testWidgets('TwoFactorChallengeScreen validates 6-digit code and toggles recovery code mode', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: TwoFactorChallengeScreen(
            challengeToken: 'chal_123',
            email: 'rider@example.com',
          ),
        ),
      );

      expect(find.text('Two-factor authentication'), findsOneWidget);
      expect(find.textContaining('rider@example.com'), findsOneWidget);

      await tester.tap(find.text('Verify'));
      await tester.pump();
      expect(find.text('Enter the 6-digit code'), findsOneWidget);

      await tester.tap(find.text('Use a recovery code instead'));
      await tester.pump();
      expect(find.text('Use an authenticator code instead'), findsOneWidget);
      expect(find.text('A1B2-C3D4'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'bad');
      await tester.tap(find.text('Verify'));
      await tester.pump();
      expect(find.text('Recovery codes look like A1B2-C3D4'), findsOneWidget);
    });

    testWidgets('TwoFactorSetupScreen displays secret and transitions to recovery codes on enable', (tester) async {
      ApiClient.setTestClient(
        MockClient((request) async {
          return http.Response(
            jsonEncode({
              'recoveryCodes': ['CODE-1111', 'CODE-2222'],
            }),
            200,
          );
        }),
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: TwoFactorSetupScreen(
            setup: TwoFactorSetup(
              secret: 'JBSWY3DPEHPK3PXP',
              otpauthUrl: 'otpauth://totp/Test?secret=JBSWY3DPEHPK3PXP',
            ),
          ),
        ),
      );

      expect(find.text('JBSWY3DPEHPK3PXP'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), '123456');
      await tester.tap(find.text('Verify & enable'));
      await tester.pumpAndSettle();

      expect(find.text('Two-factor authentication enabled'), findsOneWidget);
      expect(find.textContaining('CODE-1111'), findsOneWidget);
    });

    testWidgets('SecurityScreen loads 2FA status and shows Enable 2FA when disabled', (tester) async {
      ApiClient.setTestClient(
        MockClient((request) async {
          return http.Response(
            jsonEncode({'isEnabled': false, 'remainingRecoveryCodes': 0}),
            200,
          );
        }),
      );

      await tester.pumpWidget(const MaterialApp(home: SecurityScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Two-factor authentication'), findsOneWidget);
      expect(find.text('Enable 2FA'), findsOneWidget);
    });

    testWidgets('DeleteAccountScreen requires reason before deleting', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: DeleteAccountScreen()));

      await tester.tap(find.text('Delete my account'));
      await tester.pump();

      expect(find.text('Please select a reason'), findsOneWidget);
    });
  });
}

