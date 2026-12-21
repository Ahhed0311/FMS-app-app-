import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../models/models.dart';
import '../../ui/widgets.dart';

/// The portal's "Add Driver Attendance" sheet: pick a date, mark each driver,
/// or tick several and use a bulk status, then save them all at once.
class DriverMarkScreen extends StatefulWidget {
  const DriverMarkScreen({super.key, required this.session});

  final Session session;

  @override
  State<DriverMarkScreen> createState() => _DriverMarkScreenState();
}

class _DriverMarkScreenState extends State<DriverMarkScreen> {
  DriverSheet? _sheet;
  DateTime? _date;
  bool _loading = true;
  bool _saving = false;
  String? _loadError;

  /// driver id -> chosen attendance status id
  final Map<int, int> _status = {};

  /// driver id -> chosen replacement pool driver id (Replace only)
  final Map<int, int> _replacement = {};
  final Set<int> _checked = {};

  /// driver id -> message from the portal after a failed save
  final Map<int, String> _rowErrors = {};
  String? _dateError;
  bool _onlyProblems = false;

  final TextEditingController _search = TextEditingController();

  /// Optional reason, sent with a Station Master's past-date request.
  final TextEditingController _reason = TextEditingController();
  Set<int> _driverStatusFilter = {};
  Set<int> _stationFilter = {};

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
      final sheet = await widget.session.api.driverSheet(date: date == null ? null : apiDate(date));
      if (!mounted) return;
      widget.session.noteServerDate(sheet.serverDate);
      setState(() {
        _sheet = sheet;
        _date = parseApiDate(sheet.date) ?? widget.session.today;
        // Drivers already marked on this date cannot be marked again.
        // Nor can drivers already sent to the admin for this date.
        _status.removeWhere((id, _) => sheet.driverById(id)?.locked ?? true);
        _replacement.removeWhere((id, _) => !_status.containsKey(id));
        _checked.removeWhere((id) => sheet.driverById(id)?.locked ?? true);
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

  List<SheetDriver> _visibleDrivers(DriverSheet sheet) {
    final query = _search.text.trim().toLowerCase();
    return sheet.drivers.where((driver) {
      if (_onlyProblems && !_rowErrors.containsKey(driver.id)) return false;
      if (query.isNotEmpty) {
        final haystack = '${driver.fullName} ${driver.cnic ?? ''} ${driver.vehicleNo ?? ''}'.toLowerCase();
        if (!haystack.contains(query)) return false;
      }
      if (_driverStatusFilter.isNotEmpty &&
          (driver.driverStatusId == null || !_driverStatusFilter.contains(driver.driverStatusId))) {
        return false;
      }
      if (_stationFilter.isNotEmpty && (driver.stationId == null || !_stationFilter.contains(driver.stationId))) {
        return false;
      }
      return true;
    }).toList();
  }

  /// A new filter starts a fresh selection, as on the portal.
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

  void _applyBulk(IdName status, List<SheetDriver> visible) {
    final targets = visible.where((driver) => !driver.locked && _checked.contains(driver.id)).toList();
    if (targets.isEmpty) {
      showMessage(context, 'Please select at least one driver', error: true);
      return;
    }
    setState(() {
      for (final driver in targets) {
        _status[driver.id] = status.id;
        _replacement.remove(driver.id);
        _rowErrors.remove(driver.id);
      }
    });
    showMessage(context, 'Updated attendance to ${status.name} for ${targets.length} driver(s)');
  }

  void _toggleAll(bool? value, List<SheetDriver> visible) {
    setState(() {
      for (final driver in visible.where((driver) => !driver.locked)) {
        if (value == true) {
          _checked.add(driver.id);
        } else {
          _checked.remove(driver.id);
        }
      }
    });
  }

  Future<void> _save() async {
    final sheet = _sheet;
    final date = _date;
    if (sheet == null || date == null || _saving) return;

    final rows = <Map<String, Object?>>[];
    final rowDriverIds = <int>[];
    for (final driver in sheet.drivers) {
      final statusId = _status[driver.id];
      if (statusId == null || driver.locked) continue;
      final row = <String, Object?>{'driver_id': driver.id, 'status_id': statusId};
      if (sheet.replaceStatusId != null && statusId == sheet.replaceStatusId) {
        row['replacement_driver_id'] = _replacement[driver.id];
      }
      rows.add(row);
      rowDriverIds.add(driver.id);
    }

    if (rows.isEmpty) {
      showMessage(context, 'Please select attendance for at least one driver.', error: true);
      return;
    }

    final forApproval = sheet.requiresApproval;
    final ok = await confirmDialog(
      context,
      title: forApproval ? 'Send for approval?' : 'Save attendance?',
      message: forApproval
          ? 'Send attendance for ${rows.length} driver(s) on ${displayDate(date)} to the admin? '
              'Nothing is saved until the admin approves it.'
          : 'Save attendance for ${rows.length} driver(s) on ${displayDate(date)}?',
      confirmLabel: forApproval ? 'Send' : 'Save',
    );
    if (!ok || !mounted) return;

    setState(() {
      _saving = true;
      _rowErrors.clear();
      _dateError = null;
    });

    try {
      final message = await widget.session.api.saveDriverAttendance(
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
          if (index < rowDriverIds.length) errors[rowDriverIds[index]] = messages.first;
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
        errors.isNotEmpty ? '${errors.length} driver(s) need attention. Nothing was saved.' : e.message,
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
          message: 'You have marked $pending driver(s) that are not saved yet.',
          confirmLabel: 'Discard',
          destructive: true,
        );
        if (leave && mounted) {
          _status.clear();
          Navigator.of(context).pop(false);
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Add Driver Attendance')),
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
                            pending == 0 ? 'No driver marked yet' : '$pending driver(s) marked',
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

  Widget _body(DriverSheet? sheet) {
    if (sheet == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return ErrorPanel(message: _loadError ?? 'Could not load drivers.', onRetry: () => _load(_date));
    }

    final visible = _visibleDrivers(sheet);
    final markable = visible.where((driver) => !driver.locked).toList();
    final allChecked = markable.isNotEmpty && markable.every((driver) => _checked.contains(driver.id));
    final alreadyMarked = sheet.drivers.where((driver) => driver.marked != null).length;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: _header(sheet, visible, allChecked, alreadyMarked)),
        if (visible.isEmpty)
          const SliverFillRemaining(hasScrollBody: false, child: EmptyPanel(message: 'No drivers match these filters.'))
        else
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => _driverCard(sheet, visible[index]),
              childCount: visible.length,
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
      ],
    );
  }

  Widget _header(DriverSheet sheet, List<SheetDriver> visible, bool allChecked, int alreadyMarked) {
    final theme = Theme.of(context);
    final filterCount = _driverStatusFilter.length + _stationFilter.length;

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
                '$alreadyMarked driver(s) already have attendance on this date.',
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
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: (_) => _filtersChanged(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search driver, CNIC or vehicle',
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
              ),
              const SizedBox(width: 8),
              Badge(
                isLabelVisible: filterCount > 0,
                label: Text('$filterCount'),
                child: IconButton.outlined(
                  tooltip: 'Driver Status and Station filters',
                  onPressed: () => _openFilters(sheet),
                  icon: const Icon(Icons.filter_list),
                ),
              ),
            ],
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
                    'Showing only the drivers that need attention.',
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
                  onPressed: () => _applyBulk(status, visible),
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
            title: Text('Select All Drivers (${visible.length} shown)'),
          ),
        ],
      ),
    );
  }

  Future<void> _openFilters(DriverSheet sheet) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.verified_user_outlined),
              title: const Text('Driver Status'),
              subtitle: Text(_driverStatusFilter.isEmpty ? 'All' : '${_driverStatusFilter.length} selected'),
              onTap: () => Navigator.of(sheetContext).pop('status'),
            ),
            ListTile(
              leading: const Icon(Icons.place_outlined),
              title: const Text('Station'),
              subtitle: Text(_stationFilter.isEmpty ? 'All' : '${_stationFilter.length} selected'),
              onTap: () => Navigator.of(sheetContext).pop('station'),
            ),
            ListTile(
              leading: const Icon(Icons.restart_alt),
              title: const Text('Reset'),
              onTap: () => Navigator.of(sheetContext).pop('reset'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;

    if (choice == 'reset') {
      _filtersChanged(() {
        _driverStatusFilter = {};
        _stationFilter = {};
        _search.clear();
      });
    } else if (choice == 'status') {
      final picked = await pickMany(
        context,
        title: 'Driver Status',
        options: sheet.driverStatuses,
        selected: _driverStatusFilter,
      );
      if (picked != null && mounted) _filtersChanged(() => _driverStatusFilter = picked);
    } else if (choice == 'station') {
      final picked = await pickMany(
        context,
        title: 'Station',
        options: sheet.stations,
        selected: _stationFilter,
      );
      if (picked != null && mounted) _filtersChanged(() => _stationFilter = picked);
    }
  }

  Widget _driverCard(DriverSheet sheet, SheetDriver driver) {
    final theme = Theme.of(context);
    final marked = driver.marked;
    final locked = driver.locked;
    final selected = _status[driver.id];
    final error = _rowErrors[driver.id];
    final isReplace = sheet.replaceStatusId != null && selected == sheet.replaceStatusId;
    final facts = <String>[
      if ((driver.cnic ?? '').isNotEmpty) driver.cnic!,
      if ((driver.fatherName ?? '').isNotEmpty) 'S/O ${driver.fatherName}',
      driver.stationName,
      if ((driver.vehicleNo ?? '').isNotEmpty) driver.vehicleNo!,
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
                  value: _checked.contains(driver.id),
                  onChanged: locked || _saving
                      ? null
                      : (value) => setState(() {
                            if (value == true) {
                              _checked.add(driver.id);
                            } else {
                              _checked.remove(driver.id);
                            }
                          }),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(driver.label, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        Text(facts.join(' · '), style: theme.textTheme.bodySmall),
                        Text('Shift: ${driver.shift}', style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: InfoPill(driver.driverStatus),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 12, top: 4),
              child: marked != null
                  ? Row(
                      children: [
                        Icon(Icons.check_circle, size: 18, color: statusColor(marked.statusName)),
                        const SizedBox(width: 6),
                        const Text('Already marked: '),
                        StatusChip(marked.statusName, dense: true),
                      ],
                    )
                  : driver.pendingRequest
                      ? const WaitingForApproval()
                      : StatusChoice(
                      statuses: sheet.statuses,
                      selectedId: selected,
                      onChanged: _saving
                          ? null
                          : (statusId) => setState(() {
                                if (statusId == null) {
                                  _status.remove(driver.id);
                                } else {
                                  _status[driver.id] = statusId;
                                }
                                _replacement.remove(driver.id);
                                _rowErrors.remove(driver.id);
                              }),
                    ),
            ),
            if (isReplace)
              Padding(
                padding: const EdgeInsets.only(left: 12, top: 10),
                child: SelectField(
                  label: 'Pool Driver',
                  hint: 'Select Pool Driver',
                  value: _replacement[driver.id],
                  options: driver.poolDrivers,
                  onChanged: (value) => setState(() {
                    if (value == null) {
                      _replacement.remove(driver.id);
                    } else {
                      _replacement[driver.id] = value;
                    }
                    _rowErrors.remove(driver.id);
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
