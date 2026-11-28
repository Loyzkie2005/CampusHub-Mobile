import 'dart:io';
import 'dart:ui' as ui;

import 'package:campushub/module_app/models/product_item.dart';
import 'package:campushub/module_app/services/favorite_service.dart';
import 'package:campushub/module_app/widgets/common/cart_plus_icon.dart';
import 'package:campushub/module_app/widgets/home/home_preview_cards.dart';
import 'package:campushub/module_app/widgets/marketplace/product_card.dart';
import 'package:campushub/module_app/widgets/product_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

ProductItem fixture({
  int sold = 0,
  int stock = 20,
  double? rating,
  int reviews = 0,
  String name = 'Campus notebook',
  String price = '₱50',
  DateTime? created,
}) => ProductItem(
  name,
  price,
  Icons.shopping_bag_outlined,
  Colors.white,
  id: 71,
  seller: 'Campus seller',
  sellerRef: 'mobile:7',
  stock: stock,
  lowStockThreshold: 5,
  soldCount: sold,
  rating: rating,
  reviewsCount: reviews,
  submittedAt: created,
);

Future<void> mount(
  WidgetTester tester,
  ProductItem product, {
  String? viewer,
  double width = 158,
  double scale = 1,
  bool preview = false,
  VoidCallback? onOpen,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: SizedBox(
              width: width,
              child: preview
                  ? MarketplacePreviewCard(product: product, viewerRef: viewer)
                  : ProductCard(
                      product: product,
                      viewerRef: viewer,
                      onOpen: onOpen ?? () {},
                    ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await FavoriteService.instance.load();
    await (FontLoader('packages/lucide_icons/Lucide')
          ..addFont(rootBundle.load('packages/lucide_icons/assets/lucide.ttf')))
        .load();
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/inter/InterVariable.ttf'))).load();
  });

  testWidgets('unsold and unrated products have no metric row or rating gap', (
    tester,
  ) async {
    await mount(tester, fixture());
    expect(find.textContaining('sold'), findsNothing);
    expect(find.byKey(const ValueKey('product-rating-71')), findsNothing);
    final withoutReviews = tester
        .getSize(find.byKey(const ValueKey('product-card-71')))
        .height;
    await mount(tester, fixture(sold: 35, rating: 4.8, reviews: 12));
    expect(find.text('35 sold'), findsOneWidget);
    expect(find.text('4.8'), findsOneWidget);
    expect(find.text('(12 reviews)'), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(LucideIcons.star)).color,
      const Color(0xFFFCB316),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('product-card-71'))).height -
          withoutReviews,
      closeTo(18, 0.2),
    );
  });

  for (final (stock, label, cart) in [
    (1, 'Last one', true),
    (3, 'Only 3 left', true),
    (10, null, true),
    (0, 'Out of stock', false),
  ]) {
    testWidgets('stock $stock shows only its applicable badge and cart', (
      tester,
    ) async {
      await mount(tester, fixture(stock: stock));
      expect(
        find.byKey(const ValueKey('product-stock-71')),
        label == null ? findsNothing : findsOneWidget,
      );
      if (label != null) expect(find.text(label), findsOneWidget);
      expect(
        find.byTooltip('Add to cart'),
        cart ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('owned products retain their key and hide the cart', (
    tester,
  ) async {
    await mount(tester, fixture(), viewer: 'mobile:7');
    expect(find.byKey(const ValueKey('product-own-71')), findsOneWidget);
    expect(find.text('Campus seller'), findsNothing);
    expect(find.byType(CartPlusIcon), findsNothing);
    await mount(tester, fixture(), viewer: 'admin:7');
    expect(find.byType(CartPlusIcon), findsOneWidget);
  });

  testWidgets(
    'both surfaces use the white SVG with a 44px target and 34px navy face',
    (tester) async {
      for (final preview in [false, true]) {
        await mount(tester, fixture(), preview: preview);
        expect(find.byType(ProductCard), findsOneWidget);
        expect(find.byType(CartPlusIcon), findsOneWidget);
        final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
        expect(svg.width, 18);
        expect(svg.height, 18);
        expect(
          svg.colorFilter,
          const ColorFilter.mode(Colors.white, BlendMode.srcIn),
        );
        expect(svg.semanticsLabel, 'Add to cart');
        expect(
          tester.getSize(find.byKey(const ValueKey('product-cart-71'))),
          const Size(44, 44),
        );
        final face = tester.widget<Ink>(find.byType(Ink));
        expect(face.width, 34);
        expect(face.height, 34);
        expect((face.decoration! as BoxDecoration).color, HomeAppColors.navy);
      }
    },
  );

  testWidgets('square cover photo has a useful empty tile and no shadow', (
    tester,
  ) async {
    await mount(tester, fixture());
    final image = find.byType(ProductImage);
    expect(tester.getSize(image).aspectRatio, 1);
    expect(tester.widget<ProductImage>(image).fit, BoxFit.cover);
    expect(
      tester.widget<ProductImage>(image).backgroundColor,
      HomeAppColors.bundleLight,
    );
    expect(find.text('No photo yet'), findsOneWidget);
    final decoration =
        tester
                .widget<Container>(
                  find.byKey(const ValueKey('product-card-71')),
                )
                .decoration!
            as BoxDecoration;
    expect(decoration.color, Colors.white);
    expect(decoration.boxShadow, isNull);
    expect(decoration.borderRadius, BorderRadius.circular(14));
    expect(decoration.border, Border.all(color: const Color(0xFFE2E8F0)));
  });

  testWidgets('New is limited to the last seven days', (tester) async {
    for (final (days, visible) in [(1, true), (8, false), (-1, false)]) {
      await mount(
        tester,
        fixture(created: DateTime.now().subtract(Duration(days: days))),
      );
      expect(find.text('New'), visible ? findsOneWidget : findsNothing);
    }
    await mount(tester, fixture());
    expect(find.text('New'), findsNothing);
  });

  testWidgets(
    'long names reserve sold text and fit at narrow widths and large text',
    (tester) async {
      for (final width in [140.0, 157.0, 176.0]) {
        for (final scale in [1.0, 2.0]) {
          await mount(
            tester,
            fixture(
              name: 'A very long campus product name that needs ellipsis',
              sold: 35,
              rating: 4.8,
              reviews: 12,
            ),
            width: width,
            scale: scale,
          );
          final name = find.byKey(const ValueKey('product-name-71'));
          final sold = find.text('35 sold');
          expect(tester.widget<Text>(name).overflow, TextOverflow.ellipsis);
          expect(tester.widget<Text>(name).maxLines, 1);
          expect(
            tester.getRect(name).right,
            lessThan(tester.getRect(sold).left),
          );
          expect(
            tester.getRect(sold).right,
            lessThan(tester.getRect(find.byType(ProductCard)).right),
          );
          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  testWidgets('prices have two decimals without losing a variant range', (
    tester,
  ) async {
    await mount(tester, fixture());
    expect(find.text('₱50.00'), findsOneWidget);
    await mount(tester, fixture(price: '₱50 – ₱80'));
    expect(find.text('₱50.00 – ₱80.00'), findsOneWidget);
  });

  testWidgets('favorite changes independently from opening the product', (
    tester,
  ) async {
    var opened = 0;
    await mount(tester, fixture(), onOpen: () => opened++);
    await tester.tap(find.byTooltip('Add to favorites'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    expect(opened, 0);
    await tester.tap(find.text('Campus notebook'));
    expect(opened, 1);
    await tester.tap(find.byTooltip('Remove from favorites'));
    await tester.pumpAndSettle();
  });

  testWidgets('render both cards at 360px', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final capture = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RepaintBoundary(
            key: capture,
            child: ColoredBox(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ProductCard(
                        product: fixture(
                          sold: 35,
                          stock: 3,
                          rating: 4.8,
                          reviews: 12,
                        ),
                        onOpen: () {},
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: MarketplacePreviewCard(product: fixture(stock: 1)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final output = Platform.environment['PRODUCT_CARD_RENDER'];
    if (output != null) {
      await tester.runAsync(() async {
        final boundary =
            capture.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File(output).writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });
}
