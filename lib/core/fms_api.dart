import '../models/models.dart';
import 'api_client.dart';
import 'config.dart';
import 'json.dart';

/// Every call the app makes to the portal. See routes/api.php on the portal.
class FmsApi {
  FmsApi(this.client);

  final ApiClient client;

  // ---- Sign-in --------------------------------------------------------

  Future<Map<String, dynamic>> login({required String email, required String password, String? deviceName}) =>
      client.post('auth/login', body: {'email': email, 'password': password, 'device_name': deviceName});

  Future<Map<String, dynamic>> me() => client.get('auth/me');

  Future<void> logout() async {
    await client.post('auth/logout');
  }

  // ---- Driver Attendance ----------------------------------------------

  Future<PagedResult<DriverAttendanceRow>> driverAttendances({
    required String fromDate,
    required String toDate,
    String? search,
    int page = 1,
  }) async {
    final json = await client.get('driver-attendances', query: {
      'from_date': fromDate,
      'to_date': toDate,
      'search': search,
      'page': page,
      'per_page': AppConfig.pageSize,
    });
    return PagedResult(
      rows: asMapList(json['data']).map(DriverAttendanceRow.fromJson).toList(),
      meta: PageMeta.fromJson(asMap(json['meta'])),
      summary: Summary.fromJson(asMap(json['summary'])),
    );
  }

  Future<DriverSheet> driverSheet({String? date}) async =>
      DriverSheet.fromJson(await client.get('driver-attendances/form-data', query: {'date': date}));

  /// Returns the portal's success message.
  /// For a Station Master's past date the portal answers "Sent to admin for
  /// approval." instead, and nothing is saved until the admin approves.
  Future<String> saveDriverAttendance({required String date, required List<Map<String, Object?>> rows, String? reason}) async {
    final json = await client.post('driver-attendances', body: {
      'date': date,
      'rows': rows,
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    });
    return asStr(json['message'], 'Driver Attendance marked successfully');
  }

  Future<DriverAttendanceDetail> driverAttendance(int id) async =>
      DriverAttendanceDetail.fromJson(await client.get('driver-attendances/$id'));

  Future<String> updateDriverAttendance(int id, {required String date, required int statusId, int? replacementDriverId}) async {
    final json = await client.put('driver-attendances/$id', body: {
      'date': date,
      'status_id': statusId,
      'replacement_driver_id': replacementDriverId,
    });
    return asStr(json['message'], 'Driver Attendance updated successfully');
  }

  Future<String> deleteDriverAttendance(int id) async {
    final json = await client.delete('driver-attendances/$id');
    return asStr(json['message'], 'Driver Attendance deleted successfully.');
  }

  Future<MonthlyList> driverMonthly(String month) async {
    final json = await client.get('driver-attendances/monthly', query: {'month': month});
    return MonthlyList(
      month: asStr(json['month']),
      monthLabel: asStr(json['month_label']),
      entries: asMapList(json['drivers']).map(MonthlyEntry.driverFromJson).toList(),
    );
  }

  Future<MonthlyDetail> driverMonthlyDetail(int driverId, String month) async =>
      MonthlyDetail.driverFromJson(await client.get('driver-attendances/monthly/$driverId', query: {'month': month}));

  // ---- Vehicle Attendance ---------------------------------------------

  Future<PagedResult<VehicleAttendanceRow>> vehicleAttendances({
    required String fromDate,
    required String toDate,
    int? stationId,
    String? search,
    int page = 1,
  }) async {
    final json = await client.get('vehicle-attendances', query: {
      'from_date': fromDate,
      'to_date': toDate,
      'station_id': stationId,
      'search': search,
      'page': page,
      'per_page': AppConfig.pageSize,
    });
    return PagedResult(
      rows: asMapList(json['data']).map(VehicleAttendanceRow.fromJson).toList(),
      meta: PageMeta.fromJson(asMap(json['meta'])),
      summary: Summary.fromJson(asMap(json['summary'])),
      stations: IdName.listFrom(json['stations'], nameKey: 'area'),
    );
  }

  Future<VehicleSheet> vehicleSheet({String? date}) async =>
      VehicleSheet.fromJson(await client.get('vehicle-attendances/form-data', query: {'date': date}));

  /// For a Station Master's past date the portal answers "Sent to admin for
  /// approval." instead, and nothing is saved until the admin approves.
  Future<String> saveVehicleAttendance({required String date, required List<Map<String, Object?>> rows, String? reason}) async {
    final json = await client.post('vehicle-attendances', body: {
      'date': date,
      'rows': rows,
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    });
    return asStr(json['message'], 'Vehicle Attendances created successfully.');
  }

  Future<VehicleAttendanceDetail> vehicleAttendance(int id) async =>
      VehicleAttendanceDetail.fromJson(await client.get('vehicle-attendances/$id'));

  Future<String> updateVehicleAttendance(int id, {required String date, required int statusId, int? poolId}) async {
    final json = await client.put('vehicle-attendances/$id', body: {
      'date': date,
      'status_id': statusId,
      'pool_id': poolId,
    });
    return asStr(json['message'], 'Vehicle Attendance updated successfully');
  }

  Future<String> deleteVehicleAttendance(int id) async {
    final json = await client.delete('vehicle-attendances/$id');
    return asStr(json['message'], 'Vehicle Attendances deleted successfully.');
  }

  Future<MonthlyList> vehicleMonthly(String month) async {
    final json = await client.get('vehicle-attendances/monthly', query: {'month': month});
    return MonthlyList(
      month: asStr(json['month']),
      monthLabel: asStr(json['month_label']),
      entries: asMapList(json['vehicles']).map(MonthlyEntry.vehicleFromJson).toList(),
    );
  }

  Future<MonthlyDetail> vehicleMonthlyDetail(int vehicleId, String month) async =>
      MonthlyDetail.vehicleFromJson(await client.get('vehicle-attendances/monthly/$vehicleId', query: {'month': month}));

  // ---- Attendance Requests (Station Masters) ---------------------------

  /// Asks the admin to change a saved record. Nothing changes until approved.
  Future<String> requestDriverChange(int id, {required int statusId, int? replacementDriverId, required String reason}) async {
    final json = await client.post('driver-attendances/$id/change-request', body: {
      'status_id': statusId,
      'replacement_driver_id': replacementDriverId,
      'reason': reason,
    });
    return asStr(json['message'], 'Sent to admin for approval.');
  }

  Future<String> requestVehicleChange(int id, {required int statusId, int? poolId, required String reason}) async {
    final json = await client.post('vehicle-attendances/$id/change-request', body: {
      'status_id': statusId,
      'pool_id': poolId,
      'reason': reason,
    });
    return asStr(json['message'], 'Sent to admin for approval.');
  }

  /// The signed-in user's own requests, waiting ones first.
  Future<List<AttendanceRequestItem>> myRequests({String? status}) async {
    final json = await client.get('attendance-requests', query: {'status': status, 'per_page': 100});
    return asMapList(json['data']).map(AttendanceRequestItem.fromJson).toList();
  }
}
