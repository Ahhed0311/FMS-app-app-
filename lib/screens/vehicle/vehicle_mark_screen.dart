import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../models/models.dart';
import '../../ui/widgets.dart';

/// The portal's "Add Vehicle Attendance" sheet, grouped by station. Under
/// maintanance and Inspection take a pool (stand-in) vehicle, and one pool
/// vehicle can stand in for only one vehicle per save.
class VehicleMarkScreen extends StatefulWidget {
  const VehicleMarkScreen({super.key, required this.session});

  final Session session;

  @override
  State<VehicleMarkScreen> createState() => _VehicleMarkScreenState();
}

class _VehicleMarkScreenState extends State<VehicleMarkScreen> {
  VehicleSheet? _sheet;
  DateTime? _date;
  bool _loading = true;
  bool _saving = false;
  String? _loadError;

  /// vehicle id -> chosen attendance status id
  final Map<int, int> _status = {};

  /// vehicle id -> chosen pool vehicle id
  final Map<int, int> _pool = {};
  final Set<int> _checked = {};
  final Map<int, String> _rowErrors = {};
  String? _dateError;
  bool _onlyProblems = false;

  final TextEditingController _search = TextEditingController();

  /// Optional reason, sent with a Station Master's past-date request.
  final TextEditingController _reason = TextEditingController();
  int? _stationFilter;

  @override
  void initState() {
    super.initState();
    _load(null);
  }

