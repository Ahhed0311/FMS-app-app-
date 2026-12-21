import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../models/models.dart';
import '../../ui/widgets.dart';

typedef MonthlyListLoader = Future<MonthlyList> Function(String month);
typedef MonthlyDetailLoader = Future<MonthlyDetail> Function(int id, String month);

/// Previous / current month / next, as on the portal's Monthly Attendance page.
class MonthBar extends StatelessWidget {
  const MonthBar({super.key, required this.month, required this.lastMonth, required this.onChanged});

  final DateTime month;
  final DateTime lastMonth;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final canGoForward = month.isBefore(monthStart(lastMonth));
    return Row(
      children: [
        IconButton(
          tooltip: 'Previous month',
          onPressed: () => onChanged(DateTime(month.year, month.month - 1)),
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: TextButton.icon(
            onPressed: () async {
              final picked = await pickMonth(context, initial: month, last: lastMonth);
              if (picked != null) onChanged(monthStart(picked));
            },
            icon: const Icon(Icons.calendar_month_outlined),
            label: Text(monthLabel(month), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
        ),
        IconButton(
          tooltip: 'Next month',
          onPressed: canGoForward ? () => onChanged(DateTime(month.year, month.month + 1)) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}

/// The Monthly Attendance tab: everyone with attendance in a month, with totals.
class MonthlyTab extends StatefulWidget {
  const MonthlyTab({
    super.key,
    required this.session,
    required this.loadList,
    required this.loadDetail,
    required this.searchHint,
    required this.emptyText,
  });

  final Session session;
  final MonthlyListLoader loadList;
  final MonthlyDetailLoader loadDetail;
  final String searchHint;
  final String emptyText;

  @override
  State<MonthlyTab> createState() => _MonthlyTabState();
}

class _MonthlyTabState extends State<MonthlyTab> with AutomaticKeepAliveClientMixin {
  late DateTime _month = monthStart(widget.session.today);
  final TextEditingController _search = TextEditingController();
  MonthlyList? _data;
  bool _loading = true;
  String? _error;
  int _request = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.loadList(apiMonth(_month));
      if (!mounted || request != _request) return;
      setState(() => _data = data);
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  void _changeMonth(DateTime month) {
    setState(() {
      _month = month;
      _data = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final query = _search.text.trim().toLowerCase();
    final entries = (_data?.entries ?? const <MonthlyEntry>[])
        .where((entry) => query.isEmpty || entry.searchText.contains(query))
        .toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Column(
                children: [
                  MonthBar(month: _month, lastMonth: widget.session.today, onChanged: _changeMonth),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: TextField(
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: widget.searchHint,
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _search.text.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () => setState(_search.clear),
                              ),
                        border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                        isDense: true,
                      ),
                    ),
                  ),
                  if (_loading && _data != null) const LinearProgressIndicator(),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          if (_loading && _data == null)
            const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator()))
          else if (_error != null && _data == null)
            SliverFillRemaining(hasScrollBody: false, child: ErrorPanel(message: _error!, onRetry: _load))
          else if (entries.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyPanel(message: query.isEmpty ? '${widget.emptyText} ${monthLabel(_month)}.' : 'Nothing matches "$query".'),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => _entryCard(entries[index]),
                childCount: entries.length,
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  Widget _entryCard(MonthlyEntry entry) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => MonthlyDetailScreen(
              session: widget.session,
              id: entry.id,
              title: entry.title,
              initialMonth: _month,
              loadDetail: widget.loadDetail,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(entry.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(entry.subtitle, style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              Row(
                children: [
                  _count('Working Days', entry.workingDays, theme.colorScheme.primary),
                  _count('Present', entry.present, statusColor('present')),
                  _count('Absent', entry.absent, statusColor('absent')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _count(String label, int value, Color color) {
    return Expanded(
      child: Row(
        children: [
          Text('$value', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color)),
          const SizedBox(width: 4),
          Flexible(child: Text(label, style: Theme.of(context).textTheme.bodySmall, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }
}

/// One driver's or vehicle's month, day by day, with the portal's status filter.
class MonthlyDetailScreen extends StatefulWidget {
  const MonthlyDetailScreen({
    super.key,
    required this.session,
    required this.id,
    required this.title,
    required this.initialMonth,
    required this.loadDetail,
  });

  final Session session;
  final int id;
  final String title;
  final DateTime initialMonth;
  final MonthlyDetailLoader loadDetail;

  @override
  State<MonthlyDetailScreen> createState() => _MonthlyDetailScreenState();
}

class _MonthlyDetailScreenState extends State<MonthlyDetailScreen> {
  late DateTime _month = widget.initialMonth;
  MonthlyDetail? _data;
  Set<String>? _selected;
  bool _loading = true;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.loadDetail(widget.id, apiMonth(_month));
      if (!mounted || request != _request) return;
      setState(() {
        _data = data;
        _selected ??= data.filters.map((filter) => filter.key).toSet();
      });
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final theme = Theme.of(context);
    final selected = _selected ?? const <String>{};
    final rows = data == null ? const <CalendarRow>[] : data.rows.where((row) => selected.contains(row.statusKey)).toList();

    return Scaffold(
      appBar: AppBar(title: Text(data?.title ?? widget.title)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MonthBar(
                      month: _month,
                      lastMonth: widget.session.today,
                      onChanged: (month) {
                        setState(() => _month = month);
                        _load();
                      },
                    ),
                    if (_loading && data != null) const LinearProgressIndicator(),
                    if (data != null) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Text(data.subtitle, style: theme.textTheme.bodyMedium),
                      ),
                      Row(
                        children: [
                          SummaryTile(label: 'Total Working Days', value: '${data.workingDays}'),
                          SummaryTile(label: 'Present Days', value: '${data.present}', color: statusColor('present')),
                          SummaryTile(label: 'Absent Days', value: '${data.absent}', color: statusColor('absent')),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final filter in data.filters)
                              FilterChip(
                                label: Text(filter.label),
                                selected: selected.contains(filter.key),
                                visualDensity: VisualDensity.compact,
                                onSelected: (on) => setState(() {
                                  final next = Set<String>.of(selected);
                                  if (on) {
                                    next.add(filter.key);
                                  } else {
                                    next.remove(filter.key);
                                  }
                                  _selected = next;
                                }),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
              ),
            ),
            if (_loading && data == null)
              const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator()))
            else if (_error != null && data == null)
              SliverFillRemaining(hasScrollBody: false, child: ErrorPanel(message: _error!, onRetry: _load))
            else if (rows.isEmpty)
              const SliverFillRemaining(hasScrollBody: false, child: EmptyPanel(message: 'No days match the selected statuses.'))
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _dayCard(rows[index]),
                  childCount: rows.length,
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  Widget _dayCard(CalendarRow row) {
    final theme = Theme.of(context);
    final details = row.details.where((entry) => entry.value != 'N/A').toList();
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 3, 12, 3),
      color: row.isReplacement ? const Color(0xFFFFF8E1) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(displayApiDate(row.date), style: theme.textTheme.titleSmall),
                  Text(row.dayName, style: theme.textTheme.bodySmall),
                  for (final entry in details)
                    Text('${entry.key}: ${entry.value}', style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            StatusChip(row.statusLabel),
          ],
        ),
      ),
    );
  }
}
