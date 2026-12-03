import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vtrides/core/services/session_controller.dart';
import 'package:vtrides/core/theme/app_theme.dart';
import 'package:vtrides/features/home/presentation/widgets/rider_first_time_guide.dart';
import 'package:vtrides/features/rider/presentation/screens/rider_home_shell.dart';
import 'package:vtrides/features/rider/presentation/widgets/rider_bottom_nav.dart';
import 'package:vtrides/features/rider/presentation/widgets/rider_drawer.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SessionController.tokenStore = InMemoryTokenStore();
    SessionController.instance.user = {
      'firstName': 'Victoria',
      'lastName': 'Rider',
      'email': 'victoria@example.com',
    };
  });

  testWidgets('RiderHomeShell renders exactly ONE RiderBottomNav and populated Saved Places presets',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const RiderHomeShell(),
      ),
    );
    await tester.pumpAndSettle();

    // Verify exactly ONE RiderBottomNav is rendered on the screen
    expect(find.byType(RiderBottomNav), findsOneWidget);
    expect(find.byType(BottomNavigationBar), findsOneWidget);

    // Verify HomeScreen centered header logo (pickup pill removed) & hero elements
    final logoFinder = find.byKey(const ValueKey<String>('rider-header-logo'));
    expect(logoFinder, findsOneWidget);
    expect(find.text('Makurdi, Benue State'), findsNothing);
    final screenCenterX = tester.getCenter(find.byType(Scaffold).first).dx;
    expect(
      (tester.getCenter(logoFinder).dx - screenCenterX).abs(),
      lessThan(2.0),
    );
    expect(find.text('PICKUP LOCATION'), findsOneWidget);
    expect(find.text('Where to?'), findsOneWidget);
    expect(find.text('How it works'), findsOneWidget);
    expect(find.text('Daily Ride'), findsOneWidget);

    // Verify Saved Places section is never vacant even with 0 saved places
    expect(find.text('Saved Places'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(find.text('Set home address'), findsOneWidget);
    expect(find.text('Set office or campus'), findsOneWidget);
  });

  testWidgets('Tapping How it works opens the 4-step RiderFirstTimeGuideSheet walkthrough',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const RiderHomeShell(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('rider-how-it-works-pill')));
    await tester.pumpAndSettle();

    expect(find.byType(RiderFirstTimeGuideSheet), findsOneWidget);
    expect(find.text('RIDER QUICK TOUR'), findsOneWidget);
    expect(find.text('Request a Ride in Seconds'), findsOneWidget);

    // Step through all 4 onboarding guide steps
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Daily Ride or Reserve Ahead'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('One-Tap Home, Work & Market'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Pay Your Way, Travel Protected'), findsOneWidget);
    expect(find.text('Start Riding'), findsOneWidget);

    await tester.tap(find.text('Start Riding'));
    await tester.pumpAndSettle();
    expect(find.byType(RiderFirstTimeGuideSheet), findsNothing);
  });

  testWidgets('Tapping menu button opens the RiderDrawer',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const RiderHomeShell(),
      ),
    );
    await tester.pumpAndSettle();

    // Drawer is initially closed
    expect(find.byType(RiderDrawer), findsNothing);

    // Tap the hamburger menu button
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();

    // Drawer is now open
    expect(find.byType(RiderDrawer), findsOneWidget);
    expect(find.text('Victoria Rider'), findsOneWidget);
    expect(find.text('victoria@example.com'), findsOneWidget);
    expect(find.text('My Rides'), findsOneWidget);
    // Saved Places is below Notifications in the drawer — scroll to reveal
    await tester.drag(
      find.descendant(of: find.byType(RiderDrawer), matching: find.byType(ListView)),
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(RiderDrawer),
        matching: find.text('Saved Places'),
      ),
      findsOneWidget,
    );
    expect(find.text('Log Out'), findsOneWidget);
  });
}
