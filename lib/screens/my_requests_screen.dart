import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/session.dart';
import '../models/models.dart';
import '../ui/widgets.dart';

/// "My Requests": a Station Master's past-day attendance and change requests,
/// and what the admin decided. Waiting ones come first.
class MyRequestsScreen extends StatefulWidget {
  const MyRequestsScreen({super.key, required this.session});

  final Session session;

  @override
  State<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends State<MyRequestsScreen> {
  List<AttendanceRequestItem>? _items;
  bool _loading = true;
  String? _error;

  /// null = all, or pending / approved / rejected
  String? _filter;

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
      final items = await widget.session.api.myRequests(status: _filter);
      if (!mounted) return;
      setState(() => _items = items);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setFilter(String? value) {
    if (value == _filter) return;
    setState(() => _filter = value);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Requests')),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Wrap(
              spacing: 8,
              children: [
                for (final (value, label) in const [
                  (null, 'All'),
                  ('pending', 'Waiting'),
                  ('approved', 'Approved'),
                  ('rejected', 'Rejected'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _filter == value,
                    onSelected: (_) => _setFilter(value),
                  ),
              ],
            ),
          ),
          if (_loading && _items != null) const LinearProgressIndicator(),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    final items = _items;
    if (items == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return ErrorPanel(message: _error ?? 'Could not load your requests.', onRetry: _load);
    }
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          children: const [
            SizedBox(height: 80),
            EmptyPanel(
              icon: Icons.outbox_outlined,
              message: 'No requests. Attendance for an earlier date, and changes to saved attendance, appear here.',
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
        itemCount: items.length,
        itemBuilder: (context, index) => _RequestCard(item: items[index]),
      ),
    );
  }
}

String requestTime(String value) {
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return value;
  return DateFormat('dd-MMM-yyyy hh:mm a').format(parsed.toLocal());
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.item});

  final AttendanceRequestItem item;

  String get _summary {
    if (item.isChange) {
      final before = item.before;
      final after = item.lines.isEmpty ? null : item.lines.first;
      return '${before?.name ?? ''}: ${before?.statusName ?? ''} → ${after?.statusName ?? ''}';
    }
    final count = item.lines.length;
    return '$count ${item.type == 'vehicle' ? 'vehicle' : 'driver'}${count == 1 ? '' : 's'}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => RequestDetailScreen(item: item)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${item.typeLabel} · ${item.kindLabel}',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  RequestStatusChip(item.status),
                ],
              ),
              const SizedBox(height: 4),
              Text('For ${displayApiDate(item.attendanceDate)} · ${item.stations}', style: theme.textTheme.bodySmall),
              const SizedBox(height: 2),
              Text(_summary, style: theme.textTheme.bodyMedium),
              if (item.status == 'rejected' && item.reviewNote != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Admin: ${item.reviewNote}', style: TextStyle(color: theme.colorScheme.error)),
                ),
              const SizedBox(height: 4),
              Text('Sent ${requestTime(item.requestedAt)}', style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

/// Everything in one request.
class RequestDetailScreen extends StatelessWidget {
  const RequestDetailScreen({super.key, required this.item});

  final AttendanceRequestItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final extraLabel = item.type == 'vehicle' ? 'Pool vehicle' : 'Replacement';
    return Scaffold(
      appBar: AppBar(title: Text('Request #${item.id}')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                children: [
                  LabeledValue(label: 'Status', value: item.statusLabel, trailing: RequestStatusChip(item.status)),
                  LabeledValue(label: 'Request', value: '${item.typeLabel} · ${item.kindLabel}'),
                  LabeledValue(label: 'Attendance date', value: displayApiDate(item.attendanceDate)),
                  LabeledValue(label: 'Station', value: item.stations),
                  LabeledValue(label: 'Sent', value: requestTime(item.requestedAt)),
                  LabeledValue(label: 'Reason', value: item.reason ?? 'No reason given'),
                  if (!item.isPending) ...[
                    LabeledValue(label: 'Decided by', value: item.reviewedBy ?? 'N/A'),
                    if (item.reviewedAt != null) LabeledValue(label: 'Decided', value: requestTime(item.reviewedAt!)),
                    if (item.reviewNote != null) LabeledValue(label: "Admin's note", value: item.reviewNote!),
                  ],
                ],
              ),
            ),
          ),
          if (item.isPending)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: ApprovalNotice(message: 'Waiting for the admin. Nothing is saved until it is approved.'),
            ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(item.isChange ? 'Change' : 'Attendance', style: theme.textTheme.titleSmall),
          ),
          if (item.isChange && item.before != null) ...[
            _LineTile(label: 'Now', line: item.before!, extraLabel: extraLabel),
            for (final line in item.lines) _LineTile(label: 'Change to', line: line, extraLabel: extraLabel, highlight: true),
          ] else
            for (final line in item.lines) _LineTile(line: line, extraLabel: extraLabel),
        ],
      ),
    );
  }
}

class _LineTile extends StatelessWidget {
  const _LineTile({required this.line, required this.extraLabel, this.label, this.highlight = false});

  final RequestLine line;
  final String extraLabel;
  final String? label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      if (label != null) label!,
      line.station,
      if (line.extra != null) '$extraLabel: ${line.extra}',
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 3),
      color: highlight ? const Color(0xFFFFF4D6) : null,
      child: ListTile(
        dense: true,
        title: Text(line.name),
        subtitle: Text(subtitle),
        trailing: StatusChip(line.statusName, dense: true),
      ),
    );
  }
}
