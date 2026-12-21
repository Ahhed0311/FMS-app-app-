import '../core/json.dart';

/// Anything with an id and a name: statuses, stations, pool drivers and vehicles.
class IdName {
  const IdName(this.id, this.name);

  final int id;
  final String name;

  factory IdName.fromJson(Map<String, dynamic> json, {String nameKey = 'name'}) =>
      IdName(asInt(json['id']), asStr(json[nameKey]));

  static List<IdName> listFrom(Object? value, {String nameKey = 'name'}) =>
      asMapList(value).map((item) => IdName.fromJson(item, nameKey: nameKey)).toList();
}

class AppUser {
  const AppUser({required this.id, required this.name, required this.email, this.role, this.isStationMaster = false});

  final int id;
  final String name;
  final String email;
  final String? role;

  /// Station Masters can't edit or delete attendance, and their past-day
  /// attendance and changes go to the admin as requests.
  final bool isStationMaster;

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: asInt(json['id']),
        name: asStr(json['name'], asStr(json['email'])),
        email: asStr(json['email']),
        role: asStrOrNull(json['role']),
        isStationMaster: asBool(json['is_station_master']),
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'email': email, 'role': role, 'is_station_master': isStationMaster};
}

class PageMeta {
  const PageMeta({this.currentPage = 1, this.lastPage = 1, this.total = 0});

  final int currentPage;
  final int lastPage;
  final int total;

  bool get hasMore => currentPage < lastPage;

  factory PageMeta.fromJson(Map<String, dynamic> json) => PageMeta(
        currentPage: asInt(json['current_page'], 1),
        lastPage: asInt(json['last_page'], 1),
        total: asInt(json['total']),
      );
}

class Summary {
  const Summary({this.present = 0, this.absent = 0, this.total = 0});

  final int present;
  final int absent;
  final int total;

  factory Summary.fromJson(Map<String, dynamic> json) => Summary(
        present: asInt(json['present_count']),
        absent: asInt(json['absent_count']),
        total: asInt(json['total']),
      );
}

class PagedResult<T> {
  const PagedResult({required this.rows, required this.meta, required this.summary, this.stations = const []});

  final List<T> rows;
  final PageMeta meta;
  final Summary summary;
  final List<IdName> stations;
}

/// An existing attendance record for the chosen date, shown on the marking sheets.
class MarkedInfo {
  const MarkedInfo({required this.attendanceId, required this.statusId, required this.statusName, this.poolVehicleNo});

  final int attendanceId;
  final int statusId;
  final String statusName;
  final String? poolVehicleNo;

  static MarkedInfo? fromJson(Object? value) {
    if (value is! Map) return null;
    final json = Map<String, dynamic>.from(value);
    return MarkedInfo(
      attendanceId: asInt(json['attendance_id']),
      statusId: asInt(json['status_id']),
      statusName: asStr(json['status_name'], 'Marked'),
      poolVehicleNo: asStrOrNull(json['pool_vehicle_no']),
    );
  }
}

/// One row of the portal's Driver Attendance list.
class DriverAttendanceRow {
  const DriverAttendanceRow({
    required this.id,
    required this.date,
    required this.statusId,
    required this.statusName,
    required this.driverId,
    required this.driverName,
    required this.driverType,
    required this.cnic,
    required this.station,
    required this.vehicleNo,
    required this.originalDriver,
    required this.replacement,
    required this.isReplacement,
    required this.driverStatus,
    required this.shift,
  });

  final int id;
  final String date;
  final int statusId;
  final String statusName;
  final int? driverId;
  final String driverName;
  final String? driverType;
  final String cnic;
  final String station;
  final String vehicleNo;
  final String originalDriver;
  final String replacement;
  final bool isReplacement;
  final String driverStatus;
  final String shift;

