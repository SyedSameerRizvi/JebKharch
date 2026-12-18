import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../screens/shell.dart' show tabProvider;
import '../theme.dart';
import 'pocket.dart';

/// Runs the entrance of a tab each time it is opened. Its [Rise] children glide
/// in one after another. Tabs stay mounted, so this is driven by [tabProvider].
class TabReveal extends ConsumerStatefulWidget {
  const TabReveal({super.key, required this.tab, required this.child});
  final int tab;
  final Widget child;
  @override
  ConsumerState<TabReveal> createState() => _TabRevealState();
}

class _TabRevealState extends ConsumerState<TabReveal>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );
  bool _started = false;

  /// The side the tab comes from: 1 right, -1 left, 0 straight up.
  int _side = 0;

  void _play() => MediaQuery.disableAnimationsOf(context)
      ? _c.value = 1
      : _c.forward(from: 0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Also opened as a page of its own, where no tab change follows.
    ref.read(tabProvider) == widget.tab ? _play() : _c.value = 1;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(tabProvider, (before, now) {
      if (now != widget.tab) return;
      setState(() => _side = (now - (before ?? now)).sign);
      _play();
    });
    return _RevealScope(animation: _c, side: _side, child: widget.child);
  }
}

/// The same entrance for a pushed page, quicker: it is opened to get things
/// done. Plays once.
class PageReveal extends StatefulWidget {
  const PageReveal({super.key, required this.child});
  final Widget child;
  @override
  State<PageReveal> createState() => _PageRevealState();
}

class _PageRevealState extends State<PageReveal>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.value > 0 || _c.isAnimating) return;
    MediaQuery.disableAnimationsOf(context) ? _c.value = 1 : _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _RevealScope(animation: _c, side: 0, child: widget.child);
}

/// The same entrance, run by an [animation] of your own.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.animation, required this.child});
  final Animation<double> animation;
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      _RevealScope(animation: animation, side: 0, child: child);
}

class _RevealScope extends InheritedWidget {
  const _RevealScope({
    required this.animation,
    required this.side,
    required super.child,
  });
  final Animation<double> animation;
  final int side;
  @override
  bool updateShouldNotify(_RevealScope old) =>
      animation != old.animation || side != old.side;
}

/// Fades and glides in as number [order] of the surrounding [TabReveal], from
/// the side the user came from.
class Rise extends StatelessWidget {
  const Rise(
    this.order, {
    super.key,
    this.lift = 18,
    this.turn = 0,
    required this.child,
  });
  final int order;

  /// How far below it starts, and how far it is turned (radians).
  final double lift, turn;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_RevealScope>();
    if (scope == null) return child;
    final start = order.clamp(0, 6) * .07;
    Animation<double> part(Curve curve) => scope.animation.drive(
      CurveTween(curve: Interval(start, start + .55, curve: curve)),
    );
    // Settles with a small overshoot.
    final move = part(const Cubic(.2, 1.25, .4, 1));
    return FadeTransition(
      opacity: part(Curves.easeOut),
      child: AnimatedBuilder(
        animation: move,
        builder: (_, child) {
          final left = 1 - move.value;
          return Transform.translate(
            offset: Offset(34.0 * scope.side * left, lift * left),
            child: turn == 0
                ? child
                : Transform.rotate(angle: turn * left, child: child),
          );
        },
        child: child,
      ),
    );
  }
}

/// Flips over like a page of a desk calendar, with the [Rise] of [order].
class FlipIn extends StatelessWidget {
  const FlipIn(this.order, {super.key, required this.child});
  final int order;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_RevealScope>();
    if (scope == null) return child;
    final start = .12 + order.clamp(0, 6) * .07;
    final a = scope.animation.drive(
      CurveTween(
        curve: Interval(start, start + .45, curve: Curves.easeOutBack),
      ),
    );
    return AnimatedBuilder(
      animation: a,
      builder: (_, child) => Transform(
        alignment: Alignment.topCenter,
        transform: Matrix4.identity()
          ..setEntry(3, 2, .004)
          ..rotateX((1 - a.value) * 1.5),
        child: child,
      ),
      child: child,
    );
  }
}

/// Loading: coins drop into the pocket, and it bounces as each one lands.
class PocketLoader extends StatefulWidget {
  const PocketLoader({super.key});
  @override
  State<PocketLoader> createState() => _PocketLoaderState();
}

class _PocketLoaderState extends State<PocketLoader>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: Center(
      // As wide as the pocket on the splash screen, so it seems to wake up.
      child: SizedBox(
        width: 157,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, pocket) {
            final t = _c.value;
            // The coin lands at .62, then the pocket gives and springs back.
            final hit = t < .62 || !_c.isAnimating
                ? 0.0
                : math.sin((t - .62) / .38 * math.pi * 2) * (1 - t) * .16;
            return CustomPaint(
              painter: _c.isAnimating
                  ? _CoinPainter(t / .62, context.colors)
                  : null,
              child: Transform.scale(
                scaleX: 1 + hit,
                scaleY: 1 - hit,
                alignment: Alignment.bottomCenter,
                child: pocket,
              ),
            );
          },
          child: const ExcludeSemantics(child: Pocket()),
        ),
      ),
    ),
  );
}

