import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/account_provider.dart';
import '../../theme.dart';
import '../../widgets/motion.dart';
import 'account_screen.dart';
import 'auth_form.dart';

/// Whether the hello has played since the app was opened.
final _greeted = Provider((_) => ValueNotifier(false));

/// When the pocket has landed and the form can be used.
const _ready = .84;

/// First screen on a fresh or cleared phone. The loading pocket fills with
/// coins, says hello, then flies up to its place above the login form. A tap
/// skips ahead.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});
  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen>
    with TickerProviderStateMixin {
  late final _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  /// Coins drifting behind the form. Runs as long as this page is open.
  late final _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );
  late final _form = _intro.drive(CurveTween(curve: const Interval(.76, 1)));
  final _pocket = GlobalKey();

  /// From the pocket's place in the form to the middle of the screen.
  Offset? _toMiddle;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1;
      _drift.stop();
      _toMiddle = Offset.zero;
      return;
    }
    if (!_drift.isAnimating) _drift.repeat();
    if (_toMiddle != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pocket = _pocket.currentContext?.findRenderObject() as RenderBox?;
      if (!mounted || pocket == null || _toMiddle != null) return;
      final page = context.findRenderObject()! as RenderBox;
      final at = pocket.localToGlobal(
        pocket.size.center(Offset.zero),
        ancestor: page,
      );
      setState(() => _toMiddle = page.size.center(Offset.zero) - at);
      // Coming back to log in: only the landing, not the whole hello again.
      final greeted = ref.read(_greeted);
      _intro.forward(from: greeted.value ? .68 : 0);
      greeted.value = true;
    });
  }

  @override
  void dispose() {
    _intro.dispose();
    _drift.dispose();
    super.dispose();
  }

  void _skip() =>
      _intro.animateTo(1, duration: const Duration(milliseconds: 450));

  @override
  Widget build(BuildContext context) => Opacity(
    // The loading pocket stays in view until this one has found its place.
    opacity: _toMiddle == null ? 0 : 1,
    child: ColoredBox(
      color: context.colors.ground,
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _DriftPainter(_drift, _intro, context.colors),
              ),
            ),
          ),
          Reveal(
            animation: _form,
            child: Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                title: const Rise(0, child: Text('Jugaar')),
                actions: const [Rise(0, child: PrivacyButton())],
              ),
              body: SafeArea(
                child: AuthForm(
                  logIn: true,
                  pocketFrame: (pocket) => KeyedSubtree(
                    key: _pocket,
                    child: _IntroPocket(
                      intro: _intro,
                      drift: _drift,
                      toMiddle: _toMiddle ?? Offset.zero,
                      child: pocket,
                    ),
                  ),
                ),
              ),
              bottomNavigationBar: SafeArea(
                child: Rise(
                  6,
                  child: TextButton(
                    onPressed: () =>
                        ref.read(skipLoginProvider.notifier).set(true),
                    child: const Text('Continue without an account'),
                  ),
                ),
              ),
            ),
          ),
          // The form is still invisible: a tap must not land on it.
          AnimatedBuilder(
            animation: _intro,
            builder: (_, _) => _intro.value >= _ready
                ? const SizedBox.shrink()
                : Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      excludeFromSemantics: true,
                      onTap: _skip,
                    ),
                  ),
          ),
        ],
      ),
    ),
  );
}

/// How far [t] is between [from] and [to], 0 to 1.
double _part(double t, double from, double to) =>
    ((t - from) / (to - from)).clamp(0.0, 1.0);

class _IntroPocket extends StatelessWidget {
  const _IntroPocket({
    required this.intro,
    required this.drift,
    required this.toMiddle,
    required this.child,
  });
  final Animation<double> intro, drift;
  final Offset toMiddle;
  final Widget child;

