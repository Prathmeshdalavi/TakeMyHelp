import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/routes.dart';
import '../data/session.dart';

/// Total splash time, including the last [_fadeOut].
const _total = 3.4;
const _fadeOut = 0.3;

const _mascot = 'assets/images/brand_mascot.png';
const _wordmark = 'assets/images/brand_wordmark.png';

/// "Soft aurora" splash: warm blurred light drifts behind the logo, the logo
/// floats in, and orange runs through the name from both ends until it lands
/// on "my". Then on to home or login.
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
    duration: const Duration(milliseconds: 3400),
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final restored = ref.read(sessionProvider.notifier).restore();
    _c.forward();
    _timer = Timer(const Duration(milliseconds: 3400), () async {
      final signedIn = await restored;
      if (mounted) context.go(signedIn ? Routes.home : Routes.login);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(const AssetImage(_mascot), context);
    precacheImage(const AssetImage(_wordmark), context);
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
                  final t = still ? 2.9 : _c.value * _total;
                  final fade = still
                      ? 1.0
                      : 1 - _seg(t, _total - _fadeOut, _total);
                  return Opacity(
                    opacity: fade,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: RepaintBoundary(
                            child: _Aurora(t: still ? 0 : t, s: s, dy: dy),
                          ),
                        ),
                        _LogoGroup(t: t, s: s, dy: dy),
                      ],
                    ),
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

double _seg(double t, double a, double b) =>
    ((t - a) / (b - a)).clamp(0.0, 1.0);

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

/// Mascot and name: fade and rise in, then float gently.
class _LogoGroup extends StatelessWidget {
  const _LogoGroup({required this.t, required this.s, required this.dy});

  final double t;
  final double s;
  final double dy;

  @override
  Widget build(BuildContext context) {
    final p = Curves.easeOutCubic.transform(_seg(t, 0.3, 1.4));
    final float = math.sin(t * 2.1) * 7 * p;
    // Scale around the group's centre (design point 270, 550).
    return Positioned.fill(
      child: Opacity(
        opacity: p,
        child: Transform.translate(
          offset: Offset(0, ((1 - p) * 36 + float) * s),
          child: Transform.scale(
            scale: .93 + .07 * p,
            alignment: Alignment(
              0,
              (550 * s + dy) / (1170 * s + 2 * dy) * 2 - 1,
            ),
            child: Stack(
              children: [
                Positioned(
                  left: 120 * s,
                  top: 365 * s + dy,
                  width: 300 * s,
                  child: Image.asset(
                    _mascot,
                    width: 300 * s,
                    filterQuality: FilterQuality.high,
                  ),
                ),
                Positioned(
                  left: 100 * s,
                  top: 706 * s + dy,
                  width: 340 * s,
                  height: 340 * s * _Name.h / _Name.w,
                  child: _Name(t: t, width: 340 * s),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The wordmark, cut into letter groups so orange can run through them.
class _Name extends StatelessWidget {
  const _Name({required this.t, required this.width});

  /// Wordmark image size in pixels.
  static const w = 1066.0;
  static const h = 200.0;

  /// Centre of "my", where the two orange fronts meet.
  static const _myCentre = 552.5;

  /// Letter groups: [start, end) in image pixels, and which front reaches
  /// them (-1 left, 1 right, 0 for "my", which is orange already).
  static const _chunks = [
    (0.0, 209.0, -1), // Ta
    (209.0, 417.0, -1), // ke
    (688.0, 795.0, 1), // h
    (795.0, 904.0, 1), // e
    (904.0, 946.0, 1), // l
    (946.0, w, 1), // p
  ];
  static const _my = (417.0, 688.0);

  final double t;
  final double width;

  @override
  Widget build(BuildContext context) {
    final k = width / w;
    final e = Curves.easeInOutCubic.transform(_seg(t, 1.2, 2.5));
    // Fronts start just outside each end, so every letter starts black.
    final left = -_reach + e * (_myCentre + _reach);
    final right = w + _reach - e * (w + _reach - _myCentre);
    final pulse = 1 + 0.1 * math.sin(math.pi * _seg(t, 2.3, 2.8));

    Widget piece(double a, double b, {Color? tint}) {
      final img = Image.asset(
        _wordmark,
        width: width,
        filterQuality: FilterQuality.high,
      );
      return ClipRect(
        clipper: _Band(a * k, b * k),
        child: tint == null
            ? img
            : ColorFiltered(
                colorFilter: ColorFilter.mode(tint, BlendMode.srcATop),
                child: img,
              ),
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final (a, b, side) in _chunks)
          piece(
            a,
            b,
            tint: const Color(0xFFFF6A00).withValues(
              alpha: _glow(((side < 0 ? left : right) - (a + b) / 2).abs()),
            ),
          ),
        Transform.scale(
          scale: pulse,
          alignment: Alignment(_myCentre / w * 2 - 1, 0),
          child: piece(_my.$1, _my.$2),
        ),
      ],
    );
  }

  /// Orange amount for a letter [d] pixels from the front: full on the
  /// front, fading smoothly to none [_reach] px away.
  static const _reach = 170.0;

  static double _glow(double d) {
    final a = (1 - d / _reach).clamp(0.0, 1.0);
    return a * a * (3 - 2 * a);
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
