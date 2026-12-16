import 'dart:async';
import 'dart:convert';

import 'package:campushub/module_app/config/api_config.dart';
import 'package:campushub/module_app/screens/home_page.dart';
import 'package:campushub/module_app/theme/app_typography.dart';
import 'package:campushub/module_app/models/product_item.dart';
import 'package:campushub/module_app/widgets/marketplace/product_card.dart';
import 'package:campushub/module_app/widgets/home/home_preview_cards.dart';
import 'package:campushub/module_app/services/product_service.dart';
import 'package:campushub/module_app/services/buyer_recommendation_signals.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_fixtures.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => ApiConfig.recordWorkingBaseUrl(ApiConfig.baseUrl));

  Future<void> showHome(
    WidgetTester tester, {
    Future<RecommendedFeed> Function()? load,
    VoidCallback? onMarketplace,
    List<String> preferredCategories = const [],
    ThemeData? theme,
    String? viewerRef,
    Future<List<ProductItem>> Function()? loadProducts,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: HomePage(
            firstName: 'User',
            viewerRef: viewerRef,
            preferredCategories: preferredCategories,
            active: false,
            onMarketplace: onMarketplace ?? () {},
            onFacilities: () {},
            onServices: () {},
            onRefresh: () async {},
            productBuilder: (product) => Text(product.name),
            catalog: HomeTestCatalog()..rows = [],
            loadProducts: loadProducts ?? homeProducts,
            loadFacilities: homeFacilities,
            loadRecommended: load,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  for (final brightness in Brightness.values) {
    testWidgets('Best Sellers stays white with navy controls in $brightness', (
      tester,
    ) async {
      await showHome(
        tester,
        viewerRef: 'mobile:7',
        theme: AppTypography.theme(
          ThemeData(
            brightness: brightness,
            colorSchemeSeed: brightness == Brightness.dark
                ? HomeAppColors.gold
                : HomeAppColors.navy,
          ),
        ),
      );
      final header = find.widgetWithText(HomeSectionHeader, 'Best Sellers');
      await tester.scrollUntilVisible(
        header,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: header, matching: find.text('See All')),
      );
      await tester.pumpAndSettle();

      final page = tester.widget<Scaffold>(find.byType(Scaffold));
      final bar = tester.widget<AppBar>(find.byType(AppBar));
      expect(page.backgroundColor, Colors.white);
      expect(bar.backgroundColor, Colors.white);
      expect(bar.surfaceTintColor, Colors.transparent);
      expect(bar.scrolledUnderElevation, 0);
      final title = tester.element(find.text('Best Sellers'));
      expect(DefaultTextStyle.of(title).style.color, HomeAppColors.navy);
      final back = tester.element(find.byType(BackButtonIcon));
      expect(IconTheme.of(back).color, HomeAppColors.navy);
      expect(find.byType(ProductCard), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(header, findsOneWidget);
    });
  }

  testWidgets('active Home refreshes only for the signed-in buyer signal', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomePage(
            firstName: 'User',
            viewerRef: 'mobile:73',
            active: true,
            showPromotionalBanners: false,
            onMarketplace: () {},
            onFacilities: () {},
            onServices: () {},
            onRefresh: () async {},
            productBuilder: (p) => Text(p.name),
            catalog: HomeTestCatalog()..rows = [],
            loadProducts: homeProducts,
            loadFacilities: homeFacilities,
            loadRecommended: () async {
              calls++;
              return RecommendedFeed(
                products: [
                  ProductItem.fromJson({
                    'id': 800 + calls,
                    'name': 'Recommendation $calls',
                    'price': '20',
                    'stock': 5,
                  }),
                ],
                personalized: calls > 1,
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('Popular Now'), findsNothing);
    expect(find.text('Best Sellers'), findsOneWidget);
    BuyerRecommendationSignals.changed(74);
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, 1);
    BuyerRecommendationSignals.changed(73);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Recommended for You'), findsOneWidget);
    expect(find.text('Recommendation 2'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  final section = find.byKey(const ValueKey('home-recommended'));

  for (final personalized in [true, false]) {
    testWidgets(
      'Home labels the ${personalized ? 'personal' : 'popular'} feed',
      (tester) async {
        var opened = 0;
        await showHome(
          tester,
          load: () async => RecommendedFeed(
            products: await homeProducts(),
            personalized: personalized,
          ),
          onMarketplace: () => opened++,
        );
        expect(section, findsOneWidget);
        expect(
          find.text(personalized ? 'Recommended for You' : 'Popular Now'),
          findsOneWidget,
        );
        expect(find.text('Based on your activity'), findsNothing);
        expect(find.text('What students are checking out'), findsNothing);
        expect(
          tester.getTopLeft(section).dy,
          greaterThanOrEqualTo(
            tester
                .getBottomLeft(
                  find.byKey(const ValueKey('home-campus-banners')),
                )
                .dy,
          ),
        );
        expect(
          tester.getBottomLeft(section).dy,
          lessThan(tester.getTopLeft(find.text('Marketplace')).dy),
        );
        await tester.tap(
          find.descendant(of: section, matching: find.text('See All')),
        );
        await tester.pumpAndSettle();
        expect(opened, 0);
        expect(
          find.widgetWithText(
            AppBar,
            personalized ? "Recommended for You" : "Popular Now",
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'signed-in buyer sees sales leaders independently of personalized feed',
    (tester) async {
      ProductItem product(int id, String name, int sold, int stock) =>
          ProductItem.fromJson({
            'id': id,
            'name': name,
            'price': '20',
            'sold_count': sold,
            'stock': stock,
          });
      final leader = product(901, '80 paid units', 80, 5);
      final second = product(902, '20 paid units', 20, 4);
      final unavailable = product(903, '100 sold but unavailable', 100, 0);
      final unsold = product(904, 'Personal choice', 0, 8);
      var personalized = false;
      await showHome(
        tester,
        viewerRef: 'mobile:73',
        loadProducts: () async => [unsold, second, unavailable, leader],
        load: () async => RecommendedFeed(
          products: personalized ? [unsold, leader] : [leader, second],
          personalized: personalized,
          mode: personalized ? 'personalized' : 'popular',
        ),
      );
      final best = find.byKey(
        const PageStorageKey('home-preview-best-sellers'),
      );
      Finder inBest(String text) =>
          find.descendant(of: best, matching: find.text(text));
      expect(find.text('Popular Now'), findsNothing);
      expect(find.text('Best Sellers'), findsOneWidget);
      expect(find.text('Marketplace'), findsOneWidget);
      expect(inBest('80 paid units'), findsOneWidget);
      expect(
        tester.getTopLeft(inBest('80 paid units')).dx,
        lessThan(tester.getTopLeft(inBest('20 paid units')).dx),
      );
      expect(inBest('100 sold but unavailable'), findsNothing);
      expect(inBest('Personal choice'), findsNothing);
      personalized = true;
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pumpAndSettle();
      expect(find.text('Recommended for You'), findsOneWidget);
      expect(find.text('Best Sellers'), findsOneWidget);
      expect(inBest('80 paid units'), findsOneWidget);
      expect(inBest('20 paid units'), findsOneWidget);
      expect(find.text('Popular Now'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Popular Now preserves server sales ranking over preferences', (
    tester,
  ) async {
    final items = [
      ProductItem.fromJson({
        'id': 100,
        'name': 'Paid sales leader',
        'price': '20',
        'stock': 4,
        'sold_count': 10,
        'category': 'Snacks',
      }),
      ProductItem.fromJson({
        'id': 101,
        'name': 'Interest only',
        'price': '20',
        'stock': 4,
        'sold_count': 0,
        'category': 'School Supplies',
      }),
    ];
    await showHome(
      tester,
      preferredCategories: const ['School Supplies'],
      load: () async => RecommendedFeed(
        products: items,
        personalized: false,
        mode: 'popular',
      ),
    );
    expect(find.text('Popular Now'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Paid sales leader')).dx,
      lessThan(tester.getTopLeft(find.text('Interest only')).dx),
    );
    expect(find.text('Marketplace'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty popularity refresh restores ordinary catalog products', (
    tester,
  ) async {
    var calls = 0;
    await showHome(
      tester,
      load: () async {
        calls++;
        return RecommendedFeed(
          products: calls == 1 ? await homeProducts() : [],
          personalized: false,
          mode: 'popular',
        );
      },
    );
    expect(find.text('Popular Now'), findsOneWidget);
    await tester
        .widget<RefreshIndicator>(find.byType(RefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();
    expect(find.text('Popular Now'), findsNothing);
    expect(find.text('Marketplace'), findsOneWidget);
    expect(find.text('Test Chocolate'), findsOneWidget);
    expect(find.text('Test Notebook'), findsOneWidget);
  });

  testWidgets('empty and failed optional feeds hide the whole section', (
    tester,
  ) async {
    for (final load in <Future<RecommendedFeed> Function()>[
      () async => const RecommendedFeed(products: [], personalized: false),
      () async => throw StateError('offline'),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await showHome(tester, load: load);
      expect(section, findsNothing);
      expect(find.text('Recommended for You'), findsNothing);
      expect(find.text('Popular Now'), findsNothing);
      expect(find.text('Marketplace'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'feed starts when the account arrives and shares the catalog loader',
    (tester) async {
      await showHome(tester);
      expect(section, findsNothing);
      final pending = Completer<RecommendedFeed>();
      await showHome(tester, load: () => pending.future);
      expect(
        find.descendant(
          of: section,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      pending.complete(
        RecommendedFeed(products: await homeProducts(), personalized: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('Recommended for You'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('refresh reloads optional feed without waiting for it', (
    tester,
  ) async {
    var calls = 0;
    final pending = Completer<RecommendedFeed>();
    await showHome(
      tester,
      load: () async {
        calls++;
        if (calls == 1) {
          return RecommendedFeed(
            products: await homeProducts(),
            personalized: false,
          );
        }
        return pending.future;
      },
    );
    final refresh = tester.widget<RefreshIndicator>(
      find.byType(RefreshIndicator),
    );
    await refresh.onRefresh();
    await tester.pump();
    expect(calls, 2);
    expect(
      find.descendant(
        of: section,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    pending.complete(
      RecommendedFeed(products: await homeProducts(), personalized: true),
    );
    await tester.pumpAndSettle();
    expect(find.text('Recommended for You'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(320, 844), const Size(844, 390)]) {
    testWidgets('recommendations fit $size with large text', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: HomePage(
              firstName: '',
              active: false,
              showPromotionalBanners: false,
              onMarketplace: () {},
              onFacilities: () {},
              onServices: () {},
              onRefresh: () async {},
              productBuilder: (product) => Text(product.name),
              catalog: HomeTestCatalog()..rows = [],
              loadProducts: homeProducts,
              loadFacilities: homeFacilities,
              loadRecommended: () async => RecommendedFeed(
                products: await homeProducts(),
                personalized: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(section, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'buyer Home uses matching Marketplace cards for one recommendation and eligible purchase sections',
    (tester) async {
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final favorite = ProductItem.fromJson({
        'id': 101,
        'name': 'Personal match',
        'price': '25',
        'stock': 8,
        'seller_ref': 'mobile:9',
      });
      final best = ProductItem.fromJson({
        'id': 102,
        'name': 'Paid best seller',
        'price': '35',
        'stock': 5,
        'sold_count': 9,
        'seller_ref': 'mobile:9',
      });
      final unsold = ProductItem.fromJson({
        'id': 103,
        'name': 'Unsold product',
        'price': '35',
        'stock': 5,
        'sold_count': 0,
        'seller_ref': 'mobile:9',
      });
      final unavailable = ProductItem.fromJson({
        'id': 104,
        'name': 'Out of stock',
        'price': '35',
        'stock': 0,
        'sold_count': 99,
        'seller_ref': 'mobile:9',
      });
      final bundle = ProductItem.fromJson({
        'id': 105,
        'name': 'Approved combo',
        'price': '45',
        'stock': 4,
        'seller_ref': 'mobile:9',
        'product_type': 'bundle',
        'bundle': {
          'available': 4,
          'components': [
            {
              'product_id': 102,
              'product_name': 'Paid best seller',
              'required_quantity': 1,
            },
            {
              'product_id': 103,
              'product_name': 'Unsold product',
              'required_quantity': 1,
            },
          ],
        },
      });
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: HomePage(
              firstName: '',
              active: false,
              viewerRef: 'mobile:7',
              showPromotionalBanners: false,
              showWelcomeGreeting: false,
              onMarketplace: () {},
              onFacilities: () {},
              onServices: () {},
              onRefresh: () async {},
              catalog: HomeTestCatalog()..rows = [],
              loadProducts: () async => [
                favorite,
                best,
                unsold,
                unavailable,
                bundle,
              ],
              loadFacilities: homeFacilities,
              loadRecommended: () async => RecommendedFeed(
                products: [favorite],
                personalized: true,
                mode: 'personalized',
              ),
              productBuilder: (p) =>
                  MarketplacePreviewCard(product: p, viewerRef: 'mobile:7'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home-favorites')), findsNothing);
      expect(find.byKey(const ValueKey('home-buy-again')), findsNothing);
      expect(find.text('Buy Again'), findsNothing);
      expect(find.text('Recommended for You'), findsOneWidget);
      final match = find.byKey(const ValueKey('product-card-101'));
      expect(match, findsOneWidget);
      final marketplace = find.byKey(
        const PageStorageKey('home-preview-marketplace'),
      );
      final marketplaceCard = find.descendant(
        of: marketplace,
        matching: find.byKey(const ValueKey('product-card-103')),
      );
      final recommendedSize = tester.getSize(match);
      expect(tester.getSize(marketplaceCard), recommendedSize);
      expect(recommendedSize.width, lessThan(288));
      expect(recommendedSize.height, greaterThan(recommendedSize.width));
      final sharedCard = find.ancestor(
        of: match,
        matching: find.byType(ProductCard),
      );
      expect(tester.widget<ProductCard>(sharedCard).compact, isFalse);
      expect(find.byKey(const ValueKey('product-cart-101')), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Best Sellers'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Best Sellers'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Recommended Bundles'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Recommended Bundles'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    'Home personal-only feed sends only the current account favorite IDs',
    () async {
      SharedPreferences.setMockInitialValues({
        'campushub_logged_user': jsonEncode({'id': 73, 'role': 'User'}),
        'campushub_chat_token': 'isolated-token',
        'campushub_favorite_products:mobile:73': ['id:5', 'id:8'],
        'campushub_favorite_products:mobile:74': ['id:99'],
      });
      final feed = await http.runWithClient(
        () => ProductService.fetchRecommendedFeed(
          userId: 73,
          personalizedOnly: true,
        ),
        () => MockClient((request) async {
          expect(request.url.queryParameters['favorite_ids'], '5,8');
          expect(request.url.queryParameters['personalized_only'], '1');
          expect(request.headers['authorization'], 'Bearer isolated-token');
          return http.Response(
            jsonEncode({
              'products': [
                {'id': 10, 'name': 'Associated snack'},
              ],
              'mode': 'personalized',
              'personalized': true,
              'personalized_only': true,
            }),
            200,
          );
        }),
      );
      expect(feed.products.single.id, 10);
    },
  );

  test(
    'feed service maps product rows and sends the user without personal-only flag',
    () async {
      for (final personalized in [true, false]) {
        final feed = await http.runWithClient(
          () => ProductService.fetchRecommendedFeed(userId: 73, limit: 4),
          () => MockClient((request) async {
            expect(request.url.path, '/api/products/recommended/');
            expect(request.url.queryParameters, {
              'user_id': '73',
              'limit': '4',
            });
            return http.Response(
              jsonEncode({
                'products': [
                  {'id': 7, 'name': 'Rice meal'},
                ],
                'personalized': personalized,
              }),
              200,
            );
          }),
        );
        expect(feed.products.single.id, 7);
        expect(feed.personalized, personalized);
      }
    },
  );

  test(
    'optional service returns empty data for bad HTTP, JSON and transport',
    () async {
      for (final response in [
        http.Response('offline', 500),
        http.Response('<html>', 200),
        http.Response('{}', 200),
      ]) {
        final feed = await http.runWithClient(
          () => ProductService.fetchRecommendedFeed(userId: null),
          () => MockClient((_) async => response),
        );
        expect(feed.products, isEmpty);
        expect(feed.personalized, isFalse);
      }
      final feed = await http.runWithClient(
        () => ProductService.fetchRecommendedFeed(userId: 73),
        () => MockClient((_) async => throw http.ClientException('offline')),
      );
      expect(feed.products, isEmpty);
      expect(feed.personalized, isFalse);
    },
  );
}
