import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../models/models.dart';
import '../../ui/widgets.dart';
import '../shared/change_request_screen.dart';

/// The portal's driver attendance "View Details" page, with Edit and Delete.
/// Pops with true when the record was changed or deleted.
class DriverAttendanceDetailScreen extends StatefulWidget {
  const DriverAttendanceDetailScreen({super.key, required this.session, required this.attendanceId});

  final Session session;
  final int attendanceId;

  @override
  State<DriverAttendanceDetailScreen> createState() => _DriverAttendanceDetailScreenState();
}

class _DriverAttendanceDetailScreenState extends State<DriverAttendanceDetailScreen> {
  DriverAttendanceDetail? _detail;
  bool _loading = true;
  bool _deleting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await widget.session.api.driverAttendance(widget.attendanceId);
      if (!mounted) return;
      widget.session.noteServerDate(detail.serverDate);
      setState(() => _detail = detail);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit() async {
    final detail = _detail;
    if (detail == null) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => DriverAttendanceEditScreen(session: widget.session, detail: detail)),
    );
    // Like the portal, a saved edit goes back to the list.
    if (changed == true && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _request() async {
    final detail = _detail;
    if (detail == null) return;
    final row = detail.row;
    final replaceId = detail.replaceStatusId;
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ChangeRequestScreen(
          title: row.isReplacement ? row.originalDriver : row.driverName,
          facts: [
            MapEntry('Date', displayApiDate(row.date)),
            MapEntry('Station', row.station),
            MapEntry('Vehicle', row.vehicleNo),
            if (row.isReplacement) MapEntry('Replacement', row.replacement),
          ],
          currentStatusId: row.statusId,
          currentStatusName: row.statusName,
          statuses: [
            ...detail.statuses,
            if (replaceId != null && !detail.statuses.any((status) => status.id == replaceId)) IdName(replaceId, 'Replace'),
          ],
          extraStatusIds: [if (replaceId != null) replaceId],
          extraLabel: 'Replacement Pool Driver',
          extraHint: 'Select Pool Driver',
          extraOptions: detail.poolDrivers,
          initialExtraId: detail.replacementDriverId,
          send: (statusId, extraId, reason) => widget.session.api
              .requestDriverChange(row.id, statusId: statusId, replacementDriverId: extraId, reason: reason),
        ),
      ),
    );
    if (sent == true && mounted) await _load();
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(
      context,
      title: 'Delete attendance?',
      message: 'Are you sure you want to delete?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;

    setState(() => _deleting = true);
    try {
      final message = await widget.session.api.deleteDriverAttendance(widget.attendanceId);
      if (!mounted) return;
      showMessage(context, message);
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      showMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    return Scaffold(
      appBar: AppBar(title: const Text('Driver Attendance Details')),
      body: _body(detail),
      bottomNavigationBar: detail == null
          ? null
          : detail.canRequest
              // Station Masters can't edit or delete; they ask the admin instead.
              ? RequestBar(pending: detail.pendingRequest, onRequest: _request)
              : !detail.canEdit && !detail.canDelete
                  // Neither tick on the portal: view only.
                  ? null
                  : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    if (detail.canDelete)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _deleting ? null : _delete,
                        style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Delete'),
                      ),
                    ),
                    if (detail.canDelete && detail.canEdit) const SizedBox(width: 12),
                    if (detail.canEdit)
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _deleting ? null : _edit,
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _body(DriverAttendanceDetail? detail) {
    if (detail == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return ErrorPanel(message: _error ?? 'Could not load this record.', onRetry: _load);
    }

    final row = detail.row;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                children: [
                  LabeledValue(label: 'Driver', value: row.driverName, trailing: StatusChip(row.statusName)),
                  LabeledValue(label: 'Date', value: displayApiDate(row.date)),
                  LabeledValue(label: 'Attendance Status', value: row.statusName),
                  LabeledValue(label: 'Driver Status', value: row.driverStatus),
                  LabeledValue(label: 'Shift', value: row.shift),
                  LabeledValue(label: 'NIC', value: row.cnic),
                  LabeledValue(label: 'Station', value: row.station),
                  LabeledValue(label: 'Vehicle', value: row.vehicleNo),
                  LabeledValue(label: 'Original Driver', value: row.originalDriver),
                  LabeledValue(label: 'Replacement', value: row.replacement),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(detail.monthLabel, style: Theme.of(context).textTheme.titleSmall),
          ),
          Row(
            children: [
              SummaryTile(label: 'Present Days', value: '${detail.monthPresent}', color: statusColor('present')),
              SummaryTile(label: 'Absent Days', value: '${detail.monthAbsent}', color: statusColor('absent')),
            ],
          ),
        ],
      ),
    );
  }
}

