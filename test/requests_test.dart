import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fms_attendance/core/session.dart';
import 'package:fms_attendance/models/models.dart';
import 'package:fms_attendance/screens/home_screen.dart';
import 'package:fms_attendance/screens/my_requests_screen.dart';
import 'package:fms_attendance/screens/vehicle/vehicle_attendance_detail_screen.dart';
import 'package:fms_attendance/screens/vehicle/vehicle_mark_screen.dart';

import 'test_support.dart';

/// Attendance Requests on the phone: a Station Master's earlier dates and
/// changes go to the admin, and "My Requests" shows what was decided.
void main() {
  setUp(() => resetPhoneStorage());

  const statuses = [
    {'id': 1, 'name': 'Present'},
    {'id': 2, 'name': 'Absent'},
    {'id': 5, 'name': 'Under maintanance'},
    {'id': 7, 'name': 'OFF'},
  ];

  Map<String, Object?> vehicleSheet({required bool requiresApproval}) => {
        'date': '2026-12-15',
        'server_date': '2026-12-17',
        'requires_approval': requiresApproval,
        'statuses': statuses,
        'pool_status_ids': [5, 6],
        'stations': [
          {'id': 4, 'area': 'Nazimabad'},
        ],
        'pool_vehicles': [],
        'vehicles': [
          {'id': 10, 'vehicle_no': 'JZ-1001', 'station_id': 4, 'station': 'Nazimabad', 'marked': null, 'pending_request': false},
          {'id': 11, 'vehicle_no': 'JZ-1002', 'station_id': 4, 'station': 'Nazimabad', 'marked': null, 'pending_request': true},
        ],
      };

  Map<String, Object?> vehicleDetail({required bool canEdit, bool pending = false}) => {
        'data': {
          'id': 55,
          'date': '2026-12-15',
          'status': {'id': 1, 'name': 'Present'},
          'vehicle_id': 10,
          'vehicle_no': 'JZ-1001',
          'station': 'Nazimabad',
          'shift': 'Morning',
          'make': 'Suzuki',
          'ibc_center': 'N/A',
          'pool_id': null,
          'pool_vehicle_no': null,
        },
        'edit_options': {'statuses': statuses, 'pool_status_ids': [5, 6], 'pool_vehicles': []},
        'can_edit': canEdit,
        'can_request': !canEdit,
        'pending_request': pending,
        'server_date': '2026-12-17',
      };

  Map<String, Object?> requestJson({String status = 'pending', String kind = 'new', String? note}) => {
        'id': 9,
        'type': 'vehicle',
        'kind': kind,
        'attendance_date': '2026-12-15',
        'stations': 'Nazimabad',
        'status': status,
        'requested_at': '2026-12-17T08:00:00+00:00',
        'reason': 'Forgot',
        'review_note': note,
        'reviewed_by': status == 'pending' ? null : 'Test Admin',
        'payload': kind == 'change'
            ? {
                'before': {'name': 'JZ-1001', 'station': 'Nazimabad', 'status_name': 'Present'},
                'after': {'name': 'JZ-1001', 'station': 'Nazimabad', 'status_name': 'Absent'},
              }
            : {
                'rows': [
                  {'name': 'JZ-1001', 'station': 'Nazimabad', 'status_name': 'Present'},
                  {'name': 'JZ-1002', 'station': 'Nazimabad', 'status_name': 'OFF'},
                ],
              },
      };

  Future<Session> signedIn(WidgetTester tester, FakePortal portal, {bool stationMaster = true}) async {
    portal.routes['POST auth/login'] = (r) => json(loginReply(stationMaster: stationMaster));
    final session = sessionFor(portal);
    await tester.runAsync(() => session.signIn(server: 'http://pc:8002', email: 'sm@fms.com', password: 'x'));
    return session;
  }

  /// Opens [screen] on top of an empty page, so it can pop back like in the app.
  Future<void> show(WidgetTester tester, Widget screen, {double height = 2400}) async {
    tester.view.physicalSize = Size(1080, height);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(navigatorKey: navigator, home: const Scaffold(body: Text('start'))));
    navigator.currentState!.push(MaterialPageRoute<void>(builder: (_) => screen));
    await tester.pumpAndSettle();
  }

  test('R1 a request reads the same as the portal sends it', () {
    final item = AttendanceRequestItem.fromJson(requestJson(status: 'rejected', note: 'Was in workshop'));
    expect(item.isPending, isFalse);
    expect(item.statusLabel, 'Rejected');
    expect(item.kindLabel, 'New attendance');
    expect(item.lines.map((line) => line.statusName), ['Present', 'OFF']);

    final change = AttendanceRequestItem.fromJson(requestJson(kind: 'change'));
    expect(change.isChange, isTrue);
    expect(change.before!.statusName, 'Present');
    expect(change.lines.single.statusName, 'Absent');

    final user = AppUser.fromJson({'id': 1, 'name': 'SM', 'email': 'a@b', 'is_station_master': true});
    expect(AppUser.fromJson(user.toJson()).isStationMaster, isTrue);
  });

  testWidgets('R2 a Station Master sees My Requests on the home screen', (tester) async {
    final portal = FakePortal({
      'GET attendance-requests': (r) => json({
            'data': [requestJson(), requestJson(status: 'rejected', note: 'Was in workshop')],
          }),
    });
    final session = await signedIn(tester, portal);
    await show(tester, HomeScreen(session: session));

    expect(find.text('My Requests'), findsOneWidget);
    await tester.tap(find.text('My Requests'));
    await tester.pumpAndSettle();

    expect(find.text('Waiting'), findsWidgets);
    expect(find.text('Rejected'), findsWidgets);
    expect(find.text('Admin: Was in workshop'), findsOneWidget);
  });

  testWidgets('R3 an admin does not get My Requests', (tester) async {
    final session = await signedIn(tester, FakePortal({}), stationMaster: false);
    await show(tester, HomeScreen(session: session));
    expect(find.text('My Requests'), findsNothing);
  });

  testWidgets('R4 an earlier date is sent for approval, with the reason', (tester) async {
    final portal = FakePortal({
      'GET vehicle-attendances/form-data': (r) => json(vehicleSheet(requiresApproval: true)),
      'POST vehicle-attendances': (r) => json({'message': 'Sent to admin for approval.', 'requested': true}, 202),
    });
    final session = await signedIn(tester, portal);
    // A tall screen, so both vehicles are on it.
    await show(tester, VehicleMarkScreen(session: session), height: 4800);

    expect(find.textContaining('sent to the admin for approval'), findsOneWidget);
    expect(find.text('Send for approval'), findsOneWidget);
    // The vehicle already sent is locked.
    expect(find.text('Waiting for approval'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Reason (optional)'), 'Forgot');
    final present = find.widgetWithText(ChoiceChip, 'Present').first;
    await tester.ensureVisible(present);
    await tester.pumpAndSettle();
    await tester.tap(present);
    await tester.pump();
    await tester.tap(find.text('Send for approval'));
    await tester.pumpAndSettle();
    expect(find.text('Send for approval?'), findsOneWidget);
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();

    final sent = portal.requests.lastWhere((r) => r.method == 'POST' && r.url.path.endsWith('vehicle-attendances'));
    final body = jsonDecode(sent.body) as Map<String, dynamic>;
    expect(body['reason'], 'Forgot');
    expect(body['rows'], [
      {'vehicle_id': 10, 'status_id': 1, 'pool_id': null},
    ]);
    expect(find.text('Sent to admin for approval.'), findsOneWidget);
  });

  testWidgets('R5 today is saved as usual', (tester) async {
    final portal = FakePortal({'GET vehicle-attendances/form-data': (r) => json(vehicleSheet(requiresApproval: false))});
    final session = await signedIn(tester, portal);
    await show(tester, VehicleMarkScreen(session: session));

    expect(find.text('Save'), findsOneWidget);
    expect(find.text('Send for approval'), findsNothing);
    expect(find.text('Reason (optional)'), findsNothing);
  });

  testWidgets('R6 a Station Master gets Request instead of Edit and Delete', (tester) async {
    final portal = FakePortal({
      'GET vehicle-attendances/55': (r) => json(vehicleDetail(canEdit: false)),
      'POST vehicle-attendances/55/change-request': (r) => json({'message': 'Sent to admin for approval.'}, 202),
    });
    final session = await signedIn(tester, portal);
    await show(tester, VehicleAttendanceDetailScreen(session: session, attendanceId: 55));

    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsNothing);
    await tester.tap(find.text('Request'));
    await tester.pumpAndSettle();
    expect(find.text('Request a change'), findsOneWidget);

    // A reason is needed.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Absent'));
    await tester.pump();
    await tester.tap(find.text('Send to admin'));
    await tester.pumpAndSettle();
    expect(find.text('Please give a reason for the change.'), findsOneWidget);
    expect(portal.requests.where((r) => r.method == 'POST' && r.url.path.contains('change-request')), isEmpty);

    await tester.enterText(find.widgetWithText(TextField, 'Reason'), 'He was absent');
    await tester.tap(find.text('Send to admin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();

    final sent = portal.requests.lastWhere((r) => r.url.path.endsWith('change-request'));
    expect(jsonDecode(sent.body), {'status_id': 2, 'pool_id': null, 'reason': 'He was absent'});
  });

  testWidgets('R7 a record waiting for approval cannot be sent again', (tester) async {
    final portal = FakePortal({'GET vehicle-attendances/55': (r) => json(vehicleDetail(canEdit: false, pending: true))});
    final session = await signedIn(tester, portal);
    await show(tester, VehicleAttendanceDetailScreen(session: session, attendanceId: 55));

    expect(find.text('Waiting for approval'), findsOneWidget);
    final button = tester.widget<ButtonStyleButton>(
      find.ancestor(of: find.text('Waiting for approval'), matching: find.bySubtype<ButtonStyleButton>()),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('R8 an admin still gets Edit and Delete', (tester) async {
    final portal = FakePortal({'GET vehicle-attendances/55': (r) => json(vehicleDetail(canEdit: true))});
    final session = await signedIn(tester, portal, stationMaster: false);
    await show(tester, VehicleAttendanceDetailScreen(session: session, attendanceId: 55));

    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('Request'), findsNothing);
  });

  testWidgets('R9 a request opens with every row and the admin note', (tester) async {
    await show(
      tester,
      RequestDetailScreen(item: AttendanceRequestItem.fromJson(requestJson(status: 'rejected', note: 'Was in workshop'))),
    );
    expect(find.text('Request #9'), findsOneWidget);
    expect(find.text('JZ-1001'), findsOneWidget);
    expect(find.text('JZ-1002'), findsOneWidget);
    expect(find.text('Was in workshop'), findsOneWidget);
  });
}
