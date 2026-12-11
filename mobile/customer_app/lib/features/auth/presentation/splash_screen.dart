import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/routes.dart';
import '../data/session.dart';
import 'widgets/brand_logo.dart';

/// When the splash hands over to the next screen, in seconds. The next
/// screen's own transition (see [splashHandOver]) carries the logo across.
const _handOver = 3.5;

/// Splash, in order:
/// 1. warm light drifts in; the mascot peeks up from behind her base line
///    and waves her thumbs-up, then the name fades in, all black;
/// 2. orange runs through the name one letter at a time from both ends and
///    lands on "my", which turns orange, pulses once and stays orange;
/// 3. the mascot floats up and fades, then the next screen fades in while
///    the name glides into place on it.
///
/// Laid out on a 540 x 1170 design canvas scaled to the screen width.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3500),
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final restored = ref.read(sessionProvider.notifier).restore();
    _c.forward();
    _timer = Timer(const Duration(milliseconds: 3500), () async {
      final signedIn = await restored;
      if (mounted) context.go(signedIn ? Routes.home : Routes.login);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(const AssetImage(BrandLogo.mascot), context);
    precacheImage(const AssetImage(BrandLogo.wordmark), context);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.of(context).disableAnimations;
    return Scaffold(
      backgroundColor: _Aurora.base,
      body: Semantics(
        label: 'TakeMyHelp',
        image: true,
        child: ExcludeSemantics(
          child: LayoutBuilder(
            builder: (context, box) {
              final s = box.maxWidth / 540;
              final dy = (box.maxHeight - 1170 * s) / 2;
              return AnimatedBuilder(
                animation: _c,
                builder: (context, _) {
                  // Seconds since the splash started. With reduced motion,
                  // everything sits still at its final state.
                  final t = still ? _handOver : _c.value * _handOver;
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: Opacity(
                          opacity: still ? 1 : _seg(t, 0, 0.3),
                          child: RepaintBoundary(
                            child: _Aurora(t: still ? 0 : t, s: s, dy: dy),
                          ),
                        ),
                      ),
                      _LogoGroup(t: t, s: s, dy: dy),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The page transition for screens the splash hands over to: a slow fade
/// with the content settling up a little, so the logo can glide across.
CustomTransitionPage<void> splashHandOver(GoRouterState state, Widget child) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 1000),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      transitionsBuilder: (context, animation, _, child) {
        final a = CurvedAnimation(
          parent: animation,
          curve: Curves.easeInOutCubic,
        );
        return FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.03),
              end: Offset.zero,
            ).animate(a),
            child: child,
          ),
        );
      },
    );

double _seg(double t, double a, double b) =>
    ((t - a) / (b - a)).clamp(0.0, 1.0);

double _smooth(double x) => x * x * (3 - 2 * x);

/// Three soft blobs of warm light drifting behind everything.
class _Aurora extends StatelessWidget {
  const _Aurora({required this.t, required this.s, required this.dy});

  static const base = Color(0xFFFFF6EE);

  final double t;
  final double s;
  final double dy;

  Widget _blob(double left, double top, double size, Color c, double o) =>
      Positioned(
        left: left * s,
        top: top * s + dy,
        width: size * s,
        height: size * s,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: c.withValues(alpha: o),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(
        sigmaX: 60 * s,
        sigmaY: 60 * s,
        tileMode: TileMode.decal,
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _blob(
            -120 + math.sin(.8 * t) * 70,
            100 + math.cos(.7 * t) * 60,
            420,
            const Color(0xFFFF9A4D),
            .55,
          ),
          _blob(
            250 + math.cos(.6 * t) * 80,
            620 + math.sin(.9 * t) * 70,
            380,
            const Color(0xFFFFCF9F),
            .7,
          ),
          _blob(
            60 + math.sin(.5 * t + 1) * 90,
            850 + math.cos(.6 * t) * 60,
            340,
            const Color(0xFFFF6A00),
            .28,
          ),
        ],
      ),
    );
  }
}

/// Mascot (peek-a-boo and wave), then the name under her.
class _LogoGroup extends StatelessWidget {
  const _LogoGroup({required this.t, required this.s, required this.dy});

  final double t;
  final double s;
  final double dy;

