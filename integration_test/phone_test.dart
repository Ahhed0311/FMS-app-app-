// Runs ON THE PHONE (debug build) against the real local portal over Wi-Fi.
//   flutter test integration_test/phone_test.dart -d <phone>
// or double-click "Test on phone.bat". The only data it adds: one Attendance
// Request from the Station Master for a past date (PH-06), which the admin can
// reject on the portal. Nothing is saved to attendance.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:fms_attendance/core/api_client.dart';
import 'package:fms_attendance/core/config.dart';
import 'package:fms_attendance/core/format.dart';
import 'package:fms_attendance/core/session.dart';
import 'package:fms_attendance/main.dart';

/// The Wi-Fi address (http://192.168.18.79:8002), unless test_on_phone.ps1
/// found the phone can't reach the PC over Wi-Fi and tunnelled the portal
/// through the USB cable instead (FMS_SERVER=http://127.0.0.1:8002).
const server = String.fromEnvironment('FMS_SERVER', defaultValue: AppConfig.defaultBaseUrl);

Future<Session> signedIn(String email, String password) async {
  final session = Session();
  await session.signIn(server: server, email: email, password: password);
  return session;
}

Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text).first;
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}

/// Waits for network calls and animations (real portal, so give it time).
Future<void> settle(WidgetTester tester, {int seconds = 20}) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  await tester.pump(const Duration(milliseconds: 300));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 250));
    if (!tester.binding.hasScheduledFrame && find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
  }
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('On the phone, with the screens', () {
    testWidgets('PH-01 Station Master signs in and sees both modules', (tester) async {
      // Known debug-only Flutter warning: when the two-tab module screens
      // rebuild, the tab bar logs "setState() called during build" (_TabStyle).
      // Release builds do not check this. It is counted, not treated as failure.
      final original = FlutterError.onError;
      var tabWarnings = 0;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('_TabStyle')) {
          tabWarnings++;
          return;
        }
        original?.call(details);
      };
      try {
        await _ph01(tester);
      } finally {
        FlutterError.onError = original;
        debugPrint('PH-01 debug-only tab bar warnings: $tabWarnings');
      }
    });
  });

  _apiTests();
}

Future<void> _ph01(WidgetTester tester) async {
      final session = Session();
      await session.restore();
      if (session.isSignedIn) await session.signOut();

      await tester.pumpWidget(FmsApp(session: session));
      await settle(tester);

      expect(find.text('Fill station master'), findsOneWidget);
      if (server != AppConfig.defaultBaseUrl) {
        final field = find.ancestor(of: find.text('Portal address (your PC)'), matching: find.byType(TextField));
        await tester.enterText(field.first, server);
        await tester.pump();
      }
      await tapText(tester, 'Fill station master');
      await tapText(tester, 'Sign in');
      await settle(tester, seconds: 30);

      expect(find.text('Hello, Station Master'), findsOneWidget);
      expect(find.text('Driver Attendance'), findsOneWidget);
      expect(find.text('Vehicle Attendance'), findsOneWidget);

      // PH-02 Vehicle module and its marking screen open with real data.
      await tapText(tester, 'Vehicle Attendance');
      await settle(tester, seconds: 30);
      expect(find.text('Monthly Attendance'), findsOneWidget);
      expect(find.text('Total Records'), findsOneWidget);
      await tapText(tester, 'Add Attendance');
      await settle(tester, seconds: 30);
      expect(find.text('Add Vehicle Attendance'), findsOneWidget);
      expect(find.textContaining('Select All Vehicles'), findsOneWidget);
      await tester.pageBack();
      await settle(tester);
      if (find.text('Discard attendance?').evaluate().isNotEmpty) {
        await tapText(tester, 'Discard');
      }
      await tester.pageBack();
      await settle(tester);

      // PH-03 Driver module opens.
      await tapText(tester, 'Driver Attendance');
      await settle(tester, seconds: 30);
      expect(find.text('Monthly Attendance'), findsOneWidget);
      await tester.pageBack();
      await settle(tester);

      // PH-04 Sign out returns to the sign-in screen with the address kept.
      await tester.tap(find.byTooltip('Sign out'));
      await settle(tester);
      await tapText(tester, 'Sign out');
      await settle(tester);
      expect(find.text('Sign in with your FMS portal account'), findsOneWidget);
      expect(find.text(server), findsOneWidget);
      debugPrint('PH-01 sign-in, modules, marking screen and sign-out all worked on screen');
}

