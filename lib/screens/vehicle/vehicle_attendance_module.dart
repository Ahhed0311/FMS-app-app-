import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../models/models.dart';
import '../../ui/widgets.dart';
import '../shared/monthly_screens.dart';
import 'vehicle_attendance_detail_screen.dart';
import 'vehicle_mark_screen.dart';

/// Vehicle Attendance, with the portal's two tabs: the list and Monthly Attendance.
class VehicleAttendanceModule extends StatelessWidget {
  const VehicleAttendanceModule({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Vehicle Attendance'),
          bottom: const BrandTabBar(
            tabs: [
              Tab(text: 'Vehicle Attendance'),
              Tab(text: 'Monthly Attendance'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            VehicleAttendanceListTab(session: session),
            MonthlyTab(
              session: session,
              loadList: (month) => session.api.vehicleMonthly(month),
              loadDetail: (id, month) => session.api.vehicleMonthlyDetail(id, month),
              searchHint: 'Search vehicle or station',
              emptyText: 'No vehicle attendance in',
            ),
          ],
        ),
      ),
    );
  }
}

/// The portal's Vehicle Attendance list: records between two dates, by station.
class VehicleAttendanceListTab extends StatefulWidget {
  const VehicleAttendanceListTab({super.key, required this.session});

  final Session session;

  @override
  State<VehicleAttendanceListTab> createState() => _VehicleAttendanceListTabState();
}

class _VehicleAttendanceListTabState extends State<VehicleAttendanceListTab> with AutomaticKeepAliveClientMixin {
  late DateTime _from;
  late DateTime _to;
  int? _stationId;
  List<IdName> _stations = [];
  final TextEditingController _search = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final List<VehicleAttendanceRow> _rows = [];
  Summary _summary = const Summary();
  PageMeta _meta = const PageMeta();
  bool _loading = true;
  bool _loadingMore = false;
  bool _loadedOnce = false;
  String? _error;
  int _request = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final today = widget.session.today;
    _from = monthStart(today);
    _to = today;
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.hasClients && _scroll.position.pixels > _scroll.position.maxScrollExtent - 400) {
      _loadMore();
    }
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.session.api.vehicleAttendances(
        fromDate: apiDate(_from),
        toDate: apiDate(_to),
        stationId: _stationId,
        search: _search.text.trim(),
      );
      if (!mounted || request != _request) return;
      setState(() {
        _rows
          ..clear()
          ..addAll(result.rows);
        _summary = result.summary;
        _meta = result.meta;
        if (result.stations.isNotEmpty) _stations = result.stations;
        _loadedOnce = true;
      });
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      setState(() => _error = e.message);
      if (_loadedOnce) showMessage(context, e.message, error: true);
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_meta.hasMore) return;
    final request = _request;
    setState(() => _loadingMore = true);
    try {
      final result = await widget.session.api.vehicleAttendances(
        fromDate: apiDate(_from),
        toDate: apiDate(_to),
        stationId: _stationId,
        search: _search.text.trim(),
        page: _meta.currentPage + 1,
      );
      if (!mounted || request != _request) return;
      setState(() {
        _rows.addAll(result.rows);
        _meta = result.meta;
      });
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _pickRange() async {
    final today = widget.session.today;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: today,
      initialDateRange: DateTimeRange(
        start: _from.isAfter(today) ? today : _from,
        end: _to.isAfter(today) ? today : _to,
      ),
      helpText: 'Attendance between',
    );
    if (picked == null) return;
    setState(() {
      _from = dateOnly(picked.start);
      _to = dateOnly(picked.end);
    });
    _load();
  }

  Future<void> _openMark() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => VehicleMarkScreen(session: widget.session)),
    );
    if (saved == true && mounted) _load();
  }

  Future<void> _openDetail(VehicleAttendanceRow row) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => VehicleAttendanceDetailScreen(session: widget.session, attendanceId: row.id),
      ),
    );
    if (changed == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      // Only with the Add tick on the portal.
      floatingActionButton: widget.session.canAddVehicles
          ? FloatingActionButton.extended(
              onPressed: _openMark,
              icon: const Icon(Icons.add),
              label: const Text('Add Attendance'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _filters()),
            if (_loadedOnce)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    children: [
                      SummaryTile(label: 'Present', value: '${_summary.present}', color: statusColor('present')),
                      SummaryTile(label: 'Absent', value: '${_summary.absent}', color: statusColor('absent')),
                      SummaryTile(label: 'Total Records', value: '${_summary.total}'),
                    ],
                  ),
                ),
              ),
            if (_loading && _loadedOnce) const SliverToBoxAdapter(child: LinearProgressIndicator()),
            if (_loading && !_loadedOnce)
              const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator()))
            else if (_error != null && !_loadedOnce)
              SliverFillRemaining(hasScrollBody: false, child: ErrorPanel(message: _error!, onRetry: _load))
            else if (_rows.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyPanel(message: 'No vehicle attendance between these dates.'),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _tile(_rows[index]),
                  childCount: _rows.length,
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 96),
                child: _loadingMore ? const Center(child: CircularProgressIndicator()) : const SizedBox.shrink(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: _pickRange,
            icon: const Icon(Icons.date_range),
            label: Text('From ${displayDate(_from)}  to  ${displayDate(_to)}'),
          ),
          const SizedBox(height: 8),
          SelectField(
            label: 'Station',
            hint: 'ALL',
            value: _stationId,
            options: _stations,
            onChanged: (value) {
              setState(() => _stationId = value);
              _load();
            },
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search vehicle no.',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _search.clear();
                        _load();
                      },
                    ),
              border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
              isDense: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(VehicleAttendanceRow row) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(row),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      row.vehicleNo,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  StatusChip(row.statusName),
                ],
              ),
              const SizedBox(height: 4),
              Text('${displayApiDate(row.date)} · ${row.station}', style: small),
              Text('Shift: ${row.shift} · ${row.make}', style: small),
              if (row.poolVehicleNo != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFEB3B),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      'Replace By: ${row.poolVehicleNo}',
                      style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