  /// Same size as [PocketLoader], which it takes over from; then close up.
  static const _loader = 157 / 128, _big = 1.8;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([intro, drift]),
    child: child,
    builder: (context, pocket) {
      final t = intro.value;
      final fly = Curves.easeInOutCubic.transform(_part(t, .68, _ready));
      final grow = Curves.easeOutCubic.transform(_part(t, 0, .12));
      final size = (_loader + (_big - _loader) * grow) * (1 - fly) + 1.0 * fly;
      var give = 0.0;
      for (final (start, _) in _FallPainter.coins) {
        final u = _part(t, start + _FallPainter.fall, start + .22);
        give += math.sin(u * math.pi * 2) * (1 - u) * .11;
      }
      // Hops as the note pops out, and floats once it is home.
      final hop = math.sin(_part(t, .42, .54) * math.pi) * -16;
      final float = math.sin(drift.value * math.pi * 16) * 3 * fly;
      final note =
          Curves.easeOutBack.transform(_part(t, .43, .55)) *
          (1 - Curves.easeInCubic.transform(_part(t, .66, .74)));
      return Transform.translate(
        offset: toMiddle * (1 - fly) + Offset(0, hop + float),
        child: Transform.scale(
          scale: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (t < 1) ...[
                Positioned.fill(
                  child: CustomPaint(painter: _FallPainter(t, context.colors)),
                ),
                if (note > 0)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: -100,
                    height: 130,
                    // Cut off inside the pocket: its corners would show
                    // beside the point at the bottom.
                    child: ClipRect(
                      child: Stack(
                        children: [
                          Positioned(
                            left: 12,
                            right: 12,
                            top: 108 - 66 * note,
                            child: const ExcludeSemantics(child: _HelloNote()),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              Transform.scale(
                scaleX: 1 + give,
                scaleY: 1 - give,
                alignment: Alignment.bottomCenter,
                child: pocket,
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// The hello on a banknote, like the one on Home. Part of the drawing, so it
/// ignores the phone's text size.
class _HelloNote extends StatelessWidget {
  const _HelloNote();
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return Transform.rotate(
      angle: -.045,
      child: SizedBox(
        height: 78,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.note,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: colors.noteEdge, width: 1.2),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
            child: MediaQuery.withNoTextScaling(
              child: Column(
                children: [
                  Text(
                    'Assalam o alaikum',
                    maxLines: 1,
                    style: text.bodySmall?.copyWith(
                      fontSize: 8.5,
                      height: 1.2,
                      color: colors.ink,
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Jugaar',
                      maxLines: 1,
                      style: text.headlineSmall?.copyWith(
                        fontSize: 20,
                        height: 1.1,
                        color: colors.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Coins dropping into the pocket one after another, then a few thrown out as
/// the note jumps up.
class _FallPainter extends CustomPainter {
  const _FallPainter(this.t, this.colors);
  final double t;
  final Palette colors;

  /// Start, and place across the pocket.
  static const coins = [
    (.02, .50),
    (.06, .28),
    (.11, .72),
    (.15, .42),
    (.19, .62),
    (.22, .34),
    (.26, .54),
  ];

  /// Where thrown coins go: sideways, up.
  static const _thrown = [
    (-104.0, 120.0),
    (-66.0, 168.0),
    (-30.0, 136.0),
    (34.0, 150.0),
    (70.0, 176.0),
    (108.0, 116.0),
  ];
  static const fall = .13;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (start, x) in coins) {
      final u = _part(t, start, start + fall);
      if (u == 0 || u == 1) continue;
      drawCoin(
        canvas,
        Offset(size.width * x, -280 + 298 * u * u),
        12,
        u * 2 + x,
        colors,
        fill: colors.stitch,
      );
    }
    final u = _part(t, .44, .70);
    if (u == 0 || u == 1) return;
    for (final (side, up) in _thrown) {
      drawCoin(
        canvas,
        Offset(size.width / 2 + side * u, 14 - up * math.sin(u * math.pi * .8)),
        9,
        u * 2 + side / 100,
        colors,
        fill: colors.stitch,
        alpha: ((1 - u) * 3).clamp(0.0, 1.0),
      );
    }
  }

  @override
  bool shouldRepaint(_FallPainter old) => t != old.t || colors != old.colors;
}

/// Faint coins and notes sinking slowly behind the form.
class _DriftPainter extends CustomPainter {
  _DriftPainter(this.run, this.intro, this.colors)
    : super(repaint: Listenable.merge([run, intro]));
  final Animation<double> run, intro;
  final Palette colors;

  // Across, starting height, falls per loop (whole, so it loops unseen), size.
  static const _things = [
    (.08, .10, 1, 13.0),
    (.90, .28, 2, 9.0),
    (.24, .52, 1, 10.0),
    (.72, .66, 1, 15.0),
    (.50, .86, 2, 8.0),
    (.94, .80, 1, 11.0),
    (.06, .74, 2, 9.0),
    (.60, .36, 1, 11.0),
    (.36, .18, 2, 8.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // Only while moving: with reduced motion the page stays plain.
    final show = run.isAnimating ? _part(intro.value, .5, .9) * .3 : 0.0;
    if (show == 0) return;
    for (final (i, (x, y, falls, r)) in _things.indexed) {
      final t = (y + run.value * falls) % 1;
      final at = Offset(
        size.width * x + math.sin((t + x) * math.pi * 4) * 14,
        -30 + (size.height + 60) * t,
      );
      if (i.isEven) {
        drawCoin(canvas, at, r, t * 4, colors, alpha: show);
        continue;
      }
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(math.sin(t * math.pi * 6) * .5)
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: r * 3.2,
              height: r * 1.7,
            ),
            const Radius.circular(3),
          ),
          Paint()
            ..color = colors.pocket.withValues(alpha: show)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_DriftPainter old) => colors != old.colors;
}