  @override
  void dispose() {
    _search.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _load(DateTime? date) async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final sheet = await widget.session.api.vehicleSheet(date: date == null ? null : apiDate(date));
      if (!mounted) return;
      widget.session.noteServerDate(sheet.serverDate);
      setState(() {
        _sheet = sheet;
        _date = parseApiDate(sheet.date) ?? widget.session.today;
        _status.removeWhere((id, _) => sheet.vehicleById(id)?.locked ?? true);
        _pool.removeWhere((id, _) => !_status.containsKey(id));
        _checked.removeWhere((id) => sheet.vehicleById(id)?.locked ?? true);
        _rowErrors.clear();
        _dateError = null;
        _onlyProblems = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loadError = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool _takesPool(VehicleSheet sheet, int? statusId) => statusId != null && sheet.poolStatusIds.contains(statusId);

  List<SheetVehicle> _visibleVehicles(VehicleSheet sheet) {
    final query = _search.text.trim().toLowerCase();
    return sheet.vehicles.where((vehicle) {
      if (_onlyProblems && !_rowErrors.containsKey(vehicle.id)) return false;
      if (query.isNotEmpty && !vehicle.vehicleNo.toLowerCase().contains(query)) return false;
      if (_stationFilter != null && vehicle.stationId != _stationFilter) return false;
      return true;
    }).toList();
  }

  void _filtersChanged(VoidCallback change) {
    setState(() {
      change();
      _checked.clear();
    });
  }

  Future<void> _pickDate() async {
    final today = widget.session.today;
    final current = _date ?? today;
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isAfter(today) ? today : current,
      firstDate: DateTime(2020),
      lastDate: today,
      helpText: 'Attendance date',
    );
    if (picked == null || !mounted) return;
    setState(() => _date = dateOnly(picked));
    await _load(picked);
  }

  void _setStatus(VehicleSheet sheet, int vehicleId, int? statusId) {
    setState(() {
      if (statusId == null) {
        _status.remove(vehicleId);
      } else {
        _status[vehicleId] = statusId;
      }
      // As on the portal, changing the status clears the pool vehicle.
      _pool.remove(vehicleId);
      _rowErrors.remove(vehicleId);
    });
  }

  void _applyBulk(VehicleSheet sheet, IdName status, List<SheetVehicle> visible) {
    final targets = visible.where((vehicle) => !vehicle.locked && _checked.contains(vehicle.id)).toList();
    if (targets.isEmpty) {
      showMessage(context, 'Please select at least one vehicle', error: true);
      return;
    }
    setState(() {
      for (final vehicle in targets) {
        _status[vehicle.id] = status.id;
        _pool.remove(vehicle.id);
        _rowErrors.remove(vehicle.id);
      }
    });
    showMessage(context, 'Updated status to ${status.name} for ${targets.length} vehicle(s)');
  }

  void _toggleAll(bool? value, List<SheetVehicle> visible) {
    setState(() {
      for (final vehicle in visible.where((vehicle) => !vehicle.locked)) {
        if (value == true) {
          _checked.add(vehicle.id);
        } else {
          _checked.remove(vehicle.id);
        }
      }
    });
  }

  Future<void> _save() async {
    final sheet = _sheet;
    final date = _date;
    if (sheet == null || date == null || _saving) return;

    final rows = <Map<String, Object?>>[];
    final rowVehicleIds = <int>[];
    for (final vehicle in sheet.vehicles) {
      final statusId = _status[vehicle.id];
      if (statusId == null || vehicle.locked) continue;
      rows.add({
        'vehicle_id': vehicle.id,
        'status_id': statusId,
        'pool_id': _takesPool(sheet, statusId) ? _pool[vehicle.id] : null,
      });
      rowVehicleIds.add(vehicle.id);
    }

    if (rows.isEmpty) {
      showMessage(context, 'Please select attendance for at least one vehicle.', error: true);
      return;
    }

    final forApproval = sheet.requiresApproval;
    final ok = await confirmDialog(
      context,
      title: forApproval ? 'Send for approval?' : 'Save attendance?',
      message: forApproval
          ? 'Send attendance for ${rows.length} vehicle(s) on ${displayDate(date)} to the admin? '
              'Nothing is saved until the admin approves it.'
          : 'Save attendance for ${rows.length} vehicle(s) on ${displayDate(date)}?',
      confirmLabel: forApproval ? 'Send' : 'Save',
    );
    if (!ok || !mounted) return;

    setState(() {
      _saving = true;
      _rowErrors.clear();
      _dateError = null;
    });

    try {
      final message = await widget.session.api.saveVehicleAttendance(
        date: apiDate(date),
        rows: rows,
        reason: forApproval ? _reason.text : null,
      );
      if (!mounted) return;
      _status.clear();
      showMessage(context, message);
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      final errors = <int, String>{};
      String? dateError;
      e.fieldErrors.forEach((key, messages) {
        if (messages.isEmpty) return;
        final match = RegExp(r'^rows\.(\d+)\.').firstMatch(key);
        if (match != null) {
          final index = int.parse(match.group(1)!);
          if (index < rowVehicleIds.length) errors[rowVehicleIds[index]] = messages.first;
        } else if (key == 'date') {
          dateError = messages.first;
        }
      });
      setState(() {
        _rowErrors.addAll(errors);
        _dateError = dateError;
        _onlyProblems = errors.isNotEmpty;
      });
      showMessage(
        context,
        errors.isNotEmpty ? '${errors.length} vehicle(s) need attention. Nothing was saved.' : e.message,
        error: true,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sheet = _sheet;
    final pending = _status.length;

    return PopScope(
      canPop: pending == 0 && !_saving,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || _saving) return;
        final leave = await confirmDialog(
          context,
          title: 'Discard attendance?',
          message: 'You have marked $pending vehicle(s) that are not saved yet.',
          confirmLabel: 'Discard',
          destructive: true,
        );
        if (leave && mounted) {
          _status.clear();
          Navigator.of(context).pop(false);
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Add Vehicle Attendance')),
        body: _body(sheet),
        bottomNavigationBar: sheet == null
            ? null
            : SafeArea(
                child: Material(
                  elevation: 8,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            pending == 0 ? 'No vehicle marked yet' : '$pending vehicle(s) marked',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: _saving || _loading ? null : _save,
                          icon: _saving
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.save_outlined),
                          label: Text(sheet.requiresApproval ? 'Send for approval' : 'Save'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _body(VehicleSheet? sheet) {
    if (sheet == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return ErrorPanel(message: _loadError ?? 'Could not load vehicles.', onRetry: () => _load(_date));
    }

    final visible = _visibleVehicles(sheet);
    final markable = visible.where((vehicle) => !vehicle.locked).toList();
    final allChecked = markable.isNotEmpty && markable.every((vehicle) => _checked.contains(vehicle.id));
    final alreadyMarked = sheet.vehicles.where((vehicle) => vehicle.marked != null).length;

    // Station headings between the rows, as on the portal's sheet.
    final items = <Object>[];
    String? lastStation;
    for (final vehicle in visible) {
      if (vehicle.station != lastStation) {
        items.add(vehicle.station);
        lastStation = vehicle.station;
      }
      items.add(vehicle);
    }

    // Pool vehicles already chosen, by the vehicle they stand in for.
    final usedPools = <int, int>{
      for (final entry in _pool.entries)
        if (_takesPool(sheet, _status[entry.key])) entry.value: entry.key,
    };

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: _header(sheet, visible, allChecked, alreadyMarked)),
        if (visible.isEmpty)
          const SliverFillRemaining(hasScrollBody: false, child: EmptyPanel(message: 'No vehicles match these filters.'))
        else
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final item = items[index];
                if (item is String) return _stationHeading(item);
                return _vehicleCard(sheet, item as SheetVehicle, usedPools);
              },
              childCount: items.length,
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
      ],
    );
  }

  Widget _stationHeading(String station) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Row(
        children: [
          Icon(Icons.place_outlined, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              station,
              style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(VehicleSheet sheet, List<SheetVehicle> visible, bool allChecked, int alreadyMarked) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DateField(label: 'Date', value: _date, onTap: _saving ? null : _pickDate, errorText: _dateError),
          if (_loading) const Padding(padding: EdgeInsets.only(top: 4), child: LinearProgressIndicator()),
          if (alreadyMarked > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '$alreadyMarked vehicle(s) already have attendance on this date.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          if (sheet.requiresApproval) ...[
            const SizedBox(height: 8),
            ApprovalNotice(
              message: 'This is an earlier date. Your attendance will be sent to the admin for approval, '
                  'and is saved only when the admin approves it.',
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _reason,
              maxLength: 1000,
              decoration: const InputDecoration(
                labelText: 'Reason (optional)',
                border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                isDense: true,
                counterText: '',
              ),
            ),
          ],
          const SizedBox(height: 10),
          SelectField(
            label: 'Station',
            hint: 'ALL',
            value: _stationFilter,
            options: sheet.stations,
            onChanged: (value) => _filtersChanged(() => _stationFilter = value),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _search,
            onChanged: (_) => _filtersChanged(() {}),
            decoration: InputDecoration(
              hintText: 'Search vehicle no.',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () => _filtersChanged(_search.clear),
                    ),
              border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
              isDense: true,
            ),
          ),
          if (_onlyProblems)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Material(
                color: theme.colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(8),
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.error_outline, color: theme.colorScheme.onErrorContainer),
                  title: Text(
                    'Showing only the vehicles that need attention.',
                    style: TextStyle(color: theme.colorScheme.onErrorContainer),
                  ),
                  trailing: TextButton(
                    onPressed: () => setState(() => _onlyProblems = false),
                    child: const Text('Show all'),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 10),
          Text('Bulk Actions:', style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final status in sheet.statuses)
                OutlinedButton(
                  onPressed: () => _applyBulk(sheet, status, visible),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: statusColor(status.name),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(status.name),
                ),
            ],
          ),
          CheckboxListTile(
            value: allChecked,
            onChanged: (value) => _toggleAll(value, visible),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text('Select All Vehicles (${visible.length} shown)'),
          ),
        ],
      ),
    );
  }