  factory DriverAttendanceRow.fromJson(Map<String, dynamic> json) {
    final status = asMap(json['status']);
    return DriverAttendanceRow(
      id: asInt(json['id']),
      date: asStr(json['date']),
      statusId: asInt(status['id']),
      statusName: asStr(status['name'], 'N/A'),
      driverId: asIntOrNull(json['driver_id']),
      driverName: asStr(json['driver_name'], 'Driver Deleted'),
      driverType: asStrOrNull(json['driver_type']),
      cnic: asStr(json['cnic_no'], 'N/A'),
      station: asStr(json['station'], 'N/A'),
      vehicleNo: asStr(json['vehicle_no'], 'N/A'),
      originalDriver: asStr(json['original_driver'], 'N/A'),
      replacement: asStr(json['replacement'], 'No'),
      isReplacement: asBool(json['is_replacement']),
      driverStatus: asStr(json['driver_status'], 'N/A'),
      shift: asStr(json['shift'], 'N/A'),
    );
  }
}

/// One row of the portal's Vehicle Attendance list.
class VehicleAttendanceRow {
  const VehicleAttendanceRow({
    required this.id,
    required this.date,
    required this.statusId,
    required this.statusName,
    required this.vehicleId,
    required this.vehicleNo,
    required this.station,
    required this.shift,
    required this.make,
    required this.ibcCenter,
    required this.poolId,
    required this.poolVehicleNo,
  });

  final int id;
  final String date;
  final int statusId;
  final String statusName;
  final int? vehicleId;
  final String vehicleNo;
  final String station;
  final String shift;
  final String make;
  final String ibcCenter;
  final int? poolId;
  final String? poolVehicleNo;

  factory VehicleAttendanceRow.fromJson(Map<String, dynamic> json) {
    final status = asMap(json['status']);
    return VehicleAttendanceRow(
      id: asInt(json['id']),
      date: asStr(json['date']),
      statusId: asInt(status['id']),
      statusName: asStr(status['name'], 'N/A'),
      vehicleId: asIntOrNull(json['vehicle_id']),
      vehicleNo: asStr(json['vehicle_no'], 'N/A'),
      station: asStr(json['station'], 'N/A'),
      shift: asStr(json['shift'], 'N/A'),
      make: asStr(json['make'], 'N/A'),
      ibcCenter: asStr(json['ibc_center'], 'N/A'),
      poolId: asIntOrNull(json['pool_id']),
      poolVehicleNo: asStrOrNull(json['pool_vehicle_no']),
    );
  }
}

/// A driver on the "Add Driver Attendance" sheet.
class SheetDriver {
  const SheetDriver({
    required this.id,
    required this.fullName,
    required this.label,
    required this.driverType,
    required this.cnic,
    required this.fatherName,
    required this.stationId,
    required this.stationName,
    required this.shift,
    required this.driverStatusId,
    required this.driverStatus,
    required this.vehicleNo,
    required this.poolDrivers,
    required this.marked,
    this.pendingRequest = false,
  });

  final int id;
  final String fullName;
  final String label;
  final String driverType;
  final String? cnic;
  final String? fatherName;
  final int? stationId;
  final String stationName;
  final String shift;
  final int? driverStatusId;
  final String driverStatus;
  final String? vehicleNo;
  final List<IdName> poolDrivers;
  final MarkedInfo? marked;

  /// Already sent to the admin for this date and waiting for approval.
  final bool pendingRequest;

  /// Can't be marked on this sheet: already marked, or waiting for approval.
  bool get locked => marked != null || pendingRequest;

  factory SheetDriver.fromJson(Map<String, dynamic> json) => SheetDriver(
        id: asInt(json['id']),
        fullName: asStr(json['full_name']),
        label: asStr(json['label'], asStr(json['full_name'])),
        driverType: asStr(json['driver_type'], 'regular'),
        cnic: asStrOrNull(json['cnic_no']),
        fatherName: asStrOrNull(json['father_name']),
        stationId: asIntOrNull(json['station_id']),
        stationName: asStr(json['station_name'], 'N/A'),
        shift: asStr(json['shift'], 'N/A'),
        driverStatusId: asIntOrNull(json['driver_status_id']),
        driverStatus: asStr(json['driver_status'], 'N/A'),
        vehicleNo: asStrOrNull(json['vehicle_no']),
        poolDrivers: IdName.listFrom(json['pool_drivers'], nameKey: 'full_name'),
        marked: MarkedInfo.fromJson(json['marked']),
        pendingRequest: asBool(json['pending_request']),
      );
}

