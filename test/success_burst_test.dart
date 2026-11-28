import 'package:campushub/module_app/widgets/common/success_burst.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';

void main() {
  testWidgets(
    'SuccessBurst loads confetti Lottie, plays once, and stays at finished check',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SuccessBurst(
                size: 140,
                semanticLabel: 'Product submitted',
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.bySemanticsLabel('Product submitted'), findsOneWidget);
      final lottie = tester.widget<Lottie>(find.byType(Lottie));
      final controller = lottie.controller! as AnimationController;
      expect(lottie.repeat, isFalse);
      expect(controller.duration, const Duration(seconds: 3));

      await tester.pump(const Duration(seconds: 4));
      expect(controller.isAnimating, isFalse);
      expect(controller.value, 1.0);
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SuccessBurst with disableAnimations shows finished check frame immediately',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: Center(child: SuccessBurst()),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump();

      final controller =
          tester.widget<Lottie>(find.byType(Lottie)).controller!
              as AnimationController;
      expect(controller.isAnimating, isFalse);
      expect(controller.value, SuccessBurst.finishedFrame);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SuccessBurst falls back cleanly to navy circle and white check when asset is missing',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SuccessBurst(
                size: 140,
                assetPath: 'assets/animations/missing_confetti.json',
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final check = find.byIcon(Icons.check_rounded);
      expect(check, findsOneWidget);
      final icon = tester.widget<Icon>(check);
      expect(icon.color, Colors.white);
      final circle = tester.widget<Container>(
        find.ancestor(of: check, matching: find.byType(Container)).first,
      );
      expect(
        (circle.decoration! as BoxDecoration).color,
        const Color(0xFF1A1851),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
