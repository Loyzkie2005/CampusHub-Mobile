import 'package:campushub/module_app/screens/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Logo stays face-on as it rises and slides left, then the wordmark flips',
    (tester) async {
      var finished = false;
      await tester.pumpWidget(
        MaterialApp(
          home: CampusHubIntroScreen(onFinished: () => finished = true),
        ),
      );

      // Initial frame: institutional navy blue (#1A1851), logo centered horizontally, wordmark hidden
      final scaffoldFinder = find.byType(Scaffold);
      expect(scaffoldFinder, findsOneWidget);
      final scaffold = tester.widget<Scaffold>(scaffoldFinder);
      expect(scaffold.backgroundColor, const Color(0xFF1A1851));

      final logoFinder = find.byType(Image);
      expect(logoFinder, findsOneWidget);
      final image = tester.widget<Image>(logoFinder);
      expect((image.image as AssetImage).assetName, 'assets/img/logo_dark.png');
      expect(find.text('CampusHub', findRichText: true), findsOneWidget);
      expect(
        find.byKey(const ValueKey('splash-loading-spinner')),
        findsOneWidget,
      );

      final initialCenter = tester.getCenter(logoFinder);

      // A Y-axis flip would mirror or narrow the square logo during its rise.
      for (final elapsed in [100, 320, 420]) {
        await tester.pump(Duration(milliseconds: elapsed));
        final corner = tester.getTopLeft(logoFinder);
        final width = tester.getTopRight(logoFinder).dx - corner.dx;
        final height = tester.getBottomLeft(logoFinder).dy - corner.dy;
        expect(width, closeTo(height, 0.01));
        expect(
          tester.getCenter(logoFinder).dx,
          closeTo(initialCenter.dx, 0.01),
        );
      }
      expect(tester.getCenter(logoFinder).dy, lessThan(initialCenter.dy));

      await tester.pump(const Duration(milliseconds: 360));
      expect(tester.takeException(), isNull);
      final slidCenterX = tester.getCenter(logoFinder).dx;
      expect(slidCenterX, lessThan(initialCenter.dx));

      await tester.pump(const Duration(milliseconds: 200));
      final wordmark = tester.widget<Transform>(
        find.byKey(const ValueKey('splash-wordmark-flip')),
      );
      expect(wordmark.transform.entry(0, 0), inExclusiveRange(0.0, 1.0));
      expect(finished, isFalse);

      // Sample one frame past the 2400 ms boundary for the completion callback.
      await tester.pump(const Duration(milliseconds: 1016));
      expect(tester.takeException(), isNull);
      expect(finished, isTrue);

      final wordmarkCenterX = tester
          .getCenter(find.text('CampusHub', findRichText: true))
          .dx;
      expect(tester.getCenter(logoFinder).dx, lessThan(wordmarkCenterX));
    },
  );

  testWidgets(
    'SplashScreen alias renders identical institutional splash screen',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
      await tester.pumpAndSettle();

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, const Color(0xFF1A1851));
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('CampusHub', findRichText: true), findsOneWidget);
      expect(
        find.byKey(const ValueKey('splash-loading-spinner')),
        findsOneWidget,
      );
    },
  );
}
