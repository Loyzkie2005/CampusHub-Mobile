import 'dart:convert';

import 'package:campushub/module_app/models/product_bundle.dart';
import 'package:campushub/module_app/models/product_item.dart';
import 'package:campushub/module_app/screens/product_details_screen.dart';
import 'package:campushub/module_app/widgets/marketplace/product_card.dart';
import 'package:campushub/module_app/widgets/product_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _bundleJson({
  double? regularPrice = 290,
  double bundlePrice = 270,
  String imageUrl = '',
  int available = 12,
  List<Map<String, dynamic>>? components,
}) => {
  'id': 501,
  'product_type': 'bundle',
  'name': 'Pizza + Iced Tea',
  'price': bundlePrice.toStringAsFixed(2),
  'price_display': ProductItem.formatPeso(bundlePrice),
  'image_url': imageUrl,
  'category': 'Snacks',
  'seller': 'Lester Bulay',
  'seller_id': 9,
  'seller_ref': 'admin:9',
  'stock': available,
  'inventory_status': 'in_stock',
  'inventory_status_label': 'In Stock',
  'bundle': {
    'regular_price': regularPrice?.toStringAsFixed(2),
    'bundle_price': bundlePrice.toStringAsFixed(2),
    'available': available,
    'components':
        components ??
        [
          {
            'product_id': 11,
            'product_name': 'Pizza',
            'required_quantity': 1,
            'unit_price': '250.00',
            'variant': 'Size: Large',
          },
          {
            'product_id': 12,
            'product_name': 'Iced Tea',
            'required_quantity': 1,
            'unit_price': '40.00',
            'variant': null,
          },
        ],
  },
};

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('ProductBundleInfo dealLabel thresholds & non-bundle ProductItem', () {
    final deal20 = ProductItem.fromJson(
      _bundleJson(regularPrice: 290, bundlePrice: 232),
    );
    expect(deal20.isBundle, isTrue);
    expect(deal20.bundle!.percentOff, 20);
    expect(deal20.bundle!.dealLabel, '20% OFF');

    final dealSave10 = ProductItem.fromJson(
      _bundleJson(regularPrice: 290, bundlePrice: 280),
    );
    expect(dealSave10.bundle!.percentOff, 3);
    expect(dealSave10.bundle!.dealLabel, 'Save ₱10.00');

    final noDealSame = ProductItem.fromJson(
      _bundleJson(regularPrice: 290, bundlePrice: 290),
    );
    expect(noDealSame.bundle!.savings, 0);
    expect(noDealSame.bundle!.dealLabel, isNull);

    final noDealHigher = ProductItem.fromJson(
      _bundleJson(regularPrice: 290, bundlePrice: 300),
    );
    expect(noDealHigher.bundle!.savings, lessThan(0));
    expect(noDealHigher.bundle!.dealLabel, isNull);

    final unavailableRegular = ProductItem.fromJson(
      _bundleJson(regularPrice: null, bundlePrice: 270),
    );
    expect(unavailableRegular.isBundle, isTrue);
    expect(unavailableRegular.bundle!.savings, 0);
    expect(unavailableRegular.bundle!.dealLabel, isNull);
    expect(ProductBundleInfo.fromJson(null), isNull);

    final single = ProductItem.fromJson({
      'id': 77,
      'name': 'Solo Burger',
      'price': '80.00',
      'stock': 5,
    });
    expect(single.productType, 'single');
    expect(single.isBundle, isFalse);
    expect(single.bundle, isNull);
  });

  testWidgets(
    'Bundle card shows Bundle + deal badges, dual component images, and struck regular price',
    (tester) async {
      final deal6 = ProductItem.fromJson(_bundleJson());
      final ownPhotoBundle = ProductItem.fromJson(
        _bundleJson(imageUrl: '/media/products/bundle.jpg'),
      );
      final noSavingsBundle = ProductItem.fromJson(
        _bundleJson(regularPrice: 290, bundlePrice: 290),
      );
      final nullRegularBundle = ProductItem.fromJson(
        _bundleJson(regularPrice: null, bundlePrice: 270),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  SizedBox(
                    width: 180,
                    child: ProductCard(product: deal6, onOpen: () {}),
                  ),
                  SizedBox(
                    width: 180,
                    child: ProductCard(product: ownPhotoBundle, onOpen: () {}),
                  ),
                  SizedBox(
                    width: 180,
                    child: ProductCard(product: noSavingsBundle, onOpen: () {}),
                  ),
                  SizedBox(
                    width: 180,
                    child: ProductCard(
                      product: nullRegularBundle,
                      onOpen: () {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final deal6Card = find.byKey(const ValueKey('product-card-501')).first;
      expect(
        find.descendant(of: deal6Card, matching: find.text('Bundle')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: deal6Card,
          matching: find.byIcon(LucideIcons.package),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: deal6Card, matching: find.text('6% OFF')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: deal6Card, matching: find.text('₱270.00')),
        findsOneWidget,
      );
      final regText = tester.widget<Text>(
        find.descendant(of: deal6Card, matching: find.text('₱290.00')),
      );
      expect(regText.style?.decoration, TextDecoration.lineThrough);

      final dualImages = tester
          .widgetList<ProductImage>(
            find.descendant(of: deal6Card, matching: find.byType(ProductImage)),
          )
          .map((img) => img.imageUrl)
          .toList();
      expect(dualImages, [
        '/api/products/11/image/',
        '/api/products/12/image/',
      ]);
      expect(
        ProductImage.resolveUrl('/api/products/11/image/'),
        endsWith('/api/products/11/image/'),
      );

      // Own bundle image keeps the bundle's single photo.
      final ownCard = find.byKey(const ValueKey('product-card-501')).at(1);
      final ownImages = tester
          .widgetList<ProductImage>(
            find.descendant(of: ownCard, matching: find.byType(ProductImage)),
          )
          .map((img) => img.imageUrl)
          .toList();
      expect(ownImages, ['/media/products/bundle.jpg']);

      // Bundle with price >= regular and bundle with regular_price == null show no deal badge.
      for (final idx in [2, 3]) {
        final c = find.byKey(const ValueKey('product-card-501')).at(idx);
        expect(
          find.descendant(of: c, matching: find.text('Bundle')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: c,
            matching: find.byKey(const ValueKey('product-bundle-deal-501')),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: c,
            matching: find.byKey(const ValueKey('product-regular-price-501')),
          ),
          findsNothing,
        );
      }
    },
  );

  testWidgets(
    'Bundle details show items, savings, stock line, no option groups, and open component details',
    (tester) async {
      final bundleProduct = ProductItem.fromJson(_bundleJson());
      var approvedRows = <Map<String, dynamic>>[
        {
          'id': 11,
          'name': 'Pizza',
          'price': '250.00',
          'price_display': '₱250.00',
          'stock': 8,
          'category': 'Meals',
          'seller': 'Lester Bulay',
          'seller_id': 9,
          'seller_ref': 'admin:9',
          'inventory_status': 'in_stock',
          'inventory_status_label': 'In Stock',
        },
      ];

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            MaterialApp(
              home: ProductDetailsScreen(
                id: bundleProduct.id,
                sellerId: bundleProduct.sellerId,
                sellerRef: bundleProduct.sellerRef,
                name: bundleProduct.name,
                priceLabel: bundleProduct.price,
                imageUrl: bundleProduct.imageUrl,
                images: bundleProduct.images,
                category: bundleProduct.category,
                seller: bundleProduct.seller,
                stock: bundleProduct.stock,
                isPurchasable: bundleProduct.isPurchasable,
                customization: bundleProduct.customization,
                bundle: bundleProduct.bundle,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('product-listing-badge')),
            findsOneWidget,
          );
          expect(find.text('Bundle'), findsOneWidget);
          expect(find.text('6% OFF'), findsOneWidget);
          expect(find.text('₱290.00'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('product-variant-choices')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('product-bundle-contents')),
            findsOneWidget,
          );
          expect(find.text("What's in this bundle"), findsOneWidget);
          expect(find.text('Pizza'), findsOneWidget);
          expect(find.text('Size: Large · × 1'), findsOneWidget);
          expect(find.text('₱250.00'), findsOneWidget);
          expect(find.text('Iced Tea'), findsOneWidget);
          expect(find.text('× 1'), findsOneWidget);
          expect(find.text('₱40.00'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('product-bundle-savings')),
            findsOneWidget,
          );
          expect(find.text('You save ₱20.00 (6% off)'), findsOneWidget);
          expect(find.text('₱290.00 if bought separately'), findsOneWidget);
          expect(
            find.text('Bundle stock follows its items: 12 left'),
            findsOneWidget,
          );

          // Scroll clear of the pinned SliverAppBar and tap Pizza -> opens its details page.
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, -250),
          );
          await tester.pumpAndSettle();
          final pizzaRow = find.text('Pizza');
          await tester.tap(pizzaRow);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('product-bundle-contents')),
            findsNothing,
          );
          expect(find.text('Pizza'), findsOneWidget);
          expect(find.text('Meals'), findsOneWidget);

          // Navigate back to the bundle and tap unavailable Iced Tea -> SnackBar.
          await tester.tap(find.byTooltip('Back'));
          await tester.pumpAndSettle();
          final icedTeaRow = find.text('Iced Tea');
          await tester.tap(icedTeaRow);
          await tester.pumpAndSettle();
          expect(
            find.text("This item isn't available right now."),
            findsOneWidget,
          );
        },
        () => MockClient((request) async {
          if (request.url.path == '/api/products/approved/') {
            return http.Response(
              jsonEncode({'products': approvedRows}),
              200,
              headers: const {
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
          return http.Response('{"products":[]}', 200);
        }),
      );
    },
  );

  testWidgets(
    'Bundle details with no savings or null regular_price hide deal badge and savings row',
    (tester) async {
      for (final regular in <double?>[270, null]) {
        final item = ProductItem.fromJson(
          _bundleJson(regularPrice: regular, bundlePrice: 270),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: ProductDetailsScreen(
              id: item.id,
              name: item.name,
              priceLabel: item.price,
              imageUrl: item.imageUrl,
              category: item.category,
              stock: item.stock,
              bundle: item.bundle,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Bundle'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('product-bundle-deal')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('product-bundle-savings')),
          findsNothing,
        );
      }
    },
  );
}
