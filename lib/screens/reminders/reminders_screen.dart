import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/reminder.dart';
import '../../providers/bot_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../theme.dart';
import '../../widgets/date_tile.dart';
import '../../widgets/motion.dart';
import '../../widgets/pocket.dart';
import '../account/account_screen.dart';
import '../shell.dart' show tabProvider;
import 'reminder_form_screen.dart';

/// Reminders tab (AGENTS.md 7.2): upcoming first, overdue highlighted, done at
/// the bottom.
class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(remindersProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reminders'),
        actions: const [AccountButton()],
      ),
      body: TabReveal(
        tab: 2,
        child: reminders.when(
          loading: () => const PocketLoader(),
          error: (e, _) => const Center(
            child: Text('Reminders load nahi hue. App restart karo.'),
          ),
          data: (list) {
            final now = DateTime.now();
            final sorted = sortForList(list, now);
            return Column(
              children: [
                Expanded(
                  child: AnimatedRows<Reminder>(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    items: sorted,
                    keyOf: (r) => (r.id, r.done),
                    header: Rise(
                      0,
                      child: Column(
                        children: [
                          _Week(reminders: list, now: now),
                          _Header(
                            next: sorted.where((r) => !r.done).firstOrNull,
                            now: now,
                          ),
                        ],
                      ),
                    ),
                    row: (r, i) => Rise(
                      i + 1,
                      child: _ReminderTile(
                        reminder: r,
                        index: i,
                        status: statusOf(r, now),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
                  child: Pressable(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                      ),
                      onPressed: () => _openForm(context),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add reminder'),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

void _openForm(BuildContext context, [Reminder? r]) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => ReminderFormScreen(reminder: r)));

/// The next 7 days. A busy day is filled in; tapping a day adds a reminder.
class _Week extends StatelessWidget {
  const _Week({required this.reminders, required this.now});
  final List<Reminder> reminders;
  final DateTime now;
  static const _names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            if (DateTime(now.year, now.month, now.day + i) case final day)
              Expanded(
                child: _day(
                  context,
                  day,
                  reminders
                      .where(
                        (r) => !r.done && DateUtils.isSameDay(r.dueAt, day),
                      )
                      .length,
                  i,
                  colors,
                  text,
                ),
              ),
        ],
      ),
    );
  }

  Widget _day(
    BuildContext context,
    DateTime day,
    int due,
    int i,
    Palette colors,
    TextTheme text,
  ) {
    final busy = due > 0;
    final fill = busy
        ? (i < 2 ? colors.stitch : colors.pocket)
        : colors.panel.withValues(alpha: 0);
    final on = busy ? (i < 2 ? colors.ink : colors.onPocket) : colors.text;
    return Semantics(
      button: true,
      label:
          '${_names[day.weekday - 1]} ${day.day}, '
          '${busy ? '$due due' : 'nothing due'}. Add reminder',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => ReminderFormScreen(day: day)),
        ),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: FlipIn(
            i,
            child: Column(
              children: [
                FittedBox(
                  child: Text(
                    i == 0 ? 'Aaj' : _names[day.weekday - 1],
                    style: text.bodySmall?.copyWith(color: colors.muted),
                  ),
                ),
                const SizedBox(height: 4),
                AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 400),
                  curve: Curves.easeOut,
                  height: 42,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(busy ? 14 : 21),
                    border: Border.all(color: busy ? fill : colors.line),
                  ),
                  child: FittedBox(
                    child: Text(
                      '${day.day}',
                      style: text.titleMedium?.copyWith(color: on),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                // One dot for each deadline, at most three.
                SizedBox(
                  height: 5,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var d = 0; d < math.min(due, 3); d++)
                        Container(
                          width: 5,
                          height: 5,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            color: colors.text,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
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

/// What is due first, with the pocket keeping an eye on it.
class _Header extends ConsumerWidget {
  const _Header({required this.next, required this.now});
  final Reminder? next;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final budget = ref.watch(snapshotProvider).value;
    final pocket = SizedBox(
      width: 116,
      child: Pocket(
        mood: budget == null ? PocketMood.happy : pocketMood(budget),
        alive: ref.watch(tabProvider) == 2,
      ),
    );
    if (next == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 56),
        child: Column(
          children: [
            pocket,
            const SizedBox(height: 24),
            const Text(
              'Koi deadline nahi abhi. Add one below.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }
    final when = deadlineLabel(next!.dueAt, now);
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sab se pehle',
                  style: text.bodyLarge?.copyWith(color: context.colors.muted),
                ),
                Text(
                  next!.title,
                  style: text.headlineMedium,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  when.endsWith('din') ? '$when mein' : when,
                  style: text.headlineMedium?.copyWith(
                    color: when == 'Late'
                        ? context.colors.alert
                        : context.colors.pocket,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          pocket,
        ],
      ),
    );
  }
}

class _ReminderTile extends ConsumerStatefulWidget {
  const _ReminderTile({
    required this.reminder,
    required this.status,
    required this.index,
  });
  final int index;
  final Reminder reminder;
  final ReminderStatus status;
  @override
  ConsumerState<_ReminderTile> createState() => _ReminderTileState();
}

class _ReminderTileState extends ConsumerState<_ReminderTile> {
  /// Shown at once, while the row is already on its way to its new place.
  late bool _done = widget.reminder.done;

  Future<void> _toggle() async {
    setState(() => _done = !_done);
    if (_done) HapticFeedback.lightImpact();
    try {
      await ref
          .read(remindersProvider.notifier)
          .setDone(widget.reminder, _done);
    } catch (_) {
      if (!mounted) return;
      setState(() => _done = widget.reminder.done);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Save nahi hua. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.reminder;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final quiet = text.bodySmall?.copyWith(color: context.colors.muted);
    final (label, color) = switch (widget.status) {
      ReminderStatus.overdue => ('Overdue', scheme.error),
      ReminderStatus.dueSoon => ('Due soon', scheme.tertiary),
      ReminderStatus.done => ('Done', context.colors.muted),
      ReminderStatus.upcoming => (null, null),
    };
    final tile = Pressable(
      child: Material(
        color: r.done ? Colors.transparent : context.colors.panel,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openForm(context, r),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: r.done ? 2 : 12,
            ),
            child: Row(
              children: [
                if (!r.done) ...[
                  FlipIn(widget.index, child: DateTile(due: r.dueAt)),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.title,
                        style: r.done
                            ? text.bodyLarge?.copyWith(
                                color: context.colors.muted,
                                decoration: TextDecoration.lineThrough,
                              )
                            : text.titleMedium,
                      ),
                      if (!r.done) ...[
                        Row(
                          children: [
                            Icon(
                              kindIcon(r.kind),
                              size: 16,
                              color: context.colors.muted,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                Reminder.kindLabels[r.kind] ?? r.kind,
                                style: quiet,
                              ),
                            ),
                          ],
                        ),
                        Text(formatDue(r.dueAt), style: quiet),
                      ],
                      if (label != null)
                        Text(
                          label,
                          style: text.bodySmall?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _DoneButton(title: r.title, done: _done, onTap: _toggle),
              ],
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: r.done
          ? tile
          : Dismissible(
              key: ValueKey(r.id),
              direction: DismissDirection.startToEnd,
              // Springs back; the row then moves down to the done ones itself.
              confirmDismiss: (_) async {
                if (!_done) await _toggle();
                return false;
              },
              background: Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 22),
                decoration: BoxDecoration(
                  color: context.colors.pocket,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  Icons.check_rounded,
                  size: 32,
                  color: context.colors.onPocket,
                ),
              ),
              child: tile,
            ),
    );
  }
}

/// A round button whose check draws itself.
class _DoneButton extends StatelessWidget {
  const _DoneButton({
    required this.title,
    required this.done,
    required this.onTap,
  });
  final String title;
  final bool done;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    checked: done,
    child: IconButton(
      tooltip: done ? 'Mark $title not done' : 'Mark $title done',
      onPressed: onTap,
      icon: TweenAnimationBuilder<double>(
        tween: Tween(end: done ? 1 : 0),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 420),
        curve: Curves.easeOut,
        builder: (_, t, _) => CustomPaint(
          size: const Size.square(36),
          painter: _CheckPainter(t, context.colors),
        ),
      ),
    ),
  );
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter(this.t, this.colors);
  final Palette colors;
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    canvas.drawCircle(
      centre,
      size.width / 2 - 1,
      Paint()
        ..color = colors.muted
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    if (t == 0) return;
    // Threads fly off as it pops; gone again once it is at rest.
    if (t < 1) {
      final thread = Paint()
        ..color = colors.rivet.withValues(alpha: 1 - t)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 8; i++) {
        final way = Offset.fromDirection(i * math.pi / 4);
        final from = size.width * (.5 + .35 * t);
        canvas.drawLine(
          centre + way * from,
          centre + way * (from + 7 * (1 - t)),
          thread,
        );
      }
    }
    canvas.drawCircle(
      centre,
      size.width / 2 * (t < .6 ? t / .6 * 1.12 : 1.12 - .12 * (t - .6) / .4),
      Paint()..color = colors.pocket,
    );
    final check = Path()
      ..moveTo(size.width * .29, size.height * .52)
      ..lineTo(size.width * .44, size.height * .66)
      ..lineTo(size.width * .72, size.height * .36);
    final line = check.computeMetrics().first;
    canvas.drawPath(
      line.extractPath(0, line.length * t),
      Paint()
        ..color = colors.onPocket
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) => t != old.t || colors != old.colors;
}
