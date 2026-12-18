import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../bot/snapshot.dart';
import '../models/category.dart';
import '../theme.dart';

enum PocketMood { happy, worried, broke, waiting }

PocketMood pocketMood(BotSnapshot s) => s.allowance <= 0
    ? PocketMood.waiting
    : s.overBy > 0
    ? PocketMood.broke
    : (s.pctOf(s.total) ?? 0) >= 60
    ? PocketMood.worried
    : PocketMood.happy;

/// Rupee values stay integers throughout interpolation.
class RupeeTween extends Tween<int> {
  RupeeTween({required int begin, required int end})
    : super(begin: begin, end: end);
  @override
  int lerp(double t) =>
      begin! + ((end! - begin!) * (t * 10000).round()) ~/ 10000;
}

class CountingRupees extends StatelessWidget {
  const CountingRupees(this.value, {super.key, this.style});
  final int value;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) => Semantics(
    label: formatRs(value),
    excludeSemantics: true,
    child: TweenAnimationBuilder<int>(
      tween: RupeeTween(begin: value, end: value),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (_, amount, _) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          formatRs(amount),
          style: style ?? Theme.of(context).textTheme.displayMedium,
        ),
      ),
    ),
  );
}

class Pocket extends StatefulWidget {
  const Pocket({
    super.key,
    this.mood = PocketMood.happy,
    this.label = 'JebKharch pocket',
    this.waiting = false,
  });
  final PocketMood mood;
  final String label;
  final bool waiting;
  @override
  State<Pocket> createState() => _PocketState();
}

class _PocketState extends State<Pocket> with TickerProviderStateMixin {
  late final _morph = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  late final _look = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late double _from = _value(widget.mood), _to = _from;
  static double _value(PocketMood m) => switch (m) {
    PocketMood.broke => 2,
    PocketMood.worried => 1,
    _ => 0,
  };
  void _sync() {
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (_to != _value(widget.mood)) {
      _from =
          _from + (_to - _from) * Curves.easeOutCubic.transform(_morph.value);
      _to = _value(widget.mood);
      if (reduced) {
        _morph.value = 1;
      } else {
        _morph.forward(from: 0);
      }
    }
    if (widget.waiting && !reduced && TickerMode.valuesOf(context).enabled) {
      if (!_look.isAnimating) _look.repeat(reverse: true);
    } else {
      _look.stop();
      _look.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(Pocket old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _morph.dispose();
    _look.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    image: true,
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: AspectRatio(
          aspectRatio: 342 / 250,
          child: CustomPaint(painter: PocketPainter(_morph, _look, _from, _to)),
        ),
      ),
    ),
  );
}

