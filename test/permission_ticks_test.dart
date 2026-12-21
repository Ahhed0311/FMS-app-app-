import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fms_attendance/core/session.dart';
import 'package:fms_attendance/screens/vehicle/vehicle_attendance_detail_screen.dart';
import 'package:fms_attendance/screens/vehicle/vehicle_attendance_module.dart';

import 'test_support.dart';

/// The View / Add / Edit / Delete ticks from the portal decide which buttons
/// the app shows.
void main() {
  setUp(() => resetPhoneStorage());

  Map<String, bool> ticks({bool view = true, bool add = true, bool edit = true, bool delete = true}) =>
      {'view': view, 'add': add, 'edit': edit, 'delete': delete};

  Future<Session> signedIn(WidgetTester tester, FakePortal portal, Map<String, Map<String, bool>>? abilities) async {
    portal.routes['POST auth/login'] = (r) => json(loginReply(abilities: abilities));
    final session = sessionFor(portal);
    await tester.runAsync(() => session.signIn(server: 'http://pc:8002', email: 'a@b.c', password: 'x'));
    return session;
  }

  Future<void> show(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(navigatorKey: navigator, home: const Scaffold(body: Text('start'))));
    navigator.currentState!.push(MaterialPageRoute<void>(builder: (_) => screen));
    await tester.pumpAndSettle();
  }

  Map<String, Object?> detail({required bool canEdit, required bool canDelete}) => {
        'data': {
          'id': 55,
          'date': '2026-12-15',
          'status': {'id': 1, 'name': 'Present'},
          'vehicle_id': 10,
          'vehicle_no': 'JZ-1001',
          'station': 'Nazimabad',
        },
        'edit_options': {'statuses': [], 'pool_status_ids': [5, 6], 'pool_vehicles': []},
        'can_edit': canEdit,
        'can_delete': canDelete,
        'can_request': false,
        'server_date': '2026-12-17',
      };

  testWidgets('P1 the session reads the ticks, and falls back for an older portal', (tester) async {
    final session = await signedIn(tester, FakePortal({}), {
      'driver_attendances': ticks(add: false),
      'vehicle_attendances': ticks(),
    });
    expect(session.canAddDrivers, isFalse);
    expect(session.canAddVehicles, isTrue);
    expect(session.canDo('driver_attendances', 'edit'), isTrue);

    final older = await signedIn(tester, FakePortal({}), null);
    expect(older.canAddDrivers, isTrue);
  });

  testWidgets('P2 no Add Attendance button without the Add tick', (tester) async {
    final portal = FakePortal({
      'GET vehicle-attendances': (r) => json({'data': [], 'meta': {}, 'summary': {}, 'stations': []}),
    });
    final session = await signedIn(tester, portal, {'vehicle_attendances': ticks(add: false)});
    await show(tester, Scaffold(body: VehicleAttendanceListTab(session: session)));
    expect(find.text('Add Attendance'), findsNothing);
  });

  testWidgets('P3 the Add Attendance button shows with the Add tick', (tester) async {
    final portal = FakePortal({
      'GET vehicle-attendances': (r) => json({'data': [], 'meta': {}, 'summary': {}, 'stations': []}),
    });
    final session = await signedIn(tester, portal, {'vehicle_attendances': ticks()});
    await show(tester, Scaffold(body: VehicleAttendanceListTab(session: session)));
    expect(find.text('Add Attendance'), findsOneWidget);
  });

  testWidgets('P4 Edit without Delete shows only Edit', (tester) async {
    final portal = FakePortal({'GET vehicle-attendances/55': (r) => json(detail(canEdit: true, canDelete: false))});
    final session = await signedIn(tester, portal, {'vehicle_attendances': ticks(delete: false)});
    await show(tester, VehicleAttendanceDetailScreen(session: session, attendanceId: 55));
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('P5 view only shows no buttons', (tester) async {
    final portal = FakePortal({'GET vehicle-attendances/55': (r) => json(detail(canEdit: false, canDelete: false))});
    final session = await signedIn(tester, portal, {'vehicle_attendances': ticks(add: false, edit: false, delete: false)});
    await show(tester, VehicleAttendanceDetailScreen(session: session, attendanceId: 55));
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsNothing);
    expect(find.text('Request'), findsNothing);
  });
}
