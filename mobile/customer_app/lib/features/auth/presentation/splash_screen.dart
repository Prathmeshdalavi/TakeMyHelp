import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/routes.dart';
import '../data/session.dart';

/// The logo artwork's own background, so the cut-out pieces blend in.
const _logoBackground = Color(0xFFFDFDFB);

/// Logo splash ("peek-a-boo wave"): the mascot rises from behind the line
/// under her, waves her thumbs-up, and the wordmark wipes in from the left.
/// Then on to home or login.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final restored = ref.read(sessionProvider.notifier).restore();
    _c.forward();
    _timer = Timer(const Duration(milliseconds: 2200), () async {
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
    final width = math.min(MediaQuery.sizeOf(context).width * 0.66, 300.0);
    return Scaffold(
      backgroundColor: _logoBackground,
      body: Center(
        child: Semantics(
          label: 'TakeMyHelp',
          image: true,
          child: ExcludeSemantics(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) =>
                  _Logo(t: still ? 1.0 : _c.value * 1.9, width: width),
            ),
          ),
        ),
      ),
    );
  }
}

const _mascot = 'assets/images/brand_mascot.png';
const _wordmark = 'assets/images/brand_wordmark.png';

/// The logo at time [t] in seconds (1.9 s is the final frame).
class _Logo extends StatelessWidget {
  const _Logo({required this.t, required this.width});

  final double t;
  final double width;

  static double _seg(double t, double a, double b) =>
      ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    // Artwork sizes: mascot 723 x 748, wordmark 1066 x 200 (same scale).
    final mascotW = width * 723 / 1066;
    final mascotH = mascotW * 748 / 723;
    final wordH = width * 200 / 1066;

    final rise = Curves.easeOutBack.transform(_seg(t, 0.15, 1.0));
    final w = _seg(t, 1.05, 1.75);
    final wave = math.sin(w * math.pi * 3) * 5 * (1 - w) * math.pi / 180;
    final wipe = Curves.easeInOutCubic.transform(_seg(t, 1.0, 1.75));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRect(
          child: SizedBox(
            width: mascotW * 1.1,
            height: mascotH,
            child: Transform.translate(
              offset: Offset(0, (1 - rise) * mascotH),
              child: Transform.rotate(
                angle: wave,
                alignment: const Alignment(0, 0.9),
                child: Image.asset(
                  _mascot,
                  width: mascotW,
                  height: mascotH,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
          ),
        ),
        SizedBox(height: wordH * 0.1),
        ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) {
            // A soft edge that sweeps from left to right.
            final edge = -0.1 + 1.2 * wipe;
            return LinearGradient(
              colors: const [Colors.white, Colors.transparent],
              stops: [
                (edge - 0.08).clamp(0.0, 1.0),
                (edge + 0.02).clamp(0.0, 1.0),
              ],
            ).createShader(r);
          },
          child: Image.asset(
            _wordmark,
            width: width,
            height: wordH,
            filterQuality: FilterQuality.high,
          ),
        ),
      ],
    );
  }
}