class DriverSheet {
  DriverSheet({
    required this.date,
    required this.serverDate,
    required this.statuses,
    required this.replaceStatusId,
    required this.driverStatuses,
    required this.stations,
    required this.drivers,
    this.requiresApproval = false,
  }) : _byId = {for (final driver in drivers) driver.id: driver};

  final String date;
  final String serverDate;
  final List<IdName> statuses;
  final int? replaceStatusId;
  final List<IdName> driverStatuses;
  final List<IdName> stations;
  final List<SheetDriver> drivers;

  /// A Station Master's past date: saving sends it to the admin instead.
  final bool requiresApproval;
  final Map<int, SheetDriver> _byId;

  SheetDriver? driverById(int id) => _byId[id];

  factory DriverSheet.fromJson(Map<String, dynamic> json) => DriverSheet(
        date: asStr(json['date']),
        serverDate: asStr(json['server_date']),
        statuses: IdName.listFrom(json['statuses']),
        replaceStatusId: asIntOrNull(json['replace_status_id']),
        driverStatuses: IdName.listFrom(json['driver_statuses']),
        stations: IdName.listFrom(json['stations'], nameKey: 'area'),
        drivers: asMapList(json['drivers']).map(SheetDriver.fromJson).toList(),
        requiresApproval: asBool(json['requires_approval']),
      );
}

/// A vehicle on the "Add Vehicle Attendance" sheet.
class SheetVehicle {
  const SheetVehicle({
    required this.id,
    required this.vehicleNo,
    required this.make,
    required this.model,
    required this.shift,
    required this.ibcCenter,
    required this.stationId,
    required this.station,
    required this.marked,
    this.pendingRequest = false,
  });

  final int id;
  final String vehicleNo;
  final String make;
  final String model;
  final String shift;
  final String ibcCenter;
  final int? stationId;
  final String station;
  final MarkedInfo? marked;

  /// Already sent to the admin for this date and waiting for approval.
  final bool pendingRequest;

  /// Can't be marked on this sheet: already marked, or waiting for approval.
  bool get locked => marked != null || pendingRequest;

  factory SheetVehicle.fromJson(Map<String, dynamic> json) => SheetVehicle(
        id: asInt(json['id']),
        vehicleNo: asStr(json['vehicle_no']),
        make: asStr(json['make'], 'N/A'),
        model: asStr(json['model']),
        shift: asStr(json['shift'], 'N/A'),
        ibcCenter: asStr(json['ibc_center'], 'N/A'),
        stationId: asIntOrNull(json['station_id']),
        station: asStr(json['station'], 'N/A'),
        marked: MarkedInfo.fromJson(json['marked']),
        pendingRequest: asBool(json['pending_request']),
      );
}

class VehicleSheet {
  VehicleSheet({
    required this.date,
    required this.serverDate,
    required this.statuses,
    required this.poolStatusIds,
    required this.stations,
    required this.poolVehicles,
    required this.vehicles,
    this.requiresApproval = false,
  }) : _byId = {for (final vehicle in vehicles) vehicle.id: vehicle};

  final String date;
  final String serverDate;
  final List<IdName> statuses;
  final List<int> poolStatusIds;
  final List<IdName> stations;
  final List<IdName> poolVehicles;
  final List<SheetVehicle> vehicles;

  /// A Station Master's past date: saving sends it to the admin instead.
  final bool requiresApproval;
  final Map<int, SheetVehicle> _byId;

  SheetVehicle? vehicleById(int id) => _byId[id];

  factory VehicleSheet.fromJson(Map<String, dynamic> json) => VehicleSheet(
        date: asStr(json['date']),
        serverDate: asStr(json['server_date']),
        statuses: IdName.listFrom(json['statuses']),
        poolStatusIds: asIntList(json['pool_status_ids']),
        stations: IdName.listFrom(json['stations'], nameKey: 'area'),
        poolVehicles: IdName.listFrom(json['pool_vehicles'], nameKey: 'vehicle_no'),
        vehicles: asMapList(json['vehicles']).map(SheetVehicle.fromJson).toList(),
        requiresApproval: asBool(json['requires_approval']),
      );
}

