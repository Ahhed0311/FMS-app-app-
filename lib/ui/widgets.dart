import 'package:flutter/material.dart';

import '../core/format.dart';
import '../models/models.dart';
import 'theme.dart';

/// Colour for an attendance status, by name, so new statuses still get one.
Color statusColor(String name) {
  final key = name.toLowerCase().trim();
  if (key == 'present') return const Color(0xFF2E7D32);
  if (key == 'absent') return const Color(0xFFC62828);
  if (key == 'off' || key == 'off day') return const Color(0xFF546E7A);
  if (key == 'leave') return const Color(0xFFEF6C00);
  if (key == 'replace') return const Color(0xFFB8860B);
  if (key.startsWith('under')) return const Color(0xFF6D4C41);
  if (key == 'inspection') return const Color(0xFF6A1B9A);
  return const Color(0xFF757575);
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.name, {super.key, this.dense = false});

  final String name;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(name);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 10, vertical: dense ? 2 : 4),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        name,
        style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: dense ? 11 : 12),
      ),
    );
  }
}

/// A small grey pill for secondary facts, e.g. a driver's employment status.
class InfoPill extends StatelessWidget {
  const InfoPill(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text, style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
    );
  }
}

class SummaryTile extends StatelessWidget {
  const SummaryTile({super.key, required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          child: Column(
            children: [
              Text(
                value,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: color ?? theme.colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(label, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

/// Label above value, for detail pages.
class LabeledValue extends StatelessWidget {
  const LabeledValue({super.key, required this.label, required this.value, this.trailing});

  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 2),
                Text(value, style: theme.textTheme.bodyLarge),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class ErrorPanel extends StatelessWidget {
  const ErrorPanel({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 48, color: theme.colorScheme.error),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Try again')),
            ],
          ],
        ),
      ),
    );
  }
}

class EmptyPanel extends StatelessWidget {
  const EmptyPanel({super.key, required this.message, this.icon = Icons.inbox_outlined});

  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: theme.colorScheme.outline),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

void showMessage(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final scheme = Theme.of(context).colorScheme;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? scheme.error : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'OK',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final scheme = Theme.of(dialogContext).colorScheme;
      return AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
          FilledButton(
            style: destructive ? FilledButton.styleFrom(backgroundColor: scheme.error) : null,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

/// Bottom sheet with a checkbox list; returns the new selection, or null if dismissed.
Future<Set<int>?> pickMany(
  BuildContext context, {
  required String title,
  required List<IdName> options,
  required Set<int> selected,
}) {
  return showModalBottomSheet<Set<int>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) {
      final working = Set<int>.of(selected);
      return StatefulBuilder(
        builder: (context, setSheetState) {
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
                    child: Row(
                      children: [
                        Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
                        TextButton(
                          onPressed: () => setSheetState(working.clear),
                          child: const Text('Clear'),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final option in options)
                          CheckboxListTile(
                            value: working.contains(option.id),
                            title: Text(option.name),
                            onChanged: (checked) => setSheetState(() {
                              if (checked == true) {
                                working.add(option.id);
                              } else {
                                working.remove(option.id);
                              }
                            }),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => Navigator.of(sheetContext).pop(working),
                        child: const Text('Apply'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

/// Month and year picker; months after [last] cannot be chosen.
Future<DateTime?> pickMonth(BuildContext context, {required DateTime initial, required DateTime last}) {
  return showDialog<DateTime>(
    context: context,
    builder: (dialogContext) {
      var year = initial.year;
      return StatefulBuilder(
        builder: (context, setDialogState) {
          final theme = Theme.of(context);
          return AlertDialog(
            title: Row(
              children: [
                IconButton(
                  onPressed: () => setDialogState(() => year--),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(child: Text('$year', textAlign: TextAlign.center)),
                IconButton(
                  onPressed: year >= last.year ? null : () => setDialogState(() => year++),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            content: SizedBox(
              width: 300,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (var month = 1; month <= 12; month++)
                    Builder(builder: (context) {
                      final value = DateTime(year, month);
                      final enabled = !value.isAfter(DateTime(last.year, last.month));
                      final selected = year == initial.year && month == initial.month;
                      return SizedBox(
                        width: 84,
                        child: selected
                            ? FilledButton(
                                onPressed: () => Navigator.of(dialogContext).pop(value),
                                child: Text(monthLabel(value).substring(0, 3)),
                              )
                            : OutlinedButton(
                                onPressed: enabled ? () => Navigator.of(dialogContext).pop(value) : null,
                                child: Text(
                                  monthLabel(value).substring(0, 3),
                                  style: TextStyle(color: enabled ? null : theme.disabledColor),
                                ),
                              ),
                      );
                    }),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Cancel')),
            ],
          );
        },
      );
    },
  );
}

/// A date shown as a tappable field.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.errorText,
  });

  final String label;
  final DateTime? value;
  final VoidCallback? onTap;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          errorText: errorText,
          border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
          isDense: true,
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 20),
        ),
        child: Text(value == null ? 'Select date' : displayDate(value!)),
      ),
    );
  }
}

/// A dropdown that lets the user clear the choice. Uses DropdownButton (not
/// the form field) so the shown value always follows [value].
class SelectField extends StatelessWidget {
  const SelectField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hint = 'Select',
    this.errorText,
    this.disabledIds = const {},
    this.disabledSuffix = '',
  });

  final String label;
  final int? value;
  final List<IdName> options;
  final ValueChanged<int?>? onChanged;
  final String hint;
  final String? errorText;
  final Set<int> disabledIds;
  final String disabledSuffix;

  @override
  Widget build(BuildContext context) {
    final current = options.any((option) => option.id == value) ? value : null;
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        errorText: errorText,
        border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
        isDense: true,
        contentPadding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int?>(
          value: current,
          isExpanded: true,
          isDense: true,
          hint: Text(hint),
          onChanged: onChanged,
          items: [
            DropdownMenuItem<int?>(value: null, child: Text(hint)),
            for (final option in options)
              DropdownMenuItem<int?>(
                value: option.id,
                enabled: !disabledIds.contains(option.id),
                child: Text(
                  disabledIds.contains(option.id) ? '${option.name}$disabledSuffix' : option.name,
                  overflow: TextOverflow.ellipsis,
                  style: disabledIds.contains(option.id) ? TextStyle(color: Theme.of(context).disabledColor) : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The status buttons of a marking row: tap to choose, tap again to clear.
class StatusChoice extends StatelessWidget {
  const StatusChoice({super.key, required this.statuses, required this.selectedId, required this.onChanged});

  final List<IdName> statuses;
  final int? selectedId;
  final ValueChanged<int?>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final status in statuses)
          ChoiceChip(
            label: Text(status.name),
            selected: selectedId == status.id,
            visualDensity: VisualDensity.compact,
            selectedColor: statusColor(status.name).withAlpha(60),
            labelStyle: selectedId == status.id
                ? TextStyle(color: statusColor(status.name), fontWeight: FontWeight.w700)
                : null,
            onSelected: onChanged == null ? null : (on) => onChanged!(on ? status.id : null),
          ),
      ],
    );
  }
}

/// A yellow note: what is sent now only takes effect when the admin approves.
class ApprovalNotice extends StatelessWidget {
  const ApprovalNotice({super.key, required this.message, this.icon = Icons.hourglass_top});

  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFFFFF4D6);
    const foreground = Color(0xFF6D4C00);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: foreground),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: const TextStyle(color: foreground))),
        ],
      ),
    );
  }
}