class PocketPainter extends CustomPainter {
  PocketPainter(this.morph, this.look, this.from, this.to)
    : super(repaint: Listenable.merge([morph, look]));
  final Animation<double> morph, look;
  final double from, to;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 342, size.height / 250);
    final mood =
        from + (to - from) * Curves.easeOutCubic.transform(morph.value);
    final red = (mood - 1).clamp(0.0, 1.0);
    final fill = Paint()
      ..color = Color.lerp(PocketColors.mint, PocketColors.coral, red)!;
    final shade = Paint()
      ..color = Color.lerp(
        PocketColors.deepMint,
        PocketColors.coralShade,
        red,
      )!;
    final line = Paint()
      ..color = PocketColors.ink
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(8, 8)
        ..lineTo(334, 8)
        ..lineTo(327, 168)
        ..cubicTo(326, 190, 315, 200, 295, 208)
        ..lineTo(171, 246)
        ..lineTo(47, 208)
        ..cubicTo(27, 200, 16, 190, 15, 168)
        ..close(),
      fill,
    );
    canvas.drawPath(
      Path()
        ..moveTo(334, 8)
        ..lineTo(327, 168)
        ..cubicTo(326, 190, 315, 200, 295, 208)
        ..lineTo(171, 246)
        ..lineTo(171, 237)
        ..lineTo(283, 200)
        ..cubicTo(303, 192, 311, 183, 312, 163)
        ..lineTo(318, 8)
        ..close(),
      shade,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(2, 2, 338, 44),
        const Radius.circular(9),
      ),
      shade,
    );
    void stitch(Path path) {
      for (final metric in path.computeMetrics()) {
        for (double d = 0; d < metric.length; d += 19) {
          canvas.drawPath(
            metric.extractPath(d, math.min(d + 11, metric.length)),
            line,
          );
        }
      }
    }

    stitch(
      Path()
        ..moveTo(14, 35)
        ..lineTo(328, 35),
    );
    stitch(
      Path()
        ..moveTo(28, 60)
        ..lineTo(33, 166)
        ..quadraticBezierTo(34, 187, 53, 192)
        ..lineTo(171, 230)
        ..lineTo(289, 192)
        ..quadraticBezierTo(308, 187, 309, 166)
        ..lineTo(314, 60),
    );
    final eye = Paint()..color = PocketColors.ink;
    final eyeHeight = 30 - mood * 7;
    for (final x in [122.0, 205.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            x + look.value * 4,
            88 + (30 - eyeHeight) / 2,
            15,
            eyeHeight,
          ),
          const Radius.circular(8),
        ),
        eye,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(146, 134 + red * 14)
        ..quadraticBezierTo(171, 160 - mood * 20, 196, 134 + red * 14),
      line..strokeWidth = 8,
    );
  }

  @override
  bool shouldRepaint(PocketPainter old) => from != old.from || to != old.to;
}

class PocketGauge extends StatelessWidget {
  const PocketGauge({super.key, required this.snapshot});
  final BotSnapshot snapshot;
  @override
  Widget build(BuildContext context) {
    final s = snapshot;
    final mood = pocketMood(s);
    final over = mood == PocketMood.broke;
    final days = s.daysLeft == 1 ? 'Aakhri din' : '${s.daysLeft} din baaki';
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: s.allowance == 0
          ? 'Allowance set nahi hai'
          : '${over ? 'Budget se upar' : 'Aaj ka limit'} ${formatRs(over ? s.overBy : s.dailyLimit)}, $days',
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final large = MediaQuery.textScalerOf(context).scale(16) > 24;
          final top = large ? 180.0 : 116.0;
          return SizedBox(
            height: top + width * 250 / 342,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedPositioned(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 600),
                  curve: Curves.easeOutCubic,
                  left: 18,
                  right: 18,
                  top: over
                      ? top + 30
                      : s.allowance == 0
                      ? top
                      : 12 * (1 - (s.free / s.allowance).clamp(0, 1)),
                  child: AnimatedOpacity(
                    opacity: over || s.allowance == 0 ? 0 : 1,
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 300),
                    child: Transform.rotate(
                      angle: large ? 0 : -.045,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 45),
                        decoration: BoxDecoration(
                          color: PocketColors.note,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: PocketColors.noteEdge,
                            width: 2,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 20,
                              children: [
                                Text(
                                  'Aaj ka limit',
                                  style: text.bodyMedium?.copyWith(
                                    color: PocketColors.ink,
                                  ),
                                ),
                                Text(
                                  days,
                                  style: text.bodySmall?.copyWith(
                                    color: PocketColors.ink,
                                  ),
                                ),
                              ],
                            ),
                            CountingRupees(
                              s.dailyLimit,
                              style: text.displayLarge?.copyWith(
                                color: PocketColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (over)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Budget se upar',
                          style: text.bodyLarge?.copyWith(
                            color: PocketColors.coral,
                          ),
                        ),
                        CountingRupees(
                          s.overBy,
                          style: text.displayMedium?.copyWith(
                            color: PocketColors.coral,
                          ),
                        ),
                      ],
                    ),
                  ),
                Positioned(
                  top: top,
                  left: 0,
                  right: 0,
                  child: Pocket(mood: mood),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

