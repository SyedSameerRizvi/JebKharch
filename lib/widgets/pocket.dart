import 'dart:async';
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
  const CountingRupees(this.value, {super.key, this.style, this.from});
  final int value;

  /// Counts up from here the first time it is shown.
  final int? from;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) => Semantics(
    label: formatRs(value),
    excludeSemantics: true,
    child: TweenAnimationBuilder<int>(
      tween: RupeeTween(begin: from ?? value, end: value),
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
    this.label = 'Jebby the pocket',
    this.waiting = false,
    this.alive = false,
    this.shy = false,
  });
  final PocketMood mood;
  final String label;
  final bool waiting;

  /// Blinks now and then, and squishes when tapped.
  final bool alive;

  /// Shuts its eyes, such as while a password is typed.
  final bool shy;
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
  late final _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 110),
    value: widget.shy ? 1 : 0,
  );
  late final _squish = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );
  Timer? _nextBlink;
  late double _from = _value(widget.mood), _to = _from;
  static double _value(PocketMood m) => switch (m) {
    PocketMood.broke => 2,
    PocketMood.worried => 1,
    _ => 0,
  };

  /// A timer between blinks, so nothing animates while the face rests.
  void _scheduleBlink() {
    _nextBlink?.cancel();
    if (!widget.alive ||
        widget.shy ||
        MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    _nextBlink = Timer(
      Duration(milliseconds: 2600 + math.Random().nextInt(2400)),
      () async {
        if (!mounted) return;
        if (TickerMode.valuesOf(context).enabled) {
          await _blink.forward().orCancel.catchError((_) {});
          if (!mounted) return;
          if (!widget.shy) {
            await _blink.reverse().orCancel.catchError((_) {});
          }
        }
        if (mounted) _scheduleBlink();
      },
    );
  }

  void _poke() {
    if (!MediaQuery.disableAnimationsOf(context)) _squish.forward(from: 0);
  }

  void _sync() {
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (_to != _value(widget.mood)) {
      _from =
          _from + (_to - _from) * Curves.easeOutCubic.transform(_morph.value);
      _to = _value(widget.mood);
      if (_to == 2 && !reduced) _shake.forward(from: 0);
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
    _scheduleBlink();
  }

  @override
  void didUpdateWidget(Pocket old) {
    super.didUpdateWidget(old);
    _sync();
    if (old.shy != widget.shy) {
      widget.shy ? _blink.forward() : _blink.reverse();
    }
    if (old.alive != widget.alive || old.shy != widget.shy) _scheduleBlink();
  }

  @override
  void dispose() {
    _nextBlink?.cancel();
    for (final c in [_morph, _look, _blink, _squish, _shake]) {
      c.dispose();
    }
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
          child: GestureDetector(
            onTap: widget.alive ? _poke : null,
            child: AnimatedBuilder(
              animation: Listenable.merge([_squish, _shake]),
              builder: (_, child) {
                double wave(AnimationController c, int swings) => c.isAnimating
                    ? math.sin(c.value * math.pi * swings) * (1 - c.value)
                    : 0;
                final s = wave(_squish, 4) * .07;
                return Transform.translate(
                  offset: Offset(wave(_shake, 6) * 12, 0),
                  child: Transform.scale(
                    scaleX: 1 + s,
                    scaleY: 1 - s,
                    alignment: Alignment.bottomCenter,
                    child: child,
                  ),
                );
              },
              child: CustomPaint(
                painter: PocketPainter(
                  _morph,
                  _look,
                  _blink,
                  _from,
                  _to,
                  context.colors,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class PocketPainter extends CustomPainter {
  PocketPainter(
    this.morph,
    this.look,
    this.blink,
    this.from,
    this.to,
    this.colors,
  ) : super(repaint: Listenable.merge([morph, look, blink]));
  final Palette colors;
  final Animation<double> morph, look, blink;
  final double from, to;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 342, size.height / 250);
    final mood =
        from + (to - from) * Curves.easeOutCubic.transform(morph.value);
    final red = (mood - 1).clamp(0.0, 1.0);
    final fill = Paint()..color = Color.lerp(colors.pocket, colors.alert, red)!;
    final shade = Paint()
      ..color = Color.lerp(colors.pocketShade, colors.alertShade, red)!;
    final line = Paint()
      ..color = colors.stitch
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
    for (final x in [14.0, 328.0]) {
      canvas.drawCircle(Offset(x, 17), 6.5, Paint()..color = colors.rivet);
      canvas.drawCircle(
        Offset(x - 1.5, 15.5),
        2.2,
        Paint()..color = colors.onPocket.withValues(alpha: .7),
      );
    }
    final eye = Paint()..color = colors.onPocket;
    final eyeHeight = (30 - mood * 7) * (1 - .88 * blink.value);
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
      line
        ..color = colors.onPocket
        ..strokeWidth = 8,
    );
  }

  @override
  bool shouldRepaint(PocketPainter old) =>
      from != old.from || to != old.to || colors != old.colors;
}

class PocketGauge extends StatelessWidget {
  const PocketGauge({super.key, required this.snapshot, this.active = true});
  final BotSnapshot snapshot;

  /// On screen now. The pocket rests while its tab is hidden.
  final bool active;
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
                    // Slides up out of the pocket each time Home is opened.
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey(active),
                      tween: Tween(begin: active ? 1 : 0, end: 0),
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 900),
                      curve: Curves.easeOutBack,
                      builder: (_, v, child) => Transform.translate(
                        offset: Offset(0, top * v),
                        child: child,
                      ),
                      child: Transform.rotate(
                        angle: large ? 0 : -.045,
                        child: _Note(days: days, amount: s.dailyLimit),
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
                            color: context.colors.alert,
                          ),
                        ),
                        CountingRupees(
                          s.overBy,
                          style: text.displayMedium?.copyWith(
                            color: context.colors.alert,
                          ),
                        ),
                      ],
                    ),
                  ),
                Positioned(
                  top: top,
                  left: 0,
                  right: 0,
                  child: Pocket(mood: mood, alive: active),
                ),
                Positioned(
                  // Keyed: the rows around it come and go with the budget.
                  key: const ValueKey('coins'),
                  left: 0,
                  right: 0,
                  top: 0,
                  height: top + 24,
                  child: _Coins(money: s.free),
                ),
                if (over && !MediaQuery.disableAnimationsOf(context))
                  Positioned(
                    top: 0,
                    right: 0,
                    width: width * .5,
                    height: top,
                    child: const IgnorePointer(child: _Moth()),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.days, required this.amount});
  final String days;
  final int amount;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: context.colors.note,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 45),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: context.colors.noteEdge, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                children: [
                  for (final label in ['Aaj ka limit', days])
                    Text(
                      label,
                      style: text.bodyMedium?.copyWith(
                        color: context.colors.ink,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
            ),
            CountingRupees(
              amount,
              from: 0,
              style: text.displayLarge?.copyWith(
                color: context.colors.ink,
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nothing left in the pocket: a moth flutters out once and is gone.
class _Moth extends StatelessWidget {
  const _Moth();
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 1800),
    builder: (context, t, _) =>
        CustomPaint(painter: _MothPainter(t, context.colors)),
  );
}

class _MothPainter extends CustomPainter {
  const _MothPainter(this.t, this.colors);
  final Palette colors;
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    if (t == 0 || t == 1) return;
    final paint = Paint()
      ..color = colors.rivet.withValues(alpha: t > .75 ? (1 - t) * 4 : 1);
    canvas.translate(
      size.width * (.1 + .8 * t) + math.sin(t * 14) * 8,
      size.height * (1 - t) + math.cos(t * 18) * 6,
    );
    final flap = .35 + .65 * math.sin(t * 60).abs();
    for (final side in [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(side * 6 * flap, -2),
          width: 12 * flap,
          height: 13,
        ),
        paint,
      );
    }
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 3, height: 13),
      Paint()..color = colors.ink.withValues(alpha: paint.color.a),
    );
  }

  @override
  bool shouldRepaint(_MothPainter old) => t != old.t || colors != old.colors;
}

