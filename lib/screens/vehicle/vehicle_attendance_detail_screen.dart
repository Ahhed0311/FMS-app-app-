import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../models/models.dart';
import '../../ui/widgets.dart';
import '../shared/change_request_screen.dart';

/// The portal's vehicle attendance "View Details" page, with Edit and Delete.
/// Pops with true when the record was changed or deleted.
class VehicleAttendanceDetailScreen extends StatefulWidget {
  const VehicleAttendanceDetailScreen({super.key, required this.session, required this.attendanceId});

  final Session session;
  final int attendanceId;

  @override
  State<VehicleAttendanceDetailScreen> createState() => _VehicleAttendanceDetailScreenState();
}

class _VehicleAttendanceDetailScreenState extends State<VehicleAttendanceDetailScreen> {
  VehicleAttendanceDetail? _detail;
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
      final detail = await widget.session.api.vehicleAttendance(widget.attendanceId);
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
      MaterialPageRoute(builder: (_) => VehicleAttendanceEditScreen(session: widget.session, detail: detail)),
    );
    if (changed == true && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _request() async {
    final detail = _detail;
    if (detail == null) return;
    final row = detail.row;
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ChangeRequestScreen(
          title: row.vehicleNo,
          facts: [
            MapEntry('Date', displayApiDate(row.date)),
            MapEntry('Station', row.station),
            MapEntry('Shift', row.shift),
            if (row.poolVehicleNo != null) MapEntry('Pool Vehicle', row.poolVehicleNo!),
          ],
          currentStatusId: row.statusId,
          currentStatusName: row.statusName,
          statuses: detail.statuses,
          extraStatusIds: detail.poolStatusIds,
          extraLabel: 'Pool Vehicle',
          extraHint: 'None',
          extraOptions: detail.poolVehicles,
          initialExtraId: row.poolId,
          send: (statusId, extraId, reason) =>
              widget.session.api.requestVehicleChange(row.id, statusId: statusId, poolId: extraId, reason: reason),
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
      final message = await widget.session.api.deleteVehicleAttendance(widget.attendanceId);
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
      appBar: AppBar(title: const Text('Vehicle Attendance Details')),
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

  Widget _body(VehicleAttendanceDetail? detail) {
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
                  LabeledValue(label: 'Vehicle', value: row.vehicleNo, trailing: StatusChip(row.statusName)),
                  LabeledValue(label: 'Date', value: displayApiDate(row.date)),
                  LabeledValue(label: 'Attendance Status', value: row.statusName),
                  LabeledValue(label: 'Station', value: row.station),
                  LabeledValue(label: 'IBC Center', value: row.ibcCenter),
                  LabeledValue(label: 'Make', value: row.make),
                  LabeledValue(label: 'Shift', value: row.shift),
                  LabeledValue(label: 'Pool Vehicle (Replace By)', value: row.poolVehicleNo ?? 'None'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The portal's vehicle attendance edit form.
class VehicleAttendanceEditScreen extends StatefulWidget {
  const VehicleAttendanceEditScreen({super.key, required this.session, required this.detail});

  final Session session;
  final VehicleAttendanceDetail detail;

  @override
  State<VehicleAttendanceEditScreen> createState() => _VehicleAttendanceEditScreenState();
}

class _VehicleAttendanceEditScreenState extends State<VehicleAttendanceEditScreen> {
  late DateTime _date = parseApiDate(widget.detail.row.date) ?? widget.session.today;
  late int? _statusId = widget.detail.statuses.any((status) => status.id == widget.detail.row.statusId)
      ? widget.detail.row.statusId
      : null;
  late int? _poolId = widget.detail.row.poolId;
  bool _saving = false;
  Map<String, String> _errors = {};

  bool get _takesPool => _statusId != null && widget.detail.poolStatusIds.contains(_statusId);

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
      final message = await widget.session.api.updateVehicleAttendance(
        widget.detail.row.id,
        date: apiDate(_date),
        statusId: statusId,
        poolId: _takesPool ? _poolId : null,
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
      appBar: AppBar(title: const Text('Edit Vehicle Attendance')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.local_shipping_outlined),
              title: Text(row.vehicleNo),
              subtitle: Text('${row.station} · ${row.shift}'),
            ),
          ),
          const SizedBox(height: 20),
          DateField(label: 'Date', value: _date, onTap: _saving ? null : _pickDate, errorText: _errors['date']),
          const SizedBox(height: 20),
          Text('Attendance', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          StatusChoice(
            statuses: widget.detail.statuses,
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
          if (_takesPool) ...[
            const SizedBox(height: 20),
            SelectField(
              label: 'Pool Vehicle',
              hint: 'None',
              value: _poolId,
              options: widget.detail.poolVehicles,
              errorText: _errors['pool_id'],
              onChanged: (value) => setState(() => _poolId = value),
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
