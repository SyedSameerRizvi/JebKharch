import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../screens/shell.dart' show tabProvider;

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
    duration: const Duration(milliseconds: 650),
  );
  bool _started = false;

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
    ref.listen(tabProvider, (_, now) {
      if (now == widget.tab) _play();
    });
    return _RevealScope(animation: _c, child: widget.child);
  }
}

class _RevealScope extends InheritedWidget {
  const _RevealScope({required this.animation, required super.child});
  final Animation<double> animation;
  @override
  bool updateShouldNotify(_RevealScope old) => animation != old.animation;
}

/// Fades and glides in as number [order] of the surrounding [TabReveal].
class Rise extends StatelessWidget {
  const Rise(this.order, {super.key, required this.child});
  final int order;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final all = context
        .dependOnInheritedWidgetOfExactType<_RevealScope>()
        ?.animation;
    if (all == null) return child;
    final start = order.clamp(0, 6) * .08;
    final a = all.drive(
      CurveTween(
        curve: Interval(start, start + .5, curve: Curves.easeOutCubic),
      ),
    );
    return FadeTransition(
      opacity: a,
      child: AnimatedBuilder(
        animation: a,
        builder: (_, child) => Transform.translate(
          offset: Offset(0, 28 * (1 - a.value)),
          child: child,
        ),
        child: child,
      ),
    );
  }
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