/// A coin that has turned [turns] times.
void drawCoin(
  Canvas canvas,
  Offset centre,
  double radius,
  double turns,
  Palette colors, {
  double alpha = 1,
  Color? fill,
}) {
  final face = Rect.fromCenter(
    center: centre,
    width: radius * (.4 + 1.6 * math.cos(turns * math.pi * 2).abs()),
    height: radius * 2,
  );
  canvas
    ..drawOval(
      face,
      Paint()..color = (fill ?? colors.panel).withValues(alpha: alpha),
    )
    ..drawOval(
      face.deflate(radius * .1),
      Paint()
        ..color = colors.rivet.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * .2,
    );
}

/// One coin falling from above, turning as it goes, into the pocket.
class _CoinPainter extends CustomPainter {
  const _CoinPainter(this.t, this.colors);
  final Palette colors;
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    drawCoin(canvas, Offset(size.width / 2, -110 + 135 * t * t), 15, t, colors);
  }

  @override
  bool shouldRepaint(_CoinPainter old) => t != old.t || colors != old.colors;
}

/// Gives a little under the finger. Only watches the touch: the child keeps its
/// own tap, focus and semantics.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child});
  final Widget child;
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  void _set(bool v) => setState(() => _down = v);
  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _set(true),
    onPointerUp: (_) => _set(false),
    onPointerCancel: (_) => _set(false),
    child: AnimatedScale(
      scale: _down && !MediaQuery.disableAnimationsOf(context) ? .97 : 1,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOut,
      child: widget.child,
    ),
  );
}

/// A scrolling list whose rows slide open when added and close when removed.
/// Put a value in [keyOf] that changes when a row moves (such as "done"), and it
/// closes in the old place and opens in the new one.
class AnimatedRows<T> extends StatefulWidget {
  const AnimatedRows({
    super.key,
    required this.items,
    required this.keyOf,
    required this.row,
    required this.header,
    this.padding,
  });
  final List<T> items;
  final Object Function(T) keyOf;
  final Widget Function(T item, int index) row;
  final Widget header;
  final EdgeInsets? padding;
  @override
  State<AnimatedRows<T>> createState() => _AnimatedRowsState<T>();
}

class _Row<T> {
  _Row(this.id, this.item);
  final Object id;
  T item;
  final key = GlobalKey(); // keeps the row's state while it opens or closes
  AnimationController? size; // null = fully open and at rest
  bool leaving = false;
}

class _AnimatedRowsState<T> extends State<AnimatedRows<T>>
    with TickerProviderStateMixin {
  late List<_Row<T>> _rows = [
    for (final i in widget.items) _Row(widget.keyOf(i), i),
  ];

  @override
  void didUpdateWidget(AnimatedRows<T> old) {
    super.didUpdateWidget(old);
    final still = MediaQuery.disableAnimationsOf(context);
    final before = {
      for (final r in _rows)
        if (!r.leaving) r.id: r,
    };
    final next = <_Row<T>>[];
    for (final item in widget.items) {
      final id = widget.keyOf(item);
      final row =
          before.remove(id) ?? (_Row<T>(id, item)..size = _enter(still));
      next.add(row..item = item);
    }
    for (final (i, r) in _rows.indexed) {
      if (next.contains(r)) continue;
      if (!r.leaving) {
        if (still) {
          r.size?.dispose();
          continue;
        }
        r.leaving = true;
        (r.size ??= _controller(1)).reverse().then((_) => _drop(r));
      }
      next.insert(i.clamp(0, next.length), r);
    }
    _rows = next;
  }

  AnimationController _controller(double value) => AnimationController(
    vsync: this,
    value: value,
    duration: const Duration(milliseconds: 350),
    reverseDuration: const Duration(milliseconds: 250),
  );

  AnimationController? _enter(bool still) {
    if (still) return null;
    final c = _controller(0);
    c.forward().then((_) {
      for (final r in _rows) {
        if (r.size == c && !r.leaving) {
          if (mounted) setState(() => r.size = null);
          c.dispose();
        }
      }
    });
    return c;
  }

  void _drop(_Row<T> r) {
    if (!mounted) return;
    setState(() => _rows.remove(r));
    r.size?.dispose();
    r.size = null;
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.size?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView.builder(
    padding: widget.padding,
    itemCount: _rows.length + 1,
    itemBuilder: (context, i) {
      if (i == 0) return widget.header;
      final r = _rows[i - 1];
      final child = KeyedSubtree(key: r.key, child: widget.row(r.item, i - 1));
      if (r.size == null) return child;
      final a = r.size!.drive(CurveTween(curve: Curves.easeOutCubic));
      return IgnorePointer(
        ignoring: r.leaving,
        child: SizeTransition(
          sizeFactor: a,
          alignment: Alignment.topCenter,
          child: FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: a.drive(
                Tween(begin: const Offset(0, -.35), end: Offset.zero),
              ),
              child: child,
            ),
          ),
        ),
      );
    },
  );
}

/// Three dots that hop while a reply is on its way. The only endless animation
/// besides the pocket looking around; it is gone as soon as the reply lands.
class WaitingDots extends StatefulWidget {
  const WaitingDots({super.key});
  @override
  State<WaitingDots> createState() => _WaitingDotsState();
}

class _WaitingDotsState extends State<WaitingDots>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 12),
            child: Transform.translate(
              offset: Offset(0, -6 * _hop((_c.value - i * .15) % 1)),
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
      ],
    ),
  );

  /// Up and down in the first 40% of the cycle, then rest.
  static double _hop(double t) => t > .4 ? 0 : 1 - (t / .2 - 1) * (t / .2 - 1);
}