  @override
  Widget build(BuildContext context) {
    // Mascot: 300 design px wide, artwork 723 x 748.
    final mw = 300 * s;
    final mh = mw * 748 / 723;
    final rise = Curves.easeOutBack.transform(_seg(t, 0.2, 1.0));
    final w = _seg(t, 1.05, 1.75);
    final wave = math.sin(w * math.pi * 3) * 5 * (1 - w) * math.pi / 180;
    final float = math.sin(t * 2.1) * 5 * _seg(t, 0.9, 1.5) * s;

    // Hand-over: the mascot floats up and fades so only the name remains.
    final exit = Curves.easeInOutCubic.transform(_seg(t, 3.05, 3.5));
    final q = Curves.easeOutCubic.transform(_seg(t, 0.9, 1.4));
    final ww = 340 * s;

    return Positioned.fill(
      child: Stack(
        children: [
          Positioned(
            left: 120 * s,
            top: 365 * s + dy + float - exit * 24 * s,
            width: mw,
            height: mh,
            child: Opacity(
              opacity: 1 - exit,
              // Hide her only below her base line, never at the top or
              // sides, so the overshoot and the wave are never cut off.
              child: ClipRect(
                clipper: const _BelowBase(),
                child: Transform.translate(
                  offset: Offset(0, (1 - rise) * mh),
                  child: Transform.rotate(
                    angle: wave,
                    alignment: const Alignment(0, 0.9),
                    child: Image.asset(
                      BrandLogo.mascot,
                      width: mw,
                      height: mh,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 100 * s,
            top: 706 * s + dy + float + (1 - q) * 18 * s,
            width: ww,
            height: ww * BrandLogo.wordmarkAspect,
            child: Opacity(
              opacity: q,
              child: Hero(
                tag: BrandLogo.wordmarkHeroTag,
                child: _Name(t: t, width: ww),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The wordmark cut into letters so the colour can move through them.
class _Name extends StatelessWidget {
  const _Name({required this.t, required this.width});

  static const _orange = Color(0xFFFD5F03);

  /// Image width in pixels.
  static const _w = 1066.0;

  /// Outer letters [start, end) in image pixels, with the step at which the
  /// orange reaches them (0 = first, from each end).
  static const _letters = [
    (0.0, 106.0, 0), // T
    (106.0, 209.0, 1), // a
    (209.0, 309.0, 2), // k
    (309.0, 417.0, 3), // e
    (688.0, 795.0, 3), // h
    (795.0, 904.0, 2), // e
    (904.0, 946.0, 1), // l
    (946.0, _w, 0), // p
  ];
  static const _my = (417.0, 688.0);

  /// When the first letters start, and the gap between steps.
  static const _start = 1.5;
  static const _step = 0.22;

  final double t;
  final double width;

  @override
  Widget build(BuildContext context) {
    final k = width / _w;

    Widget piece(double a, double b, Color tint) => ClipRect(
      clipper: _Band(a * k, b * k),
      child: ColorFiltered(
        colorFilter: ColorFilter.mode(tint, BlendMode.srcATop),
        child: Image.asset(
          BrandLogo.wordmark,
          width: width,
          filterQuality: FilterQuality.high,
        ),
      ),
    );

    // Each outer letter turns orange, holds a moment, and goes back to black.
    double glow(int step) {
      final s = _start + step * _step;
      return _smooth(_seg(t, s, s + 0.25)) *
          (1 - _smooth(_seg(t, s + 0.3, s + 0.7)));
    }

    // "my" starts black and turns orange when the two waves meet.
    final arrive = _smooth(
      _seg(t, _start + 4 * _step, _start + 4 * _step + 0.35),
    );
    final pulse = 1 + 0.1 * math.sin(math.pi * _seg(t, 2.45, 2.95));

    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final (a, b, step) in _letters)
          piece(a, b, _orange.withValues(alpha: glow(step))),
        Transform.scale(
          scale: pulse,
          alignment: Alignment((_my.$1 + _my.$2) / _w - 1, 0.2),
          child: piece(
            _my.$1,
            _my.$2,
            Colors.black.withValues(alpha: 1 - arrive),
          ),
        ),
      ],
    );
  }
}

/// Clips to the vertical band between [left] and [right].
class _Band extends CustomClipper<Rect> {
  const _Band(this.left, this.right);

  final double left;
  final double right;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(left, -50, right, size.height + 50);

  @override
  bool shouldReclip(_Band old) => old.left != left || old.right != right;
}

/// Clips away only what is below the bottom edge (the mascot's base line).
class _BelowBase extends CustomClipper<Rect> {
  const _BelowBase();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-size.width, -size.height, size.width * 2, size.height);

  @override
  bool shouldReclip(_BelowBase old) => false;
}