/// The detail page of one driver attendance record, with what its edit form offers.
class DriverAttendanceDetail {
  const DriverAttendanceDetail({
    required this.row,
    required this.monthLabel,
    required this.monthPresent,
    required this.monthAbsent,
    required this.statuses,
    required this.replaceStatusId,
    required this.poolDrivers,
    required this.replacementDriverId,
    required this.serverDate,
    this.canEdit = true,
    this.canDelete = true,
    this.canRequest = false,
    this.pendingRequest = false,
  });

  final DriverAttendanceRow row;
  final String monthLabel;
  final int monthPresent;
  final int monthAbsent;
  final List<IdName> statuses;
  final int? replaceStatusId;
  final List<IdName> poolDrivers;
  final int? replacementDriverId;
  final String serverDate;

  /// Station Masters get Request instead of Edit and Delete; for others the
  /// Edit and Delete ticks on the portal decide.
  final bool canEdit;
  final bool canDelete;
  final bool canRequest;

  /// A change request for this record is waiting for approval.
  final bool pendingRequest;

  factory DriverAttendanceDetail.fromJson(Map<String, dynamic> json) {
    final month = asMap(json['month']);
    final options = asMap(json['edit_options']);
    return DriverAttendanceDetail(
      row: DriverAttendanceRow.fromJson(asMap(json['data'])),
      monthLabel: asStr(month['label']),
      monthPresent: asInt(month['present_count']),
      monthAbsent: asInt(month['absent_count']),
      statuses: IdName.listFrom(options['statuses']),
      replaceStatusId: asIntOrNull(options['replace_status_id']),
      poolDrivers: IdName.listFrom(options['pool_drivers'], nameKey: 'full_name'),
      replacementDriverId: asIntOrNull(options['replacement_driver_id']),
      serverDate: asStr(json['server_date']),
      canEdit: json['can_edit'] == null || asBool(json['can_edit']),
      canDelete: json['can_delete'] == null ? (json['can_edit'] == null || asBool(json['can_edit'])) : asBool(json['can_delete']),
      canRequest: asBool(json['can_request']),
      pendingRequest: asBool(json['pending_request']),
    );
  }
}

/// The detail page of one vehicle attendance record, with what its edit form offers.
class VehicleAttendanceDetail {
  const VehicleAttendanceDetail({
    required this.row,
    required this.statuses,
    required this.poolStatusIds,
    required this.poolVehicles,
    required this.serverDate,
    this.canEdit = true,
    this.canDelete = true,
    this.canRequest = false,
    this.pendingRequest = false,
  });

  final VehicleAttendanceRow row;
  final List<IdName> statuses;
  final List<int> poolStatusIds;
  final List<IdName> poolVehicles;
  final String serverDate;

  /// Station Masters get Request instead of Edit and Delete; for others the
  /// Edit and Delete ticks on the portal decide.
  final bool canEdit;
  final bool canDelete;
  final bool canRequest;

  /// A change request for this record is waiting for approval.
  final bool pendingRequest;

  factory VehicleAttendanceDetail.fromJson(Map<String, dynamic> json) {
    final options = asMap(json['edit_options']);
    return VehicleAttendanceDetail(
      row: VehicleAttendanceRow.fromJson(asMap(json['data'])),
      statuses: IdName.listFrom(options['statuses']),
      poolStatusIds: asIntList(options['pool_status_ids']),
      poolVehicles: IdName.listFrom(options['pool_vehicles'], nameKey: 'vehicle_no'),
      serverDate: asStr(json['server_date']),
      canEdit: json['can_edit'] == null || asBool(json['can_edit']),
      canDelete: json['can_delete'] == null ? (json['can_edit'] == null || asBool(json['can_edit'])) : asBool(json['can_delete']),
      canRequest: asBool(json['can_request']),
      pendingRequest: asBool(json['pending_request']),
    );
  }
}

/// One line of the Monthly Attendance list (a driver or a vehicle).
class MonthlyEntry {
  const MonthlyEntry({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.searchText,
    required this.workingDays,
    required this.present,
    required this.absent,
  });

