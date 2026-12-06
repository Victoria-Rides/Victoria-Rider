import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vtrides/core/widgets/brand_header_title.dart';
import 'package:vtrides/features/auth/presentation/screens/phone_login_screen.dart';
import 'package:vtrides/features/ride/presentation/screens/rate_driver_screen.dart';
import 'package:vtrides/features/ride/presentation/screens/trip_completed_screen.dart';

void main() {
  testWidgets('Rider branded AppBar headers show VT Rides logo beside title', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PhoneLoginScreen()));
    await tester.pumpAndSettle();

    expect(find.byType(BrandHeaderTitle), findsOneWidget);
    expect(find.text('VT Rides'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: RateDriverScreen(rideId: 'VR-1', driverName: 'Tersoo'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BrandHeaderTitle), findsOneWidget);
    expect(find.text('VT Rides'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: TripCompletedScreen(
          rideId: 'VR-1',
          driverName: 'Tersoo',
          fareNgn: 1500,
          isPaymentConfirmed: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BrandHeaderTitle), findsOneWidget);
    expect(find.text('VT Rides'), findsOneWidget);
  });
}
