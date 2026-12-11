import 'package:customer_app/app/app.dart';
import 'package:customer_app/features/auth/presentation/widgets/brand_logo.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the mascot is only hidden below her base line, never on top', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: CustomerApp()));
    final mascot = find.image(const AssetImage(BrandLogo.mascot));

    // Every phase: rising, overshoot, waving, floating, floating away.
    for (final ms in [300, 700, 1100, 1500, 2500, 3300]) {
      await tester.pump(Duration(milliseconds: ms == 300 ? 300 : 400));
      if (ms == 1500) await tester.pump(const Duration(milliseconds: 600));
      final clip = tester.renderObject<RenderClipRect>(
        find.ancestor(of: mascot, matching: find.byType(ClipRect)).first,
      );
      final rect = clip.clipper!.getClip(clip.size);
      expect(
        rect.top,
        lessThan(-clip.size.height / 2),
        reason: 'top at $ms ms',
      );
      expect(rect.left, lessThan(0), reason: 'left at $ms ms');
      expect(
        rect.right,
        greaterThan(clip.size.width),
        reason: 'right at $ms ms',
      );
      expect(rect.bottom, clip.size.height, reason: 'base line at $ms ms');
    }
    await tester.pump(const Duration(seconds: 2));
  });
}
