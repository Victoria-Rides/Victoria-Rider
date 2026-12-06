import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'core/constants/app_constants.dart';
import 'core/services/benue_gazetteer.dart';
import 'core/services/crash_reporting_service.dart';
import 'core/services/fcm_service.dart';
import 'core/services/notification_tray_service.dart';
import 'core/services/places_storage_service.dart';
import 'core/services/rider_chat_service.dart';
import 'features/notifications/data/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kReleaseMode) {
    // Prevent internal diagnostics and third-party Flutter logs from writing
    // to device logcat/OSLog in Play Store / production builds.
    debugPrint = (String? message, {int? wrapWidth}) {};
  }
  CrashReportingService.instance.init();

  // Load the gitignored Mapbox token (see `.env.example`).
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // Missing .env is fine — the map falls back to OpenStreetMap tiles.
  }

  // Notifications → system tray. Permission is requested here once;
  // if denied we continue — in-app list still works.
  try {
    await NotificationTrayService.instance.init();
  } catch (_) {
    // Tests / unsupported platforms — ignore.
  }

  // Curated notifications — SharedPreferences backed, survives restart.
  try {
    await RiderNotificationService.instance.init();
  } catch (_) {}

  // Chat — hydrate saved threads and attach the socket listeners up-front so
  // an incoming message is never missed before a chat screen opens.
  try {
    unawaited(RiderChatService.instance.ensureStarted());
  } catch (_) {}

  // Push notifications (Firebase Cloud Messaging).
  try {
    unawaited(FcmService.instance.init());
  } catch (_) {
    // Tests / unsupported platforms — ignore.
  }

  // Warm up local Benue gazetteer and trigger background version check.
  unawaited(BenueGazetteer.load());

  await PlacesStorageService.instance.init();

  runApp(const VTRidesApp());
}

class VTRidesApp extends StatelessWidget {
  const VTRidesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appFullName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      navigatorObservers: [CrashReportingNavigatorObserver()],
      // Uniform text scale for every screen, composed with the OS
      // accessibility scale so large-font users keep their relative size.
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(0.87 * media.textScaler.scale(1.0)),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const SplashScreen(),
    );
  }
}