  final int id;
  final String title;
  final String subtitle;
  final String searchText;
  final int workingDays;
  final int present;
  final int absent;

  factory MonthlyEntry.driverFromJson(Map<String, dynamic> json) {
    final cnic = asStr(json['cnic_no'], 'N/A');
    final station = asStr(json['station_name'], 'N/A');
    final vehicle = asStr(json['vehicle_no'], 'N/A');
    final name = asStr(json['full_name']);
    return MonthlyEntry(
      id: asInt(json['id']),
      title: name,
      subtitle: '$station · $vehicle · $cnic',
      searchText: '$name $cnic $station $vehicle'.toLowerCase(),
      workingDays: asInt(json['total_working_days']),
      present: asInt(json['total_present']),
      absent: asInt(json['total_absent']),
    );
  }

  factory MonthlyEntry.vehicleFromJson(Map<String, dynamic> json) {
    final vehicleNo = asStr(json['vehicle_no']);
    final station = asStr(json['station'], 'N/A');
    final shift = asStr(json['shift'], 'N/A');
    return MonthlyEntry(
      id: asInt(json['id']),
      title: vehicleNo,
      subtitle: '$station · $shift',
      searchText: '$vehicleNo $station'.toLowerCase(),
      workingDays: asInt(json['total_working_days']),
      present: asInt(json['total_present']),
      absent: asInt(json['total_absent']),
    );
  }
}

class MonthlyList {
  const MonthlyList({required this.month, required this.monthLabel, required this.entries});

  final String month;
  final String monthLabel;
  final List<MonthlyEntry> entries;
}

/// One day of a driver's or vehicle's month.
class CalendarRow {
  const CalendarRow({
    required this.date,
    required this.dayName,
    required this.statusLabel,
    required this.statusKey,
    required this.isReplacement,
    required this.details,
  });

  final String date;
  final String dayName;
  final String statusLabel;
  final String statusKey;
  final bool isReplacement;

  /// Label/value pairs shown under the day, e.g. Vehicle, Replacement.
  final List<MapEntry<String, String>> details;
}

class StatusFilter {
  const StatusFilter(this.key, this.label);

  final String key;
  final String label;
}

/// One driver's or vehicle's month, day by day.
class MonthlyDetail {
  const MonthlyDetail({
    required this.title,
    required this.subtitle,
    required this.monthLabel,
    required this.workingDays,
    required this.present,
    required this.absent,
    required this.filters,
    required this.rows,
  });

  final String title;
  final String subtitle;
  final String monthLabel;
  final int workingDays;
  final int present;
  final int absent;
  final List<StatusFilter> filters;
  final List<CalendarRow> rows;

  static List<StatusFilter> _filters(Object? value) => asMapList(value)
      .map((item) => StatusFilter(asStr(item['key']), asStr(item['label'])))
      .toList();

  factory MonthlyDetail.driverFromJson(Map<String, dynamic> json) {
    final driver = asMap(json['driver']);
    final summary = asMap(json['summary']);
    return MonthlyDetail(
      title: asStr(driver['full_name']),
      subtitle: 'Vehicle: ${asStr(driver['vehicle_no'], 'N/A')} · ${asStr(driver['station_name'], 'N/A')}',
      monthLabel: asStr(json['month_label']),
      workingDays: asInt(summary['total_working_days']),
      present: asInt(summary['present_count']),
      absent: asInt(summary['absent_count']),
      filters: _filters(json['status_filters']),
      rows: asMapList(json['rows']).map((row) {
        final replaced = asBool(row['is_replacement']);
        return CalendarRow(
          date: asStr(row['date']),
          dayName: asStr(row['day_name']),
          statusLabel: asStr(row['status_label'], 'No Record'),
          statusKey: asStr(row['status_key'], 'no_record'),
          isReplacement: replaced,
          details: [
            MapEntry('Vehicle', asStr(row['vehicle'], 'N/A')),
            MapEntry('Original Driver', asStr(row['original_driver'], 'N/A')),
            MapEntry('Replacement Driver', asStr(row['replacement_driver'], 'N/A')),
          ],
        );
      }).toList(),
    );
  }

