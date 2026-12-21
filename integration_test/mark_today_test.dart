// Marks TODAY's attendance from the phone, through the app's own screens, as
// the Station Master: the first 3 unmarked vehicles and the first 3 unmarked
// drivers of his station, all Present. These records are kept (not deleted),
// so they can be checked on the portal.
//   flutter test integration_test/mark_today_test.dart -d <phone>

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:fms_attendance/core/config.dart';
import 'package:fms_attendance/core/format.dart';
import 'package:fms_attendance/core/session.dart';
import 'package:fms_attendance/main.dart';

const howMany = 3;

Future<void> settle(WidgetTester tester, {int seconds = 30}) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  await tester.pump(const Duration(milliseconds: 300));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 250));
    if (!tester.binding.hasScheduledFrame && find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
  }
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> tap(WidgetTester tester, Finder finder, {bool scroll = true}) async {
  if (scroll) await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(finder);
  await settle(tester);
}

/// On an "Add ... Attendance" screen: tap Present on the first [count] unmarked rows, then Save.
Future<int> markPresentAndSave(WidgetTester tester, int count) async {
  final chips = find.widgetWithText(ChoiceChip, 'Present');
  final available = chips.evaluate().length;
  final n = available < count ? available : count;
  for (var i = 0; i < n; i++) {
    await tap(tester, chips.at(i));
  }
  if (n == 0) return 0;
  await tap(tester, find.widgetWithText(FilledButton, 'Save'), scroll: false);
  await tap(tester, find.text('Save').last, scroll: false); // confirm dialog
  await settle(tester, seconds: 40);
  return n;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Mark today from the phone as Station Master', (tester) async {
    // Known debug-only tab bar warning (see phone_test.dart PH-01).
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('_TabStyle')) return;
      original?.call(details);
    };
    try {
      final session = Session();
      await session.restore();
      if (session.isSignedIn) await session.signOut();

      await tester.pumpWidget(FmsApp(session: session));
      await settle(tester);
      await tap(tester, find.text('Fill station master'));
      await tap(tester, find.text('Sign in'));
      expect(find.text('Hello, Station Master'), findsOneWidget);

      final today = apiDate(session.today);

      // Vehicles
      await tap(tester, find.text('Vehicle Attendance'), scroll: false);
      await tap(tester, find.text('Add Attendance'), scroll: false);
      expect(find.text('Add Vehicle Attendance'), findsOneWidget);
      final vehiclesMarked = await markPresentAndSave(tester, howMany);
      debugPrint('MARK vehicles tapped Present and saved: $vehiclesMarked');
      await tester.pageBack();
      await settle(tester);

      // Drivers
      await tap(tester, find.text('Driver Attendance'), scroll: false);
      await tap(tester, find.text('Add Attendance'), scroll: false);
      expect(find.text('Add Driver Attendance'), findsOneWidget);
      final driversMarked = await markPresentAndSave(tester, howMany);
      debugPrint('MARK drivers tapped Present and saved: $driversMarked');
      await tester.pageBack();
      await settle(tester);

      // What the portal now holds for today, through the app.
      final vehicles = await session.api.vehicleAttendances(fromDate: today, toDate: today);
      final drivers = await session.api.driverAttendances(fromDate: today, toDate: today);
      debugPrint('MARK date=$today');
      for (final r in vehicles.rows) {
        debugPrint('MARK vehicle ${r.vehicleNo} | ${r.station} | ${r.statusName} | record ${r.id}');
      }
      for (final r in drivers.rows) {
        debugPrint('MARK driver ${r.driverName} | ${r.station} | ${r.statusName} | record ${r.id}');
      }
      expect(vehicles.rows.length, greaterThanOrEqualTo(vehiclesMarked));
      expect(drivers.rows.length, greaterThanOrEqualTo(driversMarked));
    } finally {
      FlutterError.onError = original;
    }
  });
}
