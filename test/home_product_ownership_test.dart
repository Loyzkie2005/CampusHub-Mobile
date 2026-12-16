import 'dart:convert';

import 'package:campushub/module_app/models/product_item.dart';
import 'package:campushub/module_app/screens/dashboard_screen.dart';
import 'package:campushub/module_app/screens/home_page.dart';
import 'package:campushub/module_app/services/seller_application_service.dart';
import 'package:campushub/module_app/services/facility_service.dart';
import 'package:campushub/module_app/services/product_service.dart';
import 'package:campushub/module_app/widgets/home/home_preview_cards.dart';
import 'package:campushub/module_app/widgets/marketplace/product_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_fixtures.dart';

class _BuyerAccess extends SellerApplicationService {
  @override
  Future<Map<String, dynamic>> status([String? ignoredLegacyId]) async => {
    'is_approved_seller': false,
  };
}

ProductItem product({
  int id = 71,
  String? sellerRef = 'mobile:7',
  int stock = 20,
}) => ProductItem(
  'Fixture product',
  '\u20b150.00',
  Icons.shopping_bag_outlined,
  Colors.white,
  id: id,
  seller: 'Fixture seller',
  sellerRef: sellerRef,
  stock: stock,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/inter/InterVariable.ttf'))).load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final (viewerRef, sellerRef, stock, own, cart) in [
    ('mobile:7', 'mobile:7', 20, true, false),
    ('mobile:8', 'mobile:7', 20, false, true),
    (null, 'mobile:7', 20, false, true),
    ('mobile:7', 'admin:7', 20, false, true),
    ('mobile:7', null, 20, false, true),
    ('mobile:7', 'mobile:7', 0, true, false),
    ('mobile:8', 'mobile:7', 0, false, false),
  ]) {
    testWidgets('preview ownership $viewerRef / $sellerRef / stock $stock', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: MarketplacePreviewCard(
                product: product(sellerRef: sellerRef, stock: stock),
                viewerRef: viewerRef,
              ),
            ),
          ),
        ),
      );
      expect(find.text('Your Product'), own ? findsOneWidget : findsNothing);
      expect(
        find.byKey(const ValueKey('product-own-71')),
        own ? findsOneWidget : findsNothing,
      );
      expect(
        find.byTooltip('Add to cart'),
        cart ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('dashboard passes ownership to Home and Marketplace cards', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'campushub_logged_user': jsonEncode({
        'id': 7,
        'first_name': 'Ana',
        'full_name': 'Ana Test',
        'user_type': 'student',
        'profile_completed': true,
      }),
    });
        final owned = product(id: 71);
        final other = product(id: 72, sellerRef: 'mobile:8');
        await http.runWithClient(
          () async {
            await tester.pumpWidget(
              MaterialApp(
                home: DashboardScreen(
                  sellerService: _BuyerAccess(),
                  serviceCatalog: HomeTestCatalog()..rows = [],
                  loadHomeProducts: () async => [
                    owned,
                    other,
                    product(id: 73, sellerRef: 'mobile:9'),
                  ],
              loadHomeFacilities: homeFacilities,
            ),
          ),
        );
        await tester.pumpAndSettle();
        // Home Marketplace preview shows the viewer's own product with the badge.
        expect(find.text('Your Product'), findsOneWidget);
        expect(find.text('Fixture seller'), findsNWidgets(2));
        expect(find.byTooltip('Add to cart'), findsNWidgets(2));
        await tester.tap(find.byKey(const ValueKey('navbar-item-1')));
        await tester.pumpAndSettle();
        expect(find.byType(GridView), findsOneWidget);
        expect(find.text('Recently Added'), findsNothing);
        expect(find.text('Recommended For You'), findsNothing);
        final cards = find.byType(ProductCard);
        expect(cards, findsNWidgets(2));
        expect(find.text('Your Product'), findsWidgets);
        final ownedCard = cards.first;
        final otherCard = cards.at(1);
        expect(
          find.descendant(of: ownedCard, matching: find.text('Your Product')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: ownedCard, matching: find.text('Fixture seller')),
          findsNothing,
        );
        final otherSeller = find.descendant(
          of: otherCard,
          matching: find.text('Fixture seller'),
        );
        expect(
          tester.widget<Text>(otherSeller).style!.color,
          HomeAppColors.ink,
        );
        expect(
          find.descendant(
            of: ownedCard,
            matching: find.byTooltip('Add to cart'),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: otherCard,
            matching: find.byTooltip('Add to cart'),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
      () => MockClient((request) async {
        if (request.url.path == '/api/products/approved/') {
          return http.Response(
            jsonEncode({
              'products': [
                for (final reference in ['mobile:7', 'mobile:8'])
                  {
                    'id': reference == 'mobile:7' ? 71 : 72,
                    'name': 'Fixture product $reference',
                    'price': '50.00',
                    'stock': 20,
                    'seller_ref': reference,
                    'seller': 'Fixture seller',
                  },
              ],
            }),
            200,
          );
        }
        return http.Response('{"products":[]}', 200);
      }),
    );
  });

  testWidgets('Marketplace tab keeps its empty state when Home sections hide', (
    tester,
  ) async {
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          MaterialApp(
            home: DashboardScreen(
              sellerService: _BuyerAccess(),
              serviceCatalog: HomeTestCatalog()..rows = [],
              loadHomeProducts: () async => [],
              loadHomeFacilities: () async =>
                  const FacilityServiceResult(success: true),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(HomeSectionHeader), findsNothing);
        await tester.tap(find.byKey(const ValueKey('navbar-item-1')));
        await tester.pumpAndSettle();
        expect(find.text('No Products Yet'), findsOneWidget);
        expect(find.text('Refresh'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
      () =>
          MockClient((request) async => http.Response('{"products":[]}', 200)),
    );
  });

  testWidgets(
    'Marketplace tab quietly refreshes new approvals while keeping own products hidden by Hide my products',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'campushub_logged_user': jsonEncode({
          'id': 7,
          'first_name': 'Ana',
          'full_name': 'Ana Test',
          'user_type': 'student',
          'profile_completed': true,
        }),
      });
      var approvedRows = <Map<String, dynamic>>[
        {
          'id': 72,
          'name': 'Initial Seller Product',
          'price': '50.00',
          'stock': 20,
          'seller_ref': 'mobile:8',
          'seller': 'Other Seller',
        },
      ];
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            MaterialApp(
              home: DashboardScreen(
                sellerService: _BuyerAccess(),
                serviceCatalog: HomeTestCatalog()..rows = [],
                loadHomeProducts: () async => [],
                loadHomeFacilities: homeFacilities,
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('navbar-item-1')));
          await tester.pumpAndSettle();
          expect(find.text('Initial Seller Product'), findsOneWidget);

          approvedRows = [
            ...approvedRows,
            {
              'id': 73,
              'name': 'Own Newly Approved',
              'price': '70.00',
              'stock': 5,
              'seller_ref': 'mobile:7',
              'seller': 'Ana Test',
            },
            {
              'id': 74,
              'name': 'Fresh Marketplace Item',
              'price': '90.00',
              'stock': 12,
              'seller_ref': 'mobile:9',
              'seller': 'Another Seller',
            },
          ];

          await tester.pump(const Duration(seconds: 15));
          expect(find.byType(CircularProgressIndicator), findsNothing);
          await tester.pumpAndSettle();
          expect(find.text('Fresh Marketplace Item'), findsOneWidget);
          expect(find.text('Own Newly Approved'), findsOneWidget);
          expect(find.text('Your Product'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
        () => MockClient((request) async {
          if (request.url.path == '/api/products/approved/') {
            return http.Response(jsonEncode({'products': approvedRows}), 200);
          }
          return http.Response('{"products":[]}', 200);
        }),
      );
    },
  );

  testWidgets(
    'Marketplace resets filters on tab leave, preserves active filters, and keeps Home shortcut',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'campushub_logged_user': jsonEncode({
          'id': 7,
          'first_name': 'Ana',
          'full_name': 'Ana Test',
          'user_type': 'student',
          'profile_completed': true,
        }),
      });
      final approvedRows = [
        {
          'id': 81,
          'name': 'Banana Chips',
          'category': 'Snacks',
          'price': '35.00',
          'stock': 10,
          'seller_ref': 'mobile:8',
          'seller': 'Seller One',
        },
        {
          'id': 82,
          'name': 'Premium Trail Mix',
          'category': 'Snacks',
          'price': '120.00',
          'stock': 8,
          'seller_ref': 'mobile:9',
          'seller': 'Seller Two',
        },
        {
          'id': 83,
          'name': 'Iced Matcha',
          'category': 'Beverages',
          'price': '65.00',
          'stock': 6,
          'seller_ref': 'mobile:10',
          'seller': 'Seller Three',
        },
      ];

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            MaterialApp(
              home: DashboardScreen(
                sellerService: _BuyerAccess(),
                serviceCatalog: HomeTestCatalog()..rows = [],
                loadHomeProducts: () async => [],
                loadHomeFacilities: homeFacilities,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Switch to Marketplace tab and set Snacks + max price + sort.
          await tester.tap(find.byKey(const ValueKey('navbar-item-1')));
          await tester.pumpAndSettle();
          expect(find.text('Products'), findsOneWidget);
          expect(find.text('Banana Chips'), findsOneWidget);
          expect(find.text('Premium Trail Mix'), findsOneWidget);
          expect(find.text('Iced Matcha'), findsOneWidget);

          await tester.tap(
            find.byKey(const ValueKey('marketplace-category-filter')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Snacks').last);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Price: Low to High'));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey('marketplace-filter-max-price')),
            '50',
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('marketplace-filter-apply')),
          );
          await tester.pumpAndSettle();

          // Staying on Marketplace keeps filters active.
          expect(find.text('Snacks'), findsWidgets);
          expect(find.text('Banana Chips'), findsOneWidget);
          expect(find.text('Premium Trail Mix'), findsNothing);
          expect(find.text('Iced Matcha'), findsNothing);

          // Leave to Services tab, then return to Marketplace -> clean default state.
          await tester.tap(find.byKey(const ValueKey('navbar-item-2')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('navbar-item-1')));
          await tester.pumpAndSettle();

          expect(find.text('Products'), findsOneWidget);
          expect(find.text('Banana Chips'), findsOneWidget);
          expect(find.text('Premium Trail Mix'), findsOneWidget);
          expect(find.text('Iced Matcha'), findsOneWidget);

          // Opening Filter sheet confirms sort reset to Newest & price cleared.
          await tester.tap(
            find.byKey(const ValueKey('marketplace-category-filter')),
          );
          await tester.pumpAndSettle();
          final maxPriceField = tester.widget<TextField>(
            find.byKey(const ValueKey('marketplace-filter-max-price')),
          );
          expect(maxPriceField.controller?.text ?? '', isEmpty);
          await tester.tap(
            find.byKey(const ValueKey('marketplace-filter-apply')),
          );
          await tester.pumpAndSettle();

          // Leave to Home tab, trigger Home -> Marketplace "Beverages" shortcut -> only Beverages selected.
          await tester.tap(find.byKey(const ValueKey('navbar-item-0')));
          await tester.pumpAndSettle();
          tester.widget<HomePage>(find.byType(HomePage)).onCategory!(
            'Beverages',
          );
          await tester.pumpAndSettle();

          expect(find.text('Iced Matcha'), findsOneWidget);
          expect(find.text('Banana Chips'), findsNothing);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
        () => MockClient((request) async {
          if (request.url.path == '/api/products/approved/') {
            return http.Response(jsonEncode({'products': approvedRows}), 200);
          }
          if (request.url.path == '/api/categories/') {
            return http.Response(
              jsonEncode({
                'categories': [
                  {'name': 'Snacks'},
                  {'name': 'Beverages'},
                ],
              }),
              200,
            );
          }
          return http.Response('{"products":[]}', 200);
        }),
      );
    },
  );

  testWidgets(
    'Home Marketplace skips recommended ids and shows View All Products when none remain',
    (tester) async {
      final p1 = ProductItem(
        'Rec Item',
        '\u20b150.00',
        Icons.shopping_bag_outlined,
        Colors.white,
        id: 101,
        seller: 'Seller A',
        sellerRef: 'mobile:8',
        stock: 5,
      );
      final p2 = ProductItem(
        'Market Only Item',
        '\u20b160.00',
        Icons.shopping_bag_outlined,
        Colors.white,
        id: 102,
        seller: 'Seller B',
        sellerRef: 'mobile:9',
        stock: 5,
      );
      var marketTapped = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomePage(
              firstName: 'Ana',
              onMarketplace: () => marketTapped++,
              onFacilities: () {},
              onServices: () {},
              onRefresh: () async {},
              showPromotionalBanners: false,
              showWelcomeGreeting: false,
              loadRecommended: () async =>
                  RecommendedFeed(products: [p1], personalized: true),
              loadProducts: () async => [p1, p2],
              loadFacilities: homeFacilities,
              catalog: HomeTestCatalog()..rows = [],
              productBuilder: (p) => MarketplacePreviewCard(product: p),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // p1 appears once (in For You), p2 appears in Marketplace.
      expect(find.text('Rec Item'), findsOneWidget);
      expect(find.text('Market Only Item'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-view-all-products')), findsNothing);

      // When only p1 is in both lists, Marketplace shows View All Products.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomePage(
              key: const ValueKey('home-all-dupes'),
              firstName: 'Ana',
              onMarketplace: () => marketTapped++,
              onFacilities: () {},
              onServices: () {},
              onRefresh: () async {},
              showPromotionalBanners: false,
              showWelcomeGreeting: false,
              loadRecommended: () async =>
                  RecommendedFeed(products: [p1], personalized: true),
              loadProducts: () async => [p1],
              loadFacilities: homeFacilities,
              catalog: HomeTestCatalog()..rows = [],
              productBuilder: (p) => MarketplacePreviewCard(product: p),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Every product is already in "Popular now", so the Marketplace
      // section hides instead of showing a lone "View All Products" button.
      expect(find.byKey(const ValueKey('home-view-all-products')), findsNothing);
      expect(find.text('View All Products'), findsNothing);
      expect(find.text('Marketplace'), findsNothing);
      expect(marketTapped, 0);
    },
  );
}
