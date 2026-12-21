import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fms_attendance/core/api_client.dart';
import 'package:fms_attendance/core/config.dart';

import 'test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('S1 a new install uses the Wi-Fi address', () async {
    resetPhoneStorage();
    final session = sessionFor(FakePortal({}));
    await session.restore();
    expect(session.baseUrl, 'http://192.168.18.79:8002');
    expect(session.isSignedIn, isFalse);
  });

  test('S2 the old USB address saved by an earlier version is replaced', () async {
    resetPhoneStorage({'fms_base_url': AppConfig.oldUsbBaseUrl});
    final session = sessionFor(FakePortal({}));
    await session.restore();
    expect(session.baseUrl, AppConfig.defaultBaseUrl);
  });

  test('S3 an address the user typed in is kept', () async {
    resetPhoneStorage({'fms_base_url': 'http://192.168.18.50:8002'});
    final session = sessionFor(FakePortal({}));
    await session.restore();
    expect(session.baseUrl, 'http://192.168.18.50:8002');
  });

  test('S4 signing in as Station Master saves the address and gives both modules', () async {
    resetPhoneStorage();
    final portal = FakePortal({'POST auth/login': (r) => json(loginReply())});
    final session = sessionFor(portal);
    await session.restore();

    await session.signIn(server: '192.168.18.79:8002/', email: 'stationmaster@fms.com', password: 'Station@123');

    expect(session.isSignedIn, isTrue);
    expect(session.user!.role, 'Station Master');
    expect(session.canDrivers, isTrue);
    expect(session.canVehicles, isTrue);
    expect(session.baseUrl, 'http://192.168.18.79:8002');
    expect(session.today, DateTime(2026, 12, 17));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('fms_base_url'), 'http://192.168.18.79:8002');
    expect(portal.requests.single.body, contains('"email":"stationmaster@fms.com"'));
  });

  test('S5 a wrong password shows the portal message and stays signed out', () async {
    resetPhoneStorage();
    final session = sessionFor(FakePortal({
      'POST auth/login': (r) => json({'message': 'Invalid login credentials or account is inactive.'}, 422),
    }));
    await session.restore();

    await expectLater(
      session.signIn(server: AppConfig.defaultBaseUrl, email: 'stationmaster@fms.com', password: 'wrong'),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Invalid login credentials or account is inactive.')),
    );
    expect(session.isSignedIn, isFalse);
  });

  test('S6 the saved sign-in is reused on the next start, and dropped if the portal refuses it', () async {
    resetPhoneStorage();
    final first = sessionFor(FakePortal({'POST auth/login': (r) => json(loginReply())}));
    await first.restore();
    await first.signIn(server: AppConfig.defaultBaseUrl, email: 'stationmaster@fms.com', password: 'Station@123');

    // Next start: portal still accepts the token.
    final again = sessionFor(FakePortal({'GET auth/me': (r) => json(loginReply())}));
    await again.restore();
    expect(again.isSignedIn, isTrue);

    // Next start: token expired or user deactivated.
    final refused = sessionFor(FakePortal({'GET auth/me': (r) => json({'message': 'Unauthenticated.'}, 401)}));
    await refused.restore();
    expect(refused.isSignedIn, isFalse);
  });

  test('S7 signing out clears the phone even if the portal cannot be reached', () async {
    resetPhoneStorage();
    final session = sessionFor(FakePortal({'POST auth/login': (r) => json(loginReply())}));
    await session.restore();
    await session.signIn(server: AppConfig.defaultBaseUrl, email: 'stationmaster@fms.com', password: 'Station@123');

    await session.signOut(); // auth/logout is not in the fake portal: 404.

    expect(session.isSignedIn, isFalse);
    expect(session.permissions, isEmpty);
  });

  test('S8 a role with only Vehicle Attendance gets only that module', () async {
    resetPhoneStorage();
    final session = sessionFor(FakePortal({'POST auth/login': (r) => json(loginReply(drivers: false))}));
    await session.restore();
    await session.signIn(server: AppConfig.defaultBaseUrl, email: 'x@fms.com', password: 'x');
    expect(session.canDrivers, isFalse);
    expect(session.canVehicles, isTrue);
  });
}
