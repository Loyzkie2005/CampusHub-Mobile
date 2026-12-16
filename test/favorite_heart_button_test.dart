import 'dart:convert';
import 'package:campushub/module_app/models/product_item.dart';
import 'package:campushub/module_app/services/favorite_service.dart';
import 'package:campushub/module_app/widgets/marketplace/favorite_heart_button.dart';
import 'package:campushub/module_app/widgets/marketplace/product_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:lottie/lottie.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _navy = Color(0xFF1A1851);
const _gold = Color(0xFFFCB315);
final _target = find.byKey(const ValueKey('favorite-heart-target'));
final _circle = find.byKey(const ValueKey('favorite-heart-circle'));

BoxDecoration _decoration(WidgetTester tester) =>
    tester.widget<AnimatedContainer>(_circle).decoration! as BoxDecoration;

ProductItem _product() => const ProductItem(
  'Heart fixture',
  '₱50.00',
  Icons.shopping_bag_outlined,
  Colors.white,
  id: 901,
  seller: 'Fixture seller',
  sellerRef: 'mobile:8',
  stock: 20,
);

void main() {
  test(
    'favorites belong to the current account and legacy keys stay unassigned',
    () async {
      SharedPreferences.setMockInitialValues({
        'campushub_logged_user': jsonEncode({'id': 7, 'role': 'User'}),
        'campushub_favorite_products': ['id:999'],
        'campushub_favorite_products:mobile:7': ['id:11'],
        'campushub_favorite_products:mobile:8': ['id:22'],
      });
      final favorites = FavoriteService();
      final prefs = await SharedPreferences.getInstance();
      await favorites.load();
      expect(favorites.isFavorite('id:11'), isTrue);
      expect(favorites.isFavorite('id:999'), isFalse);
      await favorites.toggle('id:33');
      expect(await favorites.productIdsFor(7), [11, 33]);
      await prefs.setString(
        'campushub_logged_user',
        jsonEncode({'id': 8, 'role': 'User'}),
      );
      await favorites.load();
      expect(favorites.isFavorite('id:11'), isFalse);
      expect(favorites.isFavorite('id:22'), isTrue);
      expect(await favorites.productIdsFor(7), isEmpty);
      await prefs.remove('campushub_logged_user');
      await favorites.load();
      expect(favorites.isFavorite('id:22'), isFalse);
      expect(prefs.getStringList('campushub_favorite_products:mobile:7'), [
        'id:11',
        'id:33',
      ]);
      expect(prefs.getStringList('campushub_favorite_products'), ['id:999']);
    },
  );
  late List<String> haptics;

  setUp(() {
    haptics = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add('${call.arguments}');
          }
          return null;
        });
  });

  testWidgets('44px tap target, 32px circle 8px from the photo corner', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox.square(
            dimension: 200,
            child: Stack(
              key: const ValueKey('photo'),
              children: [
                Positioned(
                  top: FavoriteHeartButton.inset,
                  right: FavoriteHeartButton.inset,
                  child: FavoriteHeartButton(saved: false, onToggle: () {}),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(_target), const Size(44, 44));
    expect(tester.getSize(_circle), const Size(32, 32));
    final photo = tester.getRect(find.byKey(const ValueKey('photo')));
    final circle = tester.getRect(_circle);
    expect(circle.top - photo.top, 8);
    expect(photo.right - circle.right, 8);
  });

  testWidgets(
    'default white outline, saved gold filled on white circle, pop + haptic',
    (tester) async {
      var saved = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: StatefulBuilder(
              builder: (context, setState) => FavoriteHeartButton(
                saved: saved,
                onToggle: () => setState(() => saved = !saved),
              ),
            ),
          ),
        ),
      );
      var box = _decoration(tester);
      expect(box.color, Colors.white.withValues(alpha: .88));
      expect(box.border!.top.color, Colors.white.withValues(alpha: .95));
      expect(box.border!.top.width, 1);
      expect(box.boxShadow!.single.color, _navy.withValues(alpha: .14));
      expect(box.boxShadow!.single.blurRadius, 8);
      expect(box.boxShadow!.single.offset, const Offset(0, 2));
      final outline = tester.widget<Icon>(find.byIcon(LucideIcons.heart));
      expect(outline.size, 17);
      expect(outline.color, _navy);
      expect(find.byTooltip('Add to favorites'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('favorite-like-animation')),
        findsNothing,
      );

      await tester.tap(_target);
      await tester.pump();
      final burstFinder = find.byKey(const ValueKey('favorite-like-animation'));
      expect(burstFinder, findsOneWidget);
      final lottie = tester.widget<LottieBuilder>(burstFinder);
      expect(lottie.delegates?.values?.single.value, _gold);
      await tester.pump(const Duration(milliseconds: 90));
      final pop = tester
          .widget<ScaleTransition>(
            find.ancestor(of: _circle, matching: find.byType(ScaleTransition)),
          )
          .scale
          .value;
      expect(pop, greaterThan(1.05));
      expect(haptics, ['HapticFeedbackType.lightImpact']);
      await tester.pumpAndSettle();

      box = _decoration(tester);
      expect(box.color, Colors.white.withValues(alpha: .88));
      expect(box.border!.top.color, Colors.white.withValues(alpha: .95));
      expect(box.boxShadow!.single.color, _navy.withValues(alpha: .14));
      final filled = tester.widget<Icon>(find.byIcon(Icons.favorite_rounded));
      expect(filled.color, _gold);
      expect(find.byIcon(LucideIcons.heart), findsNothing);
      expect(find.byTooltip('Remove from favorites'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('favorite-like-animation')),
        findsNothing,
      );

      // Unsaving returns to navy outline heart without playing burst.
      await tester.tap(_target);
      await tester.pump();
      expect(
        find.byKey(const ValueKey('favorite-like-animation')),
        findsNothing,
      );
      await tester.pumpAndSettle();
      expect(tester.widget<Icon>(find.byIcon(LucideIcons.heart)).color, _navy);
    },
  );

  testWidgets('reduce motion skips burst while switching heart to gold', (
    tester,
  ) async {
    var saved = false;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: Center(
            child: StatefulBuilder(
              builder: (context, setState) => FavoriteHeartButton(
                saved: saved,
                onToggle: () => setState(() => saved = !saved),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(_target);
    await tester.pump();
    expect(find.byKey(const ValueKey('favorite-like-animation')), findsNothing);
    await tester.pumpAndSettle();
    expect(_decoration(tester).color, Colors.white.withValues(alpha: .88));
    expect(
      tester.widget<Icon>(find.byIcon(Icons.favorite_rounded)).color,
      _gold,
    );
  });

  testWidgets('ProductCard heart toggles and persists in FavoriteService', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final key = favoriteKeyForProduct(id: 901, name: 'Heart fixture');
    await FavoriteService.instance.load();
    if (FavoriteService.instance.isFavorite(key)) {
      await FavoriteService.instance.toggle(key);
    }
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 180,
            child: ProductCard(product: _product(), onOpen: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(_target).width, greaterThanOrEqualTo(44));
    await tester.tap(_target);
    await tester.pumpAndSettle();
    expect(FavoriteService.instance.isFavorite(key), isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getStringList('campushub_favorite_products:guest'),
      contains(key),
    );
    expect(_decoration(tester).color, Colors.white.withValues(alpha: .88));
    expect(
      tester.widget<Icon>(find.byIcon(Icons.favorite_rounded)).color,
      _gold,
    );
    await tester.tap(_target);
    await tester.pumpAndSettle();
    expect(FavoriteService.instance.isFavorite(key), isFalse);
    // Removing a favorite does not replay the "Like" celebration.
    expect(find.byKey(const ValueKey('favorite-like-animation')), findsNothing);
  });
}
