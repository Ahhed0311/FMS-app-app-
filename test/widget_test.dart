import 'package:flutter_test/flutter_test.dart';

import 'package:fms_attendance/core/config.dart';
import 'package:fms_attendance/core/format.dart';
import 'package:fms_attendance/core/json.dart';
import 'package:fms_attendance/core/session.dart';
import 'package:fms_attendance/models/models.dart';

void main() {
  test('dates are shown the way the portal shows them', () {
    expect(displayApiDate('2026-12-05'), '05-Dec-2026');
    expect(apiDate(DateTime(2026, 1, 9)), '2026-01-09');
    expect(apiMonth(DateTime(2026, 11, 30)), '2026-11');
    expect(displayApiDate(null), 'N/A');
  });

  test('server addresses are tidied up', () {
    expect(Session.normaliseServer('192.168.1.10:8001/'), 'http://192.168.1.10:8001');
    expect(Session.normaliseServer(' http://10.0.2.2:8001 '), 'http://10.0.2.2:8001');
    // A blank box means the default: the PC's Wi-Fi address.
    expect(Session.normaliseServer(''), AppConfig.defaultBaseUrl);
    expect(AppConfig.defaultBaseUrl, 'http://192.168.18.79:8002');
  });

  test('json values that arrive as strings or nulls do not break parsing', () {
    expect(asInt('7'), 7);
    expect(asIntOrNull(null), isNull);
    expect(asStr(2021), '2021');
    expect(asBool(1), isTrue);
  });

  test('a driver attendance row is read from the API shape', () {
    final row = DriverAttendanceRow.fromJson({
      'id': 19365,
      'date': '2026-11-30',
      'status': {'id': 1, 'name': 'Present'},
      'driver_id': 332,
      'driver_name': 'Ubaid Ali',
      'driver_type': 'pool',
      'cnic_no': '42201-9711133-9',
      'station': 'Surjani',
      'vehicle_no': 'N/A',
      'original_driver': 'Ubaid Ali',
      'replacement': 'No',
      'is_replacement': false,
      'driver_status': 'On Duty',
      'shift': 'N/A',
    });
    expect(row.statusName, 'Present');
    expect(row.driverId, 332);
    expect(row.isReplacement, isFalse);
  });

  test('the vehicle sheet knows which statuses take a pool vehicle', () {
    final sheet = VehicleSheet.fromJson({
      'date': '2026-12-15',
      'server_date': '2026-12-15',
      'statuses': [
        {'id': 1, 'name': 'Present'},
        {'id': 5, 'name': 'Under maintanance'},
      ],
      'pool_status_ids': [5, 6],
      'stations': [
        {'id': 3, 'area': 'Johar (Pehlwan Goth)'},
      ],
      'pool_vehicles': [
        {'id': 192, 'vehicle_no': 'AAHZ-088'},
      ],
      'vehicles': [
        {
          'id': 12,
          'vehicle_no': 'JZ-8938',
          'make': 'MASTER FOTON',
          'model': 2023,
          'shift': '12 Hours',
          'ibc_center': 'Johar 2',
          'station_id': 3,
          'station': 'Johar (Pehlwan Goth)',
          'marked': {'attendance_id': 9, 'status_id': 1, 'status_name': 'Present', 'pool_vehicle_no': null},
        },
      ],
    });
    expect(sheet.poolStatusIds, [5, 6]);
    expect(sheet.poolVehicles.single.name, 'AAHZ-088');
    expect(sheet.vehicleById(12)?.model, '2023');
    expect(sheet.vehicleById(12)?.marked?.statusName, 'Present');
  });
}
