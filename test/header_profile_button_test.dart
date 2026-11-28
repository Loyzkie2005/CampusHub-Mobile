import 'package:campushub/module_app/services/auth_service.dart';
import 'package:campushub/module_app/widgets/navigation/header_profile_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

void main() {
  for (final width in [280.0, 320.0, 414.0, 768.0]) {
    testWidgets(
      'compact avatar keeps its action without a long name at $width and 2x text',
      (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final user = AuthUser.fromJson({
          'full_name': 'A very long authenticated name',
        });
        var taps = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Scaffold(
                body: HeaderProfileButton(user: user, onPressed: () => taps++),
              ),
            ),
          ),
        );
        expect(find.text(user.fullName), findsNothing);
        expect(
          tester.getSize(find.byType(HeaderProfileButton)),
          const Size(48, 48),
        );
        expect(tester.getSize(find.byType(CircleAvatar)), const Size(32, 32));
        expect(find.byTooltip('Open profile'), findsOneWidget);
        await tester.tap(find.byType(HeaderProfileButton));
        expect(taps, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('real photo retains the initial fallback and a solid gold ring', (
    tester,
  ) async {
    final user = AuthUser.fromJson({
      'full_name': 'Test Buyer',
      'profile_photo_url': 'http://localhost:8000/media/test-profile.jpg',
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HeaderProfileButton(user: user, onPressed: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    expect(
      (avatar.foregroundImage as NetworkImage).url,
      user.resolvedProfilePhotoUrl,
    );
    expect(avatar.onForegroundImageError, isNotNull);
    expect(find.text('T'), findsOneWidget);
    expect(find.text(user.fullName), findsNothing);
    final outline = find.byKey(const ValueKey('header-profile-outline'));
    final ring =
        tester.widget<DecoratedBox>(outline).decoration as BoxDecoration;
    expect(ring.gradient, isNull);
    expect(ring.shape, BoxShape.circle);
    expect(ring.border, Border.all(color: const Color(0xFFFCB316), width: 2));
    expect(tester.getSize(outline), const Size(36, 36));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'real name parts remain accessible; an anonymous account uses the user icon',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HeaderProfileButton(
              user: AuthUser.fromJson({
                'first_name': 'Actual',
                'last_name': 'Name',
              }),
              onPressed: () {},
            ),
          ),
        ),
      );
      expect(find.text('A'), findsOneWidget);
      expect(find.text('Actual Name'), findsNothing);
      expect(
        find.bySemanticsLabel('Open profile: Actual Name'),
        findsOneWidget,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: HeaderProfileButton(onPressed: () {})),
        ),
      );
      expect(find.byIcon(Iconsax.user_copy), findsOneWidget);
      expect(find.byTooltip('Open profile'), findsOneWidget);
      semantics.dispose();
    },
  );
}
