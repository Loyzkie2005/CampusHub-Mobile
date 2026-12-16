import 'package:campushub/module_app/theme/app_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('neutral barriers for sheets and dialogs in $brightness', (
      tester,
    ) async {
      final base = ThemeData(
        brightness: brightness,
        colorSchemeSeed: const Color(0xFF1A1851),
      );
      final theme = AppTypography.theme(base);
      expect(theme.colorScheme, base.colorScheme);
      expect(theme.dialogTheme.barrierColor, Colors.black45);
      expect(theme.bottomSheetTheme.modalBarrierColor, Colors.black45);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      builder: (_) => const SizedBox(
                        height: 100,
                        child: Text('Sheet content'),
                      ),
                    ),
                    child: const Text('Open sheet'),
                  ),
                  TextButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) =>
                          const AlertDialog(content: Text('Dialog content')),
                    ),
                    child: const Text('Open dialog'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open sheet'));
      await tester.pumpAndSettle();
      expect(
        ModalRoute.of(tester.element(find.text('Sheet content')))!.barrierColor,
        Colors.black45,
      );
      Navigator.of(tester.element(find.text('Sheet content'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open dialog'));
      await tester.pumpAndSettle();
      expect(
        ModalRoute.of(
          tester.element(find.text('Dialog content')),
        )!.barrierColor,
        Colors.black45,
      );
      Navigator.of(tester.element(find.text('Dialog content'))).pop();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