/// Shown on a row that was already sent to the admin and is waiting.
class WaitingForApproval extends StatelessWidget {
  const WaitingForApproval({super.key});

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Icon(Icons.hourglass_top, size: 18, color: Color(0xFFB8860B)),
        SizedBox(width: 6),
        Flexible(
          child: Text(
            'Waiting for approval',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Color(0xFF6D4C00), fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

/// Pending / Approved / Rejected.
class RequestStatusChip extends StatelessWidget {
  const RequestStatusChip(this.status, {super.key});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (Color color, String label) = switch (status) {
      'approved' => (const Color(0xFF2E7D32), 'Approved'),
      'rejected' => (const Color(0xFFC62828), 'Rejected'),
      _ => (const Color(0xFFB8860B), 'Waiting'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}


/// The Formula One logo on a white rounded tile, so its red letters still show
/// on the red header.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.width = 150});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: width * 0.09, vertical: width * 0.06),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(width * 0.1),
        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 16, offset: Offset(0, 6))],
      ),
      child: Image.asset(
        Brand.logoAsset,
        width: width,
        height: width * 58 / 201,
        fit: BoxFit.contain,
        semanticLabel: 'Formula One',
        errorBuilder: (context, error, stack) => SizedBox(
          width: width,
          height: width * 58 / 201,
          child: const Center(
            child: Text('FORMULA ONE', style: TextStyle(color: Brand.red, fontWeight: FontWeight.w800)),
          ),
        ),
      ),
    );
  }
}

/// The red band at the top of the home and sign-in screens, rounded at the bottom.
class RedBand extends StatelessWidget {
  const RedBand({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 16, 20, 28)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Brand.red,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: SafeArea(bottom: false, child: Padding(padding: padding, child: child)),
    );
  }
}

/// The module tabs under a red app bar: a white pill on a darker track.
class BrandTabBar extends StatelessWidget implements PreferredSizeWidget {
  const BrandTabBar({super.key, required this.tabs});

  final List<Widget> tabs;

  @override
  Size get preferredSize => const Size.fromHeight(70);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0x26000000),
        borderRadius: BorderRadius.circular(999),
      ),
      child: TabBar(
        tabs: tabs,
        splashBorderRadius: BorderRadius.circular(999),
      ),
    );
  }
}
