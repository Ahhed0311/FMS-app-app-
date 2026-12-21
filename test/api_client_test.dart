import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:fms_attendance/core/api_client.dart';

import 'test_support.dart';

ApiClient clientFor(MockClient mock, {String baseUrl = 'http://192.168.18.79:8002', void Function()? onUnauthorized}) =>
    http.runWithClient(() => ApiClient(baseUrl: baseUrl, onUnauthorized: onUnauthorized), () => mock);

void main() {
  test('A1 sends the token, JSON headers and only the filled-in filters', () async {
    late http.Request seen;
    final api = clientFor(MockClient((r) async {
      seen = r;
      return json({'ok': true});
    }))
      ..token = 'abc';

    final result = await api.get('vehicle-attendances', query: {'from_date': '2026-12-01', 'search': '', 'station_id': null});

    expect(result['ok'], isTrue);
    expect(seen.url.toString(), 'http://192.168.18.79:8002/api/v1/vehicle-attendances?from_date=2026-12-01');
    expect(seen.headers['Authorization'], 'Bearer abc');
    expect(seen.headers['Accept'], 'application/json');
  });

  test('A2 portal validation errors come back per field', () async {
    final api = clientFor(MockClient((r) async => json({
          'message': 'This vehicle is not in your station.',
          'errors': {
            'rows.0.vehicle_id': ['This vehicle is not in your station.'],
          },
        }, 422)));

    final error = await api.post('vehicle-attendances', body: {}).then<ApiException?>((_) => null, onError: (e) => e as ApiException);

    expect(error, isNotNull);
    expect(error!.statusCode, 422);
    expect(error.message, 'This vehicle is not in your station.');
    expect(error.firstErrorFor('rows.0.vehicle_id'), 'This vehicle is not in your station.');
    expect(error.isConnectionProblem, isFalse);
  });

  test('A3 an expired sign-in (401) ends the session', () async {
    var ended = false;
    final api = clientFor(MockClient((r) async => json({'message': 'Unauthenticated.'}, 401)), onUnauthorized: () => ended = true);

    await expectLater(api.get('auth/me'), throwsA(isA<ApiException>().having((e) => e.isUnauthorized, 'isUnauthorized', isTrue)));
    expect(ended, isTrue);
  });

  test('A4 plain error pages get a readable message', () async {
    final notFound = clientFor(MockClient((r) async => http.Response('<html>nope</html>', 404)));
    await expectLater(notFound.get('x'), throwsA(isA<ApiException>().having((e) => e.message, 'message', startsWith('Not found.'))));

    final crashed = clientFor(MockClient((r) async => http.Response('<html>error</html>', 500)));
    await expectLater(crashed.get('x'), throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('(500)'))));

    final forbidden = clientFor(MockClient((r) async => http.Response('', 403)));
    await expectLater(forbidden.get('x'), throwsA(isA<ApiException>().having((e) => e.message, 'message', 'You do not have permission to do this.')));
  });

  test('A5 no answer at all is reported as a connection problem with the address', () async {
    final api = clientFor(MockClient((r) async => throw http.ClientException('Connection refused')));

    await expectLater(
      api.get('auth/me'),
      throwsA(isA<ApiException>()
          .having((e) => e.isConnectionProblem, 'isConnectionProblem', isTrue)
          .having((e) => e.message, 'message', contains('http://192.168.18.79:8002'))),
    );
  });

  test('A6 a server that is not the FMS portal is recognised', () async {
    final api = clientFor(MockClient((r) async => http.Response('<html>router login</html>', 200)));

    await expectLater(api.get('auth/me'), throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('did not answer like the FMS portal'))));
  });

  test('A7 a broken server address is caught before calling', () async {
    final api = clientFor(MockClient((r) async => json({})), baseUrl: 'http://[bad');

    await expectLater(api.get('auth/me'), throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('is not valid'))));
  });
}
