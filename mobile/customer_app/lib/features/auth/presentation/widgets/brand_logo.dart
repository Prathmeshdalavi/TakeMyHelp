import 'package:material_ui/material_ui.dart';

/// The TakeMyHelp logo artwork: the mascot and the "Takemyhelp" name, cut
/// from the logo with transparent backgrounds.
abstract final class BrandLogo {
  static const mascot = 'assets/images/brand_mascot.png';
  static const wordmark = 'assets/images/brand_wordmark.png';

  /// Height / width of the wordmark image (1066 x 200).
  static const wordmarkAspect = 200 / 1066;

  /// Shared by the splash and the login screen, so the name glides from one
  /// to the other.
  static const wordmarkHeroTag = 'brand-wordmark';
}

/// The logo's "Takemyhelp" name ("my" in orange), [width] wide. It takes
/// the hand-over from the splash screen.
class BrandWordmarkImage extends StatelessWidget {
  const BrandWordmarkImage({super.key, required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: BrandLogo.wordmarkHeroTag,
      child: Image.asset(
        BrandLogo.wordmark,
        width: width,
        height: width * BrandLogo.wordmarkAspect,
        filterQuality: FilterQuality.high,
        semanticLabel: 'TakeMyHelp',
      ),
    );
  }
}