  Widget _vehicleCard(VehicleSheet sheet, SheetVehicle vehicle, Map<int, int> usedPools) {
    final theme = Theme.of(context);
    final marked = vehicle.marked;
    final locked = vehicle.locked;
    final selected = _status[vehicle.id];
    final error = _rowErrors[vehicle.id];
    final takesPool = _takesPool(sheet, selected);
    final takenByOthers = {
      for (final entry in usedPools.entries)
        if (entry.value != vehicle.id) entry.key,
    };
    final facts = <String>[
      vehicle.make,
      if (vehicle.model.isNotEmpty) vehicle.model,
      'Shift: ${vehicle.shift}',
      'IBC: ${vehicle.ibcCenter}',
    ];

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      shape: error == null
          ? null
          : RoundedRectangleBorder(
              side: BorderSide(color: theme.colorScheme.error, width: 1.5),
              borderRadius: BorderRadius.circular(12),
            ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: _checked.contains(vehicle.id),
                  onChanged: locked || _saving
                      ? null
                      : (value) => setState(() {
                            if (value == true) {
                              _checked.add(vehicle.id);
                            } else {
                              _checked.remove(vehicle.id);
                            }
                          }),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(vehicle.vehicleNo, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        Text(facts.join(' · '), style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 12, top: 4),
              child: marked != null
                  ? Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        Icon(Icons.check_circle, size: 18, color: statusColor(marked.statusName)),
                        const Text('Already marked:'),
                        StatusChip(marked.statusName, dense: true),
                        if (marked.poolVehicleNo != null) Text('Replace By ${marked.poolVehicleNo}'),
                      ],
                    )
                  : vehicle.pendingRequest
                      ? const WaitingForApproval()
                      : StatusChoice(
                      statuses: sheet.statuses,
                      selectedId: selected,
                      onChanged: _saving ? null : (statusId) => _setStatus(sheet, vehicle.id, statusId),
                    ),
            ),
            if (takesPool)
              Padding(
                padding: const EdgeInsets.only(left: 12, top: 10),
                child: SelectField(
                  label: 'Pool Vehicle',
                  hint: 'None',
                  value: _pool[vehicle.id],
                  options: sheet.poolVehicles,
                  disabledIds: takenByOthers,
                  disabledSuffix: ' (Already Assigned)',
                  onChanged: (value) => setState(() {
                    if (value == null) {
                      _pool.remove(vehicle.id);
                    } else {
                      _pool[vehicle.id] = value;
                    }
                    _rowErrors.remove(vehicle.id);
                  }),
                ),
              ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(left: 12, top: 6),
                child: Text(error, style: TextStyle(color: theme.colorScheme.error, fontWeight: FontWeight.w600)),
              ),
          ],
        ),
      ),
    );
  }
}
