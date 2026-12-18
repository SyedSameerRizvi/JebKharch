import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/reminder.dart';
import '../../providers/reminders_provider.dart';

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
  late int _lead = widget.reminder?.remindBeforeMin ?? 1440;
  bool _saving = false;

  DateTime _night() {
    final n = DateTime.now();
    final d = widget.day ?? DateTime(n.year, n.month, n.day + 1);
    return DateTime(d.year, d.month, d.day, 23, 59);
  }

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
    setState(
      () => _due = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ),
    );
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
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(
                labelText: 'What is due?',
                hintText: 'OS assignment',
              ),
              maxLength: 80,
              textCapitalization: TextCapitalization.sentences,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Title likho pehle' : null,
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: [
                for (final e in Reminder.kindLabels.entries)
                  ButtonSegment(value: e.key, label: Text(e.value)),
              ],
              selected: {_kind},
              onSelectionChanged: (s) => setState(() => _kind = s.first),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: const Text('Due'),
              subtitle: Text(formatDue(_due)),
              trailing: const Icon(Icons.edit_calendar),
              onTap: _pickDue,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _lead,
              decoration: const InputDecoration(labelText: 'Remind me'),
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
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Save'),
            ),
            if (widget.reminder != null)
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                onPressed: _saving ? null : _delete,
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Delete reminder'),
              ),
          ],
        ),
      ),
    );
  }
}
