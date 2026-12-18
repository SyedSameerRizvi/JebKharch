import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/reminder.dart';
import '../../providers/reminders_provider.dart';
import '../../theme.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/motion.dart';

IconData kindIcon(String kind) => switch (kind) {
  'assignment' => Icons.menu_book_rounded,
  'bill' => Icons.receipt_long_rounded,
  _ => Icons.push_pin_rounded,
};

/// Add or edit one reminder. Saving schedules/reschedules its notification.
class ReminderFormScreen extends ConsumerStatefulWidget {
  const ReminderFormScreen({super.key, this.reminder, this.day});
  final Reminder? reminder;

  /// A new reminder starts on this day, at 11:59 PM.
  final DateTime? day;

  @override
  ConsumerState<ReminderFormScreen> createState() => _ReminderFormState();
}

class _ReminderFormState extends ConsumerState<ReminderFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.reminder?.title);
  late String _kind = widget.reminder?.kind ?? 'assignment';
  late DateTime _due = widget.reminder?.dueAt ?? _night();
  late int _lead = widget.reminder?.remindBeforeMin ?? _firstLead();
  bool _saving = false;

  DateTime _night() {
    final n = DateTime.now();
    final d = widget.day ?? DateTime(n.year, n.month, n.day + 1);
    return DateTime(d.year, d.month, d.day, 23, 59);
  }

  /// 1 day before, or less when that moment has already passed.
  int _firstLead() => const [1440, 180, 60].firstWhere(
    (m) => _due.subtract(Duration(minutes: m)).isAfter(DateTime.now()),
    orElse: () => 0,
  );

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _due.isBefore(now) ? now : _due,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_due),
    );
    if (time == null) return;
    setState(() {
      _due = DateTime(date.year, date.month, date.day, time.hour, time.minute);
      // A time that has passed would never notify.
      final at = _due.subtract(Duration(minutes: _lead));
      if (_lead != Reminder.demoLead && !at.isAfter(DateTime.now())) {
        _lead = _firstLead();
      }
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final old = widget.reminder;
    // Past due dates are rejected, except leaving an existing one unchanged.
    if (!_due.isAfter(DateTime.now()) && _due != old?.dueAt) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Due date guzar chuki hai. Pick a future time.'),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    final r = (old ?? Reminder(title: '', dueAt: _due)).copyWith(
      title: _title.text.trim(),
      kind: _kind,
      dueAt: _due,
      remindBeforeMin: _lead,
    );
    try {
      await ref.read(remindersProvider.notifier).save(r);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Save nahi hua. Try again.')),
      );
    }
  }

  Future<void> _delete() async {
    final r = widget.reminder!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Delete reminder?'),
        content: Text(r.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(remindersProvider.notifier).delete(r);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Delete nahi hua. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final demo = ref.watch(demoModeProvider) || _lead == Reminder.demoLead;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.reminder == null ? 'New reminder' : 'Edit reminder'),
      ),
      body: PageReveal(
        child: Form(
          key: _form,
          // Not a ListView: it drops off-screen fields, and validate() skips them.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Rise(
                  0,
                  child: LabeledField(
                    'What is due?',
                    child: TextFormField(
                      controller: _title,
                      decoration: const InputDecoration(
                        hintText: 'OS assignment',
                        prefixIcon: Icon(Icons.edit_rounded),
                      ),
                      buildCounter: nearLimitCounter,
                      maxLength: 80,
                      textCapitalization: TextCapitalization.sentences,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Title likho pehle'
                          : null,
                    ),
                  ),
                ),
                Rise(
                  1,
                  child: LabeledField(
                    'Type',
                    child: SegmentedButton<String>(
                      showSelectedIcon: false,
                      expandedInsets: EdgeInsets.zero,
                      style: SegmentedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        side: BorderSide(color: context.colors.line),
                      ),
                      segments: [
                        for (final e in Reminder.kindLabels.entries)
                          ButtonSegment(
                            value: e.key,
                            // One line at any text size.
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                children: [
                                  Icon(kindIcon(e.key), size: 24),
                                  const SizedBox(height: 4),
                                  Text(e.value),
                                ],
                              ),
                            ),
                          ),
                      ],
                      selected: {_kind},
                      onSelectionChanged: (s) =>
                          setState(() => _kind = s.first),
                    ),
                  ),
                ),
                Rise(
                  2,
                  child: LabeledField(
                    'Due',
                    child: Semantics(
                      button: true,
                      child: InkWell(
                        onTap: _pickDue,
                        borderRadius: BorderRadius.circular(20),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.event_rounded),
                            suffixIcon: Icon(Icons.chevron_right_rounded),
                          ),
                          child: Text(
                            formatDue(_due),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Rise(
                  3,
                  child: LabeledField(
                    'Remind me',
                    child: DropdownButtonFormField<int>(
                      key: ValueKey(_lead), // it only reads initialValue once
                      initialValue: _lead,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.notifications_none_rounded),
                      ),
                      items: [
                        for (final e in Reminder.leadLabels.entries)
                          DropdownMenuItem(value: e.key, child: Text(e.value)),
                        if (demo)
                          const DropdownMenuItem(
                            value: Reminder.demoLead,
                            child: Text('In 1 minute (demo)'),
                          ),
                      ],
                      onChanged: (v) => setState(() => _lead = v ?? _lead),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Rise(
                  4,
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Saving…' : 'Save'),
                  ),
                ),
                if (widget.reminder != null)
                  Rise(
                    4,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                      onPressed: _saving ? null : _delete,
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('Delete reminder'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