/// Coins fly out of the pocket when free money shrinks, and drop in when it
/// grows. Nothing while it stays the same.
class _Coins extends StatefulWidget {
  const _Coins({required this.money});
  final int money;
  @override
  State<_Coins> createState() => _CoinsState();
}

class _CoinsState extends State<_Coins> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );
  bool _out = false;

  @override
  void didUpdateWidget(_Coins old) {
    super.didUpdateWidget(old);
    if (widget.money == old.money) return;
    _out = widget.money < old.money;
    if (!MediaQuery.disableAnimationsOf(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(painter: _CoinsPainter(_c, _out, context.colors)),
  );
}

class _CoinsPainter extends CustomPainter {
  _CoinsPainter(this.run, this.out, this.colors) : super(repaint: run);
  final Animation<double> run;
  final bool out;
  final Palette colors;

  // Where each coin crosses the pocket's edge, how far it drifts, its delay.
  static const _coins = [
    (.30, -.16, .00),
    (.44, -.05, .12),
    (.56, .06, .04),
    (.68, .15, .18),
    (.50, .01, .26),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (run.value == 1) return;
    final edge = size.height - 12;
    for (final (x, drift, delay) in _coins) {
      final t = ((run.value - delay) / .74).clamp(0.0, 1.0);
      if (t == 0 || t == 1) continue;
      // 0 = in the pocket, 1 = high above it.
      final away = out ? t : 1 - t;
      final height = out
          ? math.sin(away * math.pi * .62)
          : Curves.easeOut.transform(away);
      final at = Offset(
        size.width * (x + drift * away),
        edge - height * (edge - 14),
      );
      final alpha = (away < .7 ? 1 : (1 - away) / .3).toDouble();
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.scale(math.cos(t * math.pi * 3).abs().clamp(.25, 1.0), 1); // spins
      canvas.drawCircle(
        Offset.zero,
        11,
        Paint()..color = colors.rivet.withValues(alpha: alpha),
      );
      canvas.drawCircle(
        Offset.zero,
        7.5,
        Paint()..color = colors.stitch.withValues(alpha: alpha),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CoinsPainter old) =>
      out != old.out || colors != old.colors;
}
