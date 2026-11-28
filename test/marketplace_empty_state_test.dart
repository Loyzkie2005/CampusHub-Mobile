import 'dart:convert';

import 'package:campushub/module_app/screens/dashboard_screen.dart';
import 'package:campushub/module_app/screens/products_screen.dart';
import 'package:campushub/module_app/services/seller_application_service.dart';
import 'package:campushub/module_app/widgets/marketplace/marketplace_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_fixtures.dart';

class _BuyerAccess extends SellerApplicationService {
  @override
  Future<Map<String, dynamic>> status([String? ignoredLegacyId]) async => {
    'status': 'none',
    'is_approved_seller': false,
  };
}

void _expectNoGoldTextOrBorders(WidgetTester tester, Finder root) {
  const retiredGold = Color(0xFFFCB316);
  const unifiedGold = Color(0xFFFCB315);
  for (final text in tester.widgetList<Text>(
    find.descendant(of: root, matching: find.byType(Text)),
  )) {
    expect(text.style?.color, isNot(retiredGold), reason: text.data);
    expect(text.style?.color, isNot(unifiedGold), reason: text.data);
  }
  for (final container in tester.widgetList<Container>(
    find.descendant(of: root, matching: find.byType(Container)),
  )) {
    final decoration = container.decoration;
    if (decoration is BoxDecoration && decoration.border is Border) {
      final border = decoration.border! as Border;
      expect(border.top.color, isNot(retiredGold));
      expect(border.top.color, isNot(unifiedGold));
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/inter/InterVariable.ttf'))).load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'campushub_logged_user': jsonEncode({
        'id': 7,
        'first_name': 'Ana',
        'full_name': 'Ana Test',
        'user_type': 'student',
        'profile_completed': true,
      }),
    });
  });

  Future<void> openMarketplace(
    WidgetTester tester, {
    required List<Map<String, dynamic>> products,
    bool failProducts = false,
    Size size = const Size(390, 844),
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: DashboardScreen(
          initialTab: 1,
          sellerService: _BuyerAccess(),
          serviceCatalog: HomeTestCatalog()..rows = [],
          loadHomeProducts: () async => [],
          loadHomeFacilities: homeFacilities,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'empty category shows packageSearch tile, No meals yet, ink body, navy Browse All -> All selected',
    (tester) async {
      final rows = [
        {
          'id': 1,
          'name': 'Banana Chips',
          'category': 'Snacks',
          'price': '35.00',
          'stock': 10,
          'seller_ref': 'mobile:8',
          'seller': 'Seller One',
        },
      ];
      await http.runWithClient(
        () async {
          await openMarketplace(tester, products: rows);
          await tester.tap(find.widgetWithText(MarketplacePill, 'Meals'));
          await tester.pumpAndSettle();

          final card = find.byKey(const ValueKey('marketplace-empty-state'));
          expect(card, findsOneWidget);
          expect(
            find.descendant(
              of: card,
              matching: find.byIcon(LucideIcons.packageSearch),
            ),
            findsOneWidget,
          );
          final tile = tester.widget<Container>(
            find
                .ancestor(
                  of: find.byIcon(LucideIcons.packageSearch),
                  matching: find.byType(Container),
                )
                .first,
          );
          expect((tile.decoration as BoxDecoration).color, const Color(0xFFEEF0F8));
          expect(find.text('No meals yet'), findsOneWidget);
          final body = tester.widget<Text>(
            find.text(
              "Sellers haven't listed any meals. Check back soon or browse other categories.",
            ),
          );
          expect(body.style?.color, const Color(0xFF17172A));
          final browseAll = find.widgetWithText(FilledButton, 'Browse All');
          expect(browseAll, findsOneWidget);
          _expectNoGoldTextOrBorders(tester, card);

          await tester.tap(browseAll);
          await tester.pumpAndSettle();
          expect(find.text('Banana Chips'), findsOneWidget);
          final allChip = find.ancestor(
            of: find.text('All'),
            matching: find.byType(MarketplacePill),
          );
          final allMaterial = tester.widget<Material>(
            find.descendant(
              of: allChip,
              matching: find.byWidgetPredicate(
                (w) => w is Material && w.shape is StadiumBorder,
              ),
            ),
          );
          expect(allMaterial.color, const Color(0xFF1A1851));
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
        () => MockClient((request) async {
          if (request.url.path == '/api/products/approved/') {
            return http.Response(jsonEncode({'products': rows}), 200);
          }
          if (request.url.path == '/api/categories/') {
            return http.Response(
              jsonEncode({
                'categories': [
                  {'name': 'Meals'},
                  {'name': 'Snacks'},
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
    'narrow price filter shows No matches and Clear Filters resets filters',
    (tester) async {
      final rows = [
        {
          'id': 2,
          'name': 'Campus Hoodie',
          'category': 'Clothing and Merch',
          'price': '350.00',
          'stock': 5,
          'seller_ref': 'mobile:8',
          'seller': 'Seller One',
        },
      ];
      await http.runWithClient(
        () async {
          await openMarketplace(tester, products: rows);
          await tester.tap(
            find.byKey(const ValueKey('marketplace-category-filter')),
          );
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey('marketplace-filter-max-price')),
            '20',
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('marketplace-filter-apply')),
          );
          await tester.pumpAndSettle();

          final card = find.byKey(const ValueKey('marketplace-empty-state'));
          expect(card, findsOneWidget);
          expect(find.text('No matches'), findsOneWidget);
          expect(
            find.text(
              'No products fit your filters. Try a wider price range or fewer filters.',
            ),
            findsOneWidget,
          );
          final clear = find.widgetWithText(FilledButton, 'Clear Filters');
          expect(clear, findsOneWidget);
          _expectNoGoldTextOrBorders(tester, card);

          await tester.tap(clear);
          await tester.pumpAndSettle();
          expect(find.text('Campus Hoodie'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
        () => MockClient((request) async {
          if (request.url.path == '/api/products/approved/') {
            return http.Response(jsonEncode({'products': rows}), 200);
          }
          return http.Response('{"products":[]}', 200);
        }),
      );
    },
  );

  testWidgets(
    'only own products hidden shows Show My Products + Refresh and reveals own listings',
    (tester) async {
      final rows = [
        {
          'id': 3,
          'name': 'My Own Listing',
          'category': 'Snacks',
          'price': '45.00',
          'stock': 8,
          'seller_ref': 'mobile:7',
          'seller': 'Ana Test',
        },
      ];
      await http.runWithClient(
        () async {
          await openMarketplace(tester, products: rows);
          final card = find.byKey(const ValueKey('marketplace-empty-state'));
          expect(card, findsOneWidget);
          expect(find.text('No products yet'), findsOneWidget);
          expect(
            find.text(
              'The marketplace is still empty. Your own listings are hidden here.',
            ),
            findsOneWidget,
          );
          final showMine = find.widgetWithText(
            OutlinedButton,
            'Show My Products',
          );
          final refresh = find.widgetWithText(FilledButton, 'Refresh');
          expect(showMine, findsOneWidget);
          expect(refresh, findsOneWidget);
          _expectNoGoldTextOrBorders(tester, card);

          await tester.tap(showMine);
          await tester.pumpAndSettle();
          expect(find.text('My Own Listing'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
        () => MockClient((request) async {
          if (request.url.path == '/api/products/approved/') {
            return http.Response(jsonEncode({'products': rows}), 200);
          }
          return http.Response('{"products":[]}', 200);
        }),
      );
    },
  );

  testWidgets(
    'load error uses new card style, Retry, and fits 320px at 2.0x text without overflow',
    (tester) async {
      await http.runWithClient(
        () async {
          await openMarketplace(
            tester,
            products: const [],
            size: const Size(320, 640),
            textScale: 2.0,
          );
          final card = find.byKey(const ValueKey('marketplace-empty-state'));
          expect(card, findsOneWidget);
          expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
          expect(find.text('Unable to load products'), findsOneWidget);
          expect(find.widgetWithText(FilledButton, 'Retry'), findsOneWidget);
          _expectNoGoldTextOrBorders(tester, card);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
        () => MockClient((request) async {
          if (request.url.path == '/api/products/approved/') {
            return http.Response('error', 500);
          }
          return http.Response('{"categories":[]}', 200);
        }),
      );
    },
  );

  testWidgets('large text empty state with two buttons fits 320px without overflow', (
    tester,
  ) async {
    final rows = [
      {
        'id': 3,
        'name': 'My Own Listing',
        'category': 'Snacks',
        'price': '45.00',
        'stock': 8,
        'seller_ref': 'mobile:7',
        'seller': 'Ana Test',
      },
    ];
    await http.runWithClient(
      () async {
        await openMarketplace(
          tester,
          products: rows,
          size: const Size(320, 640),
          textScale: 2.0,
        );
        expect(find.text('Show My Products'), findsOneWidget);
        expect(find.text('Refresh'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
      () => MockClient((request) async {
        if (request.url.path == '/api/products/approved/') {
          return http.Response(jsonEncode({'products': rows}), 200);
        }
        return http.Response('{"products":[]}', 200);
      }),
    );
  });

  testWidgets('ProductsScreen uses packageSearch card style for empty catalog', (
    tester,
  ) async {
    await http.runWithClient(
      () async {
        await tester.pumpWidget(const MaterialApp(home: ProductsScreen()));
        await tester.pumpAndSettle();
        final card = find.byKey(const ValueKey('marketplace-empty-state'));
        expect(card, findsOneWidget);
        expect(
          find.descendant(
            of: card,
            matching: find.byIcon(LucideIcons.packageSearch),
          ),
          findsOneWidget,
        );
        expect(find.text('No products yet'), findsOneWidget);
        expect(
          find.text(
            'The marketplace is still empty. New products will show up here.',
          ),
          findsOneWidget,
        );
        expect(find.widgetWithText(FilledButton, 'Refresh'), findsOneWidget);
        _expectNoGoldTextOrBorders(tester, card);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
      () => MockClient((_) async => http.Response('{"products":[]}', 200)),
    );
  });
}
