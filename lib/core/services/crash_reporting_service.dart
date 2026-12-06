import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import '../config/api_config.dart';
import 'session_controller.dart';

/// Lightweight in-house crash reporter.
///
/// Captures uncaught Flutter and platform errors, keeps a short ring buffer of
/// breadcrumbs (navigation + network activity), and posts them to
/// `POST /api/v1/crash-reports`. Authentication is optional: the bearer token
/// is attached when a session exists so the backend can associate the report
/// with the rider, but anonymous crashes are accepted too.
class CrashReportingService {
  CrashReportingService._();

  static final CrashReportingService instance = CrashReportingService._();

  static const int _maxBreadcrumbs = 40;
  static const Duration _sendTimeout = Duration(seconds: 12);

  final List<Map<String, dynamic>> _breadcrumbs = [];
  http.Client _http = http.Client();
  bool _initialized = false;
  bool _sending = false;
  String? _currentRoute;
  PackageInfo? _packageInfo;

  /// Overridable in tests to intercept crash report POSTs.
  @visibleForTesting
  static void setTestClient(http.Client client) {
    instance._http = client;
  }

  /// Read-only snapshot of recorded breadcrumbs for tests.
  @visibleForTesting
  List<Map<String, dynamic>> get breadcrumbs => List.unmodifiable(_breadcrumbs);

  /// Current screen/route name tracked for crash metadata.
  @visibleForTesting
  String? get currentRoute => _currentRoute;

  /// Resets recorded breadcrumbs and route state between tests.
  @visibleForTesting
  void resetForTesting() {
    _breadcrumbs.clear();
    _currentRoute = null;
    _sending = false;
  }

  /// Installs the global error hooks. Safe to call more than once.
  void init() {
    if (_initialized) return;
    _initialized = true;

    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      if (details.silent) return;
      unawaited(
        report(
          details.exception,
          details.stack,
          type: details.exception.runtimeType.toString(),
          fatal: true,
          message: details.exceptionAsString(),
        ),
      );
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      unawaited(report(error, stack, fatal: true));
      return true;
    };

    unawaited(_loadPackageInfo());
  }

  Future<void> _loadPackageInfo() async {
    try {
      _packageInfo = await PackageInfo.fromPlatform();
    } catch (_) {
      // Unsupported platform or plugin unavailable (tests).
    }
  }

  /// Adds a breadcrumb to the next crash report.
  void addBreadcrumb({required String category, required String message}) {
    _breadcrumbs.add({
      'timestamp': DateTime.now().toUtc().toIso8601String(),
      'category': category,
      'message': _sanitize(message),
    });
    if (_breadcrumbs.length > _maxBreadcrumbs) {
      _breadcrumbs.removeAt(0);
    }
  }

  /// Records the route currently on screen and adds a navigation breadcrumb.
  void recordNavigation(String route) {
    _currentRoute = route;
    addBreadcrumb(category: 'navigation', message: 'Navigated to $route');
  }

  /// Sends a crash report. Never throws — reporting must not crash the app.
  Future<void> report(
    Object error,
    StackTrace? stack, {
    String? type,
    String? message,
    bool fatal = false,
    Map<String, dynamic>? metadata,
  }) async {
    if (_sending) return;
    _sending = true;
    try {
      if (_packageInfo == null) {
        await _loadPackageInfo();
      }
      final payload = <String, dynamic>{
        'errorMessage': _sanitize(message ?? error.toString()),
        'errorType': type ?? error.runtimeType.toString(),
        if (stack != null) 'stackTrace': _sanitize(stack.toString()),
        'platform': Platform.operatingSystem,
        if (_packageInfo != null) ...{
          if (_packageInfo!.version.isNotEmpty)
            'appVersion': _packageInfo!.version,
          if (_packageInfo!.buildNumber.isNotEmpty)
            'buildNumber': _packageInfo!.buildNumber,
        },
        'osVersion': Platform.operatingSystemVersion,
        'isFatal': fatal,
        'breadcrumbs': List<Map<String, dynamic>>.from(_breadcrumbs),
        'metadata': <String, dynamic>{
          'app': 'rider',
          if (_currentRoute != null) ...{
            'screen': _currentRoute,
            'route': _currentRoute,
          },
          ...?metadata,
        },
      };

      final token = SessionController.instance.accessToken;
      await _http
          .post(
            Uri.parse(ApiConfig.crashReports),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (token != null && token.isNotEmpty)
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(payload),
          )
          .timeout(_sendTimeout);
    } catch (e) {
      debugPrint('[CrashReporting] report failed: $e');
    } finally {
      _sending = false;
    }
  }

  /// Removes credentials, API keys, and common PII from free-form crash text.
  static String _sanitize(String input) {
    var output = input.replaceAll(
      RegExp(r'Bearer\s+[A-Za-z0-9._\-]+', caseSensitive: false),
      'Bearer [redacted]',
    );
    output = output.replaceAll(
      RegExp(r'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}'),
      '[jwt redacted]',
    );
    output = output.replaceAll(
      RegExp(r'\b[sp]k_(?:test|live)_[A-Za-z0-9]+\b'),
      '[paystack-key redacted]',
    );
    output = output.replaceAll(
      RegExp(r'pk\.eyJ[A-Za-z0-9._\-]+'),
      '[mapbox-token redacted]',
    );
    output = output.replaceAll(
      RegExp(r'\b[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}\b'),
      '[email redacted]',
    );
    output = output.replaceAll(
      RegExp(r'(?:\+234|234|0)(?:70|80|81|90|91)\d{8}\b'),
      '[phone redacted]',
    );
    const maxLength = 20000;
    if (output.length > maxLength) {
      return '${output.substring(0, maxLength)}…';
    }
    return output;
  }
}

/// Navigator observer that feeds route changes into the crash breadcrumb log.
class CrashReportingNavigatorObserver extends NavigatorObserver {
  static String _routeName(Route<dynamic>? route) {
    if (route == null) return 'unknown';
    final name = route.settings.name;
    if (name != null && name.isNotEmpty) return name;
    return route.runtimeType.toString();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    CrashReportingService.instance.recordNavigation(_routeName(route));
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    CrashReportingService.instance.recordNavigation(_routeName(previousRoute));
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    CrashReportingService.instance.recordNavigation(_routeName(newRoute));
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    CrashReportingService.instance.recordNavigation(_routeName(previousRoute));
  }
}