/// The portal's driver attendance edit form.
class DriverAttendanceEditScreen extends StatefulWidget {
  const DriverAttendanceEditScreen({super.key, required this.session, required this.detail});

  final Session session;
  final DriverAttendanceDetail detail;

  @override
  State<DriverAttendanceEditScreen> createState() => _DriverAttendanceEditScreenState();
}

class _DriverAttendanceEditScreenState extends State<DriverAttendanceEditScreen> {
  late DateTime _date = parseApiDate(widget.detail.row.date) ?? widget.session.today;

  /// The statuses the portal's edit form offers, plus Replace when the record
  /// already is one, so it can stay that way.
  late final List<IdName> _statuses = [
    ...widget.detail.statuses,
    if (widget.detail.replaceStatusId != null &&
        widget.detail.row.statusId == widget.detail.replaceStatusId &&
        !widget.detail.statuses.any((status) => status.id == widget.detail.replaceStatusId))
      IdName(widget.detail.replaceStatusId!, widget.detail.row.statusName),
  ];

  /// Starts empty when the record's status is not one the form offers.
  late int? _statusId =
      _statuses.any((status) => status.id == widget.detail.row.statusId) ? widget.detail.row.statusId : null;
  late int? _replacementId = widget.detail.replacementDriverId;
  bool _saving = false;
  Map<String, String> _errors = {};

  bool get _isReplace =>
      widget.detail.replaceStatusId != null && _statusId == widget.detail.replaceStatusId;

  Future<void> _pickDate() async {
    final today = widget.session.today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(today) ? today : _date,
      firstDate: DateTime(2000),
      lastDate: today,
    );
    if (picked != null && mounted) setState(() => _date = dateOnly(picked));
  }

  Future<void> _save() async {
    final statusId = _statusId;
    if (statusId == null) {
      setState(() => _errors = {'status_id': 'Select an attendance status.'});
      return;
    }

    setState(() {
      _saving = true;
      _errors = {};
    });
    try {
      final message = await widget.session.api.updateDriverAttendance(
        widget.detail.row.id,
        date: apiDate(_date),
        statusId: statusId,
        replacementDriverId: _isReplace ? _replacementId : null,
      );
      if (!mounted) return;
      showMessage(context, message);
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      final errors = <String, String>{};
      e.fieldErrors.forEach((key, messages) {
        if (messages.isNotEmpty) errors[key] = messages.first;
      });
      setState(() => _errors = errors);
      if (errors.isEmpty) showMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.detail.row;
    final theme = Theme.of(context);
    final statusError = _errors['status_id'];

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Driver Attendance')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: Text(row.driverName),
              subtitle: Text('Vehicle: ${row.vehicleNo} · ${row.station}'),
            ),
          ),
          const SizedBox(height: 20),
          DateField(label: 'Date', value: _date, onTap: _saving ? null : _pickDate, errorText: _errors['date']),
          const SizedBox(height: 20),
          Text('Attendance', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          StatusChoice(
            statuses: _statuses,
            selectedId: _statusId,
            onChanged: _saving
                ? null
                : (statusId) => setState(() {
                      _statusId = statusId;
                      _errors.remove('status_id');
                    }),
          ),
          if (statusError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(statusError, style: TextStyle(color: theme.colorScheme.error)),
            ),
          if (_isReplace) ...[
            const SizedBox(height: 20),
            SelectField(
              label: 'Replacement Pool Driver',
              hint: 'Select Pool Driver',
              value: _replacementId,
              options: widget.detail.poolDrivers,
              errorText: _errors['replacement_driver_id'],
              onChanged: (value) => setState(() => _replacementId = value),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_outlined),
            label: const Text('Update'),
          ),
        ),
      ),
    );
  }
}
