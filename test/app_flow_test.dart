import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fms_attendance/core/config.dart';
import 'package:fms_attendance/main.dart';

import 'test_support.dart';

Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String fieldText(WidgetTester tester, String label) {
  final field = find.ancestor(of: find.text(label), matching: find.byType(TextField));
  return tester.widget<TextField>(field.first).controller!.text;
}

void main() {
  setUp(() => resetPhoneStorage());

  Future<FakePortal> openApp(WidgetTester tester, FakePortal portal) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(FmsApp(session: sessionFor(portal)));
    await tester.pumpAndSettle();
    return portal;
  }

  testWidgets('W1 the sign-in screen shows the Wi-Fi address and both fill buttons', (tester) async {
    await openApp(tester, FakePortal({}));

    expect(find.text('Sign in with your FMS portal account'), findsOneWidget);
    expect(fieldText(tester, 'Portal address (your PC)'), 'http://192.168.18.79:8002');
    expect(find.text('Fill test login'), findsOneWidget);
    expect(find.text('Fill station master'), findsOneWidget);
  });

  testWidgets('W2 the fill buttons put in the right accounts', (tester) async {
    await openApp(tester, FakePortal({}));

    await tapText(tester, 'Fill station master');
    expect(fieldText(tester, 'Email'), AppConfig.stationMasterEmail);
    expect(fieldText(tester, 'Password'), AppConfig.stationMasterPassword);

    await tapText(tester, 'Fill test login');
    expect(fieldText(tester, 'Email'), AppConfig.testEmail);
    expect(fieldText(tester, 'Password'), AppConfig.testPassword);
  });

  testWidgets('W3 a refused sign-in shows the portal message', (tester) async {
    await openApp(tester, FakePortal({
      'POST auth/login': (r) => json({'message': 'Invalid login credentials or account is inactive.'}, 422),
    }));

    await tapText(tester, 'Fill station master');
    await tapText(tester, 'Sign in');

    expect(find.text('Invalid login credentials or account is inactive.'), findsOneWidget);
    expect(find.text('Driver Attendance'), findsNothing);
  });

  testWidgets('W4 Station Master signs in and sees both attendance modules', (tester) async {
    final portal = await openApp(tester, FakePortal({'POST auth/login': (r) => json(loginReply())}));

    await tapText(tester, 'Fill station master');
    await tapText(tester, 'Sign in');

    expect(find.text('Hello, Station Master'), findsOneWidget);
    expect(find.text('Driver Attendance'), findsOneWidget);
    expect(find.text('Vehicle Attendance'), findsOneWidget);
    expect(portal.requests.single.url.toString(), 'http://192.168.18.79:8002/api/v1/auth/login');
  });

  testWidgets('W5 a role with no attendance access is told so', (tester) async {
    await openApp(tester, FakePortal({'POST auth/login': (r) => json(loginReply(drivers: false, vehicles: false))}));

    await tapText(tester, 'Fill test login');
    await tapText(tester, 'Sign in');

    expect(find.textContaining('Your role has no access'), findsOneWidget);
    expect(find.text('Driver Attendance'), findsNothing);
  });

  testWidgets('W6 signing out goes back to the sign-in screen', (tester) async {
    await openApp(tester, FakePortal({'POST auth/login': (r) => json(loginReply())}));
    await tapText(tester, 'Fill station master');
    await tapText(tester, 'Sign in');

    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Sign out'); // the confirm button in the dialog

    expect(find.text('Sign in with your FMS portal account'), findsOneWidget);
  });

  testWidgets('W7 an empty form is not sent', (tester) async {
    final portal = await openApp(tester, FakePortal({}));

    await tapText(tester, 'Sign in');

    expect(portal.requests, isEmpty);
  });
}
