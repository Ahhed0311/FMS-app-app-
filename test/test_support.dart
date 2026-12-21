import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fms_attendance/core/session.dart';

/// A fake FMS portal: maps "METHOD path" (path after /api/v1/) to a reply.
typedef FakeRoute = http.Response Function(http.Request request);

class FakePortal {
  FakePortal(this.routes);

  final Map<String, FakeRoute> routes;
  final List<http.Request> requests = [];

  MockClient get client => MockClient((request) async {
        requests.add(request);
        final path = request.url.path.replaceFirst(RegExp(r'^/api/v1/'), '');
        final route = routes['${request.method} $path'];
        if (route == null) {
          return http.Response(jsonEncode({'message': 'Not found'}), 404);
        }
        return route(request);
      });
}

http.Response json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

/// A login reply like the portal's, for the given permissions.
Map<String, Object?> loginReply({
  String name = 'Station Master',
  String role = 'Station Master',
  bool drivers = true,
  bool vehicles = true,
  bool stationMaster = false,
  Map<String, Map<String, bool>>? abilities,
}) =>
    {
      'token': 'test-token',
      'expires_at': '2027-02-15T00:00:00Z',
      'user': {
        'id': 271,
        'name': name,
        'email': 'stationmaster@fms.com',
        'role': role,
        'is_station_master': stationMaster,
      },
      'permissions': {'driver_attendances': drivers, 'vehicle_attendances': vehicles},
      if (abilities != null) 'abilities': abilities,
      'server': {'date': '2026-12-17'},
    };

/// Fresh, empty phone storage for each test.
void resetPhoneStorage([Map<String, Object> prefs = const {}]) {
  SharedPreferences.setMockInitialValues(prefs);
  FlutterSecureStorage.setMockInitialValues({});
}

/// A Session whose HTTP calls go to [portal] instead of the network.
Session sessionFor(FakePortal portal) => http.runWithClient(Session.new, () => portal.client);
