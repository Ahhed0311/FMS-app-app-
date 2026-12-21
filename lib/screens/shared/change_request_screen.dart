import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../models/models.dart';
import '../../ui/widgets.dart';

/// A Station Master's "Request" form for one saved record: the record as it
/// is (read only), the status it should have, a replacement driver or pool
/// vehicle where that status needs one, and a reason. Nothing changes until
/// the admin approves it. Pops with true once sent.
class ChangeRequestScreen extends StatefulWidget {
  const ChangeRequestScreen({
    super.key,
    required this.title,
    required this.facts,
    required this.currentStatusId,
    required this.currentStatusName,
    required this.statuses,
    required this.extraStatusIds,
    required this.extraLabel,
    required this.extraHint,
    required this.extraOptions,
    required this.initialExtraId,
    required this.send,
  });

  /// The driver's name or the vehicle number.
  final String title;

  /// Label/value pairs of the saved record (date, station, ...).
  final List<MapEntry<String, String>> facts;
  final int currentStatusId;
  final String currentStatusName;
  final List<IdName> statuses;

  /// Statuses that need the extra choice (Replace; Under maintanance / Inspection).
  final List<int> extraStatusIds;
  final String extraLabel;
  final String extraHint;
  final List<IdName> extraOptions;
  final int? initialExtraId;

  /// Sends the request; returns the portal's message.
  final Future<String> Function(int statusId, int? extraId, String reason) send;

  @override
  State<ChangeRequestScreen> createState() => _ChangeRequestScreenState();
}

class _ChangeRequestScreenState extends State<ChangeRequestScreen> {
  int? _statusId;
  late int? _extraId = widget.initialExtraId;
  final TextEditingController _reason = TextEditingController();
  bool _sending = false;
  Map<String, String> _errors = {};

  bool get _needsExtra => _statusId != null && widget.extraStatusIds.contains(_statusId);

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final statusId = _statusId;
    final errors = <String, String>{};
    if (statusId == null) errors['status_id'] = 'Choose the new status.';
    if (_reason.text.trim().isEmpty) errors['reason'] = 'Please give a reason for the change.';
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }

    final ok = await confirmDialog(
      context,
      title: 'Send request?',
      message: 'Send this change to the admin? The record changes only when the admin approves it.',
      confirmLabel: 'Send',
    );
    if (!ok || !mounted) return;

    setState(() {
      _sending = true;
      _errors = {};
    });
    try {
      final message = await widget.send(statusId!, _needsExtra ? _extraId : null, _reason.text.trim());
      if (!mounted) return;
      showMessage(context, message);
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      final fieldErrors = <String, String>{};
      e.fieldErrors.forEach((key, messages) {
        if (messages.isEmpty) return;
        if (key == 'replacement_driver_id' || key == 'pool_id') {
          fieldErrors['extra'] = messages.first;
        } else {
          fieldErrors[key] = messages.first;
        }
      });
      setState(() => _errors = fieldErrors);
      if (fieldErrors.isEmpty) showMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusError = _errors['status_id'] ?? _errors['date'];

    return Scaffold(
      appBar: AppBar(title: const Text('Request a change')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Saved attendance', style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                children: [
                  LabeledValue(label: 'Name', value: widget.title, trailing: StatusChip(widget.currentStatusName)),
                  for (final fact in widget.facts) LabeledValue(label: fact.key, value: fact.value),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text('Change it to', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          StatusChoice(
            statuses: widget.statuses,
            selectedId: _statusId,
            onChanged: _sending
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
          if (_needsExtra) ...[
            const SizedBox(height: 20),
            SelectField(
              label: widget.extraLabel,
              hint: widget.extraHint,
              value: _extraId,
              options: widget.extraOptions,
              errorText: _errors['extra'],
              onChanged: (value) => setState(() => _extraId = value),
            ),
          ],
          const SizedBox(height: 20),
          TextField(
            controller: _reason,
            maxLines: 3,
            maxLength: 1000,
            enabled: !_sending,
            onChanged: (_) {
              if (_errors.containsKey('reason')) setState(() => _errors.remove('reason'));
            },
            decoration: InputDecoration(
              labelText: 'Reason',
              hintText: 'Why should this be changed?',
              border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
              errorText: _errors['reason'],
            ),
          ),
          const SizedBox(height: 8),
          const ApprovalNotice(message: 'The admin will approve or reject this. You can follow it under My Requests.'),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _sending ? null : _submit,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            icon: _sending
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send_outlined),
            label: const Text('Send to admin'),
          ),
        ),
      ),
    );
  }
}

/// The bottom bar a Station Master sees on a record instead of Edit and Delete.
class RequestBar extends StatelessWidget {
  const RequestBar({super.key, required this.pending, required this.onRequest});

  final bool pending;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton.icon(
          onPressed: pending ? null : onRequest,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          icon: Icon(pending ? Icons.hourglass_top : Icons.send_outlined),
          label: Text(pending ? 'Waiting for approval' : 'Request'),
        ),
      ),
    );
  }
}
