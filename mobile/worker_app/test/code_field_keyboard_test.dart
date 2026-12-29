import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:worker_app/shared/widgets/code_field.dart';

void main() {
  testWidgets('tapping the boxes opens the keyboard even when it was closed', (
    tester,
  ) async {
    final controller = TextEditingController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CodeField(controller: controller, label: 'Code'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.testTextInput.isVisible, isTrue);

    // The keyboard is closed while the field keeps focus (back button).
    tester.testTextInput.hide();
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(find.byType(CodeField));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
  });
}