  factory MonthlyDetail.vehicleFromJson(Map<String, dynamic> json) {
    final vehicle = asMap(json['vehicle']);
    final summary = asMap(json['summary']);
    return MonthlyDetail(
      title: asStr(vehicle['vehicle_no']),
      subtitle: '${asStr(vehicle['station'], 'N/A')} · ${asStr(vehicle['shift'], 'N/A')}',
      monthLabel: asStr(json['month_label']),
      workingDays: asInt(summary['total_working_days']),
      present: asInt(summary['present_count']),
      absent: asInt(summary['absent_count']),
      filters: _filters(json['status_filters']),
      rows: asMapList(json['rows']).map((row) {
        final replaced = asBool(row['is_replacement']);
        return CalendarRow(
          date: asStr(row['date']),
          dayName: asStr(row['day_name']),
          statusLabel: asStr(row['status_label'], 'No Record'),
          statusKey: asStr(row['status_key'], 'no_record'),
          isReplacement: replaced,
          details: [
            MapEntry('Replace By', replaced ? asStr(row['replacement_vehicle'], 'N/A') : 'N/A'),
          ],
        );
      }).toList(),
    );
  }
}

/// One line of a request: a driver or vehicle, with the status asked for.
class RequestLine {
  const RequestLine({required this.name, required this.station, required this.statusName, this.extra});

  final String name;
  final String station;
  final String statusName;

  /// The replacement driver or pool vehicle, if any.
  final String? extra;

  factory RequestLine.fromJson(Map<String, dynamic> json) => RequestLine(
        name: asStr(json['name'], 'N/A'),
        station: asStr(json['station'], 'N/A'),
        statusName: asStr(json['status_name'], 'N/A'),
        extra: asStrOrNull(json['replacement_name']) ?? asStrOrNull(json['pool_vehicle_no']),
      );
}

/// A Station Master's attendance request ("My Requests").
class AttendanceRequestItem {
  const AttendanceRequestItem({
    required this.id,
    required this.type,
    required this.kind,
    required this.attendanceDate,
    required this.stations,
    required this.status,
    required this.requestedAt,
    required this.lines,
    this.before,
    this.reason,
    this.reviewedBy,
    this.reviewedAt,
    this.reviewNote,
  });

  final int id;

  /// driver | vehicle
  final String type;

  /// new | change
  final String kind;
  final String attendanceDate;
  final String stations;

  /// pending | approved | rejected
  final String status;
  final String requestedAt;

  /// For "new": every row. For "change": the new value.
  final List<RequestLine> lines;

  /// For "change": the saved value.
  final RequestLine? before;
  final String? reason;
  final String? reviewedBy;
  final String? reviewedAt;
  final String? reviewNote;

  bool get isChange => kind == 'change';
  bool get isPending => status == 'pending';
  String get typeLabel => type == 'vehicle' ? 'Vehicle' : 'Driver';
  String get kindLabel => isChange ? 'Change' : 'New attendance';
  String get statusLabel => status.isEmpty ? '' : status[0].toUpperCase() + status.substring(1);

  factory AttendanceRequestItem.fromJson(Map<String, dynamic> json) {
    final payload = asMap(json['payload']);
    final isChange = asStr(json['kind']) == 'change';
    return AttendanceRequestItem(
      id: asInt(json['id']),
      type: asStr(json['type'], 'driver'),
      kind: asStr(json['kind'], 'new'),
      attendanceDate: asStr(json['attendance_date']),
      stations: asStr(json['stations'], 'N/A'),
      status: asStr(json['status'], 'pending'),
      requestedAt: asStr(json['requested_at']),
      lines: isChange
          ? [RequestLine.fromJson(asMap(payload['after']))]
          : asMapList(payload['rows']).map(RequestLine.fromJson).toList(),
      before: isChange ? RequestLine.fromJson(asMap(payload['before'])) : null,
      reason: asStrOrNull(json['reason']),
      reviewedBy: asStrOrNull(json['reviewed_by']),
      reviewedAt: asStrOrNull(json['reviewed_at']),
      reviewNote: asStrOrNull(json['review_note']),
    );
  }
}