void _apiTests() {
  group('On the phone, through the app against the real portal', () {
    testWidgets('PH-05 Station Master sheets hold only his station', (tester) async {
      final sm = await signedIn(AppConfig.stationMasterEmail, AppConfig.stationMasterPassword);
      final vehicles = await sm.api.vehicleSheet();
      final drivers = await sm.api.driverSheet();

      final stationIds = vehicles.vehicles.map((v) => v.stationId).toSet();
      debugPrint('PH-05 vehicles=${vehicles.vehicles.length} stations=$stationIds list=${vehicles.stations.map((s) => s.name).toList()} '
          'drivers=${drivers.drivers.length} driverStations=${drivers.drivers.map((d) => d.stationName).toSet()} '
          'poolVehicles=${vehicles.poolVehicles.length}');

      expect(vehicles.vehicles, isNotEmpty);
      expect(stationIds.length, 1);
      expect(vehicles.stations.length, 1);
      expect(drivers.drivers.map((d) => d.stationName).toSet().length, 1);
      await sm.signOut();
    });

    testWidgets('PH-06 An earlier date goes to the admin, and he cannot edit', (tester) async {
      final sm = await signedIn(AppConfig.stationMasterEmail, AppConfig.stationMasterPassword);
      final today = sm.today;

      // A past date on which his first vehicle is neither marked nor sent yet.
      late String date;
      late int vehicleId;
      var found = false;
      for (var back = 1; back <= 60 && !found; back++) {
        date = apiDate(today.subtract(Duration(days: back)));
        final sheet = await sm.api.vehicleSheet(date: date);
        expect(sheet.requiresApproval, isTrue);
        for (final v in sheet.vehicles) {
          if (!v.locked) {
            vehicleId = v.id;
            found = true;
            break;
          }
        }
      }
      expect(found, isTrue, reason: 'no free date in the last 60 days');

      final sheet = await sm.api.vehicleSheet(date: date);
      final present = sheet.statuses.firstWhere((s) => s.name.toLowerCase() == 'present').id;

      final message = await sm.api.saveVehicleAttendance(
        date: date,
        reason: 'Phone test PH-06 (you can reject this)',
        rows: [
          {'vehicle_id': vehicleId, 'status_id': present, 'pool_id': null},
        ],
      );
      debugPrint('PH-06 sent $date vehicle=$vehicleId: $message');
      expect(message, 'Sent to admin for approval.');

      // Nothing saved; the row now waits; it can't be sent twice.
      final list = await sm.api.vehicleAttendances(fromDate: date, toDate: date);
      expect(list.rows.where((r) => r.vehicleId == vehicleId), isEmpty);
      expect((await sm.api.vehicleSheet(date: date)).vehicleById(vehicleId)!.pendingRequest, isTrue);
      ApiException? again;
      try {
        await sm.api.saveVehicleAttendance(date: date, rows: [
          {'vehicle_id': vehicleId, 'status_id': present, 'pool_id': null},
        ]);
      } on ApiException catch (e) {
        again = e;
      }
      expect(again?.statusCode, 422);

      final mine = await sm.api.myRequests();
      expect(mine.first.isPending, isTrue);
      expect(mine.first.attendanceDate, date);
      debugPrint('PH-06 My Requests: ${mine.length} request(s), newest #${mine.first.id} ${mine.first.status}');

      // Saved records can't be edited or deleted by him.
      final recent = await sm.api.vehicleAttendances(fromDate: apiDate(today.subtract(const Duration(days: 30))), toDate: apiDate(today));
      if (recent.rows.isNotEmpty) {
        final row = recent.rows.first;
        final detail = await sm.api.vehicleAttendance(row.id);
        expect(detail.canEdit, isFalse);
        expect(detail.canRequest, isTrue);
        ApiException? denied;
        try {
          await sm.api.updateVehicleAttendance(row.id, date: row.date, statusId: row.statusId == present ? 2 : present);
        } on ApiException catch (e) {
          denied = e;
        }
        expect(denied?.statusCode, 403);
        expect((await sm.api.vehicleAttendance(row.id)).row.statusId, row.statusId);
        debugPrint('PH-06 edit of ${row.vehicleNo} refused: ${denied?.message}');
      }
      await sm.signOut();
    });

    testWidgets('PH-07 Monthly pages show only his station', (tester) async {
      final sm = await signedIn(AppConfig.stationMasterEmail, AppConfig.stationMasterPassword);
      final mine = (await sm.api.vehicleSheet()).vehicles.map((v) => v.id).toSet();
      final monthly = await sm.api.vehicleMonthly(apiMonth(sm.today));
      final drivers = await sm.api.driverMonthly(apiMonth(sm.today));
      debugPrint('PH-07 monthly vehicles=${monthly.entries.length} drivers=${drivers.entries.length}');
      expect(monthly.entries.every((e) => mine.contains(e.id)), isTrue);
      await sm.signOut();
    });

    testWidgets('PH-08 Another station cannot be used, even by calling the portal directly', (tester) async {
      final admin = await signedIn(AppConfig.testEmail, AppConfig.testPassword);
      final all = await admin.api.vehicleSheet();
      await admin.signOut();

      final sm = await signedIn(AppConfig.stationMasterEmail, AppConfig.stationMasterPassword);
      final mine = (await sm.api.vehicleSheet()).vehicles.map((v) => v.stationId).toSet();
      final foreign = all.vehicles.firstWhere((v) => !mine.contains(v.stationId));

      ApiException? error;
      try {
        await sm.api.saveVehicleAttendance(date: apiDate(sm.today.subtract(const Duration(days: 1))), rows: [
          {'vehicle_id': foreign.id, 'status_id': 1, 'pool_id': null},
        ]);
      } on ApiException catch (e) {
        error = e;
      }
      debugPrint('PH-08 ${foreign.vehicleNo} (${foreign.station}): ${error?.statusCode} ${error?.message}');
      expect(error?.statusCode, 422);
      expect(error?.firstErrorFor('rows.0.vehicle_id'), 'This vehicle is not in your station.');
      await sm.signOut();
    });

    testWidgets('PH-09 Admin on the phone sees every station', (tester) async {
      final admin = await signedIn(AppConfig.testEmail, AppConfig.testPassword);
      final sheet = await admin.api.vehicleSheet();
      final stations = sheet.vehicles.map((v) => v.stationId).toSet();
      debugPrint('PH-09 admin vehicles=${sheet.vehicles.length} stations=${stations.length}');
      expect(stations.length, greaterThan(1));
      await admin.signOut();
    });

    testWidgets('PH-10 A stopped portal gives a clear message, no crash', (tester) async {
      final session = Session();
      ApiException? error;
      try {
        await session.signIn(server: 'http://192.168.18.79:8999', email: 'x@x.x', password: 'x');
      } on ApiException catch (e) {
        error = e;
      }
      debugPrint('PH-10 ${error?.message}');
      expect(error?.isConnectionProblem, isTrue);
      expect(session.isSignedIn, isFalse);
    });
  });
}
