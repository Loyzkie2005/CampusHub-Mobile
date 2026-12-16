import 'dart:async';
import 'dart:convert';
import 'package:campushub/module_app/models/product_item.dart';
import 'package:campushub/module_app/screens/home_page.dart';
import 'package:campushub/module_app/screens/product_details_screen.dart';
import 'package:campushub/module_app/screens/search_page.dart';
import 'package:campushub/module_app/widgets/home/home_preview_cards.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:campushub/module_app/services/facility_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'home_test_fixtures.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> showHome(
    WidgetTester tester,
    HomeTestCatalog catalog, {
    String? viewerRef,
    Future<List<ProductItem>> Function()? loadProducts,
    Future<FacilityServiceResult> Function()? loadFacilities,
    VoidCallback? onMarketplace,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomePage(
            firstName: 'User',
            showPromotionalBanners: false,
            onMarketplace: onMarketplace ?? () {},
            onFacilities: () {},
            onServices: () {},
            onRefresh: () async {},
            productBuilder: (product) => Text(product.name),
            catalog: catalog,
            viewerRef: viewerRef,
            loadProducts: loadProducts ?? () async => [],
            loadFacilities:
                loadFacilities ??
                () async => const FacilityServiceResult(success: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const PageStorageKey('home-scroll')),
      const Offset(0, -1000),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('empty catalogs hide their titles, actions and empty messages', (
    tester,
  ) async {
    await showHome(tester, HomeTestCatalog()..rows = []);
    expect(find.text('Marketplace'), findsNothing);
    expect(find.text('Facilities'), findsNothing);
    expect(find.text('Services'), findsNothing);
    expect(find.text('No services are currently available.'), findsNothing);
    expect(find.text('See All'), findsNothing);
    expect(
      find.text('No marketplace products are available right now.'),
      findsNothing,
    );
    expect(find.text('No facilities are currently listed.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  ProductItem listedProduct(String name, String? sellerRef) => ProductItem(
    name,
    '\u20b150.00',
    Icons.shopping_bag_outlined,
    Colors.white,
    sellerRef: sellerRef,
  );

  testWidgets(
    'own products remain visible in the general Marketplace section',
    (tester) async {
      await showHome(
        tester,
        HomeTestCatalog()..rows = [],
        viewerRef: 'mobile:7',
        loadProducts: () async => [
          listedProduct('My first product', 'mobile:7'),
          listedProduct('My second product', 'mobile:7'),
        ],
      );
      expect(find.text('Marketplace'), findsOneWidget);
      expect(find.text('See All'), findsOneWidget);
      expect(find.text('My first product'), findsOneWidget);
      expect(find.text('My second product'), findsOneWidget);
      expect(
        find.byKey(const PageStorageKey('home-preview-marketplace')),
        findsOneWidget,
      );
      expect(
        find.text('No marketplace products are available right now.'),
        findsNothing,
      );
      expect(
        find.text('Browse all products in the Marketplace.'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final (viewer, seller) in [
    ('mobile:7', 'mobile:8'),
    ('mobile:7', 'admin:7'),
    ('mobile:7', null),
    (null, 'mobile:7'),
  ]) {
    testWidgets('one visible product renders a card for $viewer / $seller', (
      tester,
    ) async {
      var opened = 0;
      await showHome(
        tester,
        HomeTestCatalog()..rows = [],
        viewerRef: viewer,
        loadProducts: () async => [
          listedProduct('One visible product', seller),
        ],
        onMarketplace: () => opened++,
      );
      expect(find.text('Marketplace'), findsOneWidget);
      expect(
        find.byKey(const PageStorageKey('home-preview-marketplace')),
        findsOneWidget,
      );
      expect(find.text('One visible product'), findsOneWidget);
      expect(
        find.text('Browse all products in the Marketplace.'),
        findsNothing,
      );
      expect(find.text('Facilities'), findsNothing);
      await tester.tap(find.text('See All'));
      expect(opened, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Marketplace includes owned listings within the six-card limit', (
    tester,
  ) async {
    await showHome(
      tester,
      HomeTestCatalog()..rows = [],
      viewerRef: 'mobile:7',
      loadProducts: () async => [
        listedProduct('My product', 'mobile:7'),
        for (var i = 1; i <= 7; i++)
          listedProduct('Other product $i', 'mobile:8'),
      ],
    );
    expect(find.text('My product'), findsOneWidget);
    for (var i = 1; i <= 5; i++) {
      expect(find.text('Other product $i'), findsOneWidget);
    }
    expect(find.text('Other product 6'), findsNothing);
    expect(find.text('Other product 7'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Marketplace error stays visible and Retry reveals one card', (
    tester,
  ) async {
    var calls = 0;
    await showHome(
      tester,
      HomeTestCatalog()..rows = [],
      viewerRef: 'mobile:7',
      loadProducts: () async {
        calls++;
        if (calls == 1) throw StateError('offline');
        return [listedProduct('Recovered product', 'mobile:8')];
      },
    );
    expect(find.text('Marketplace'), findsOneWidget);
    expect(find.text('Unable to load marketplace.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Recovered product'), findsOneWidget);
    expect(find.text('Unable to load marketplace.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one active service shows its title and catalog card', (
    tester,
  ) async {
    await showHome(tester, HomeTestCatalog());
    expect(find.text('Services'), findsOneWidget);
    expect(find.text('Test Laboratory'), findsOneWidget);
    expect(
      find.descendant(
        of: find.widgetWithText(HomeSectionHeader, 'Services'),
        matching: find.text('See All'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('services failure stays visible and Retry can reveal a service', (
    tester,
  ) async {
    final catalog = HomeTestCatalog()..fail = true;
    await showHome(tester, catalog);
    expect(find.text('Services'), findsOneWidget);
    expect(find.text('Unable to load services.'), findsOneWidget);
    catalog.fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(catalog.calls, 2);
    expect(find.text('Test Laboratory'), findsOneWidget);
    expect(find.text('Unable to load services.'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Home omits saved category highlights without removing catalogs',
    (tester) async {
      String? opened;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomePage(
              firstName: 'User',
              onMarketplace: () {},
              onFacilities: () {},
              onServices: () {},
              onRefresh: () async {},
              productBuilder: (product) => Text(product.name),
              catalog: HomeTestCatalog(),
              loadProducts: homeProducts,
              loadFacilities: homeFacilities,
              preferredCategories: const ['Snacks', 'Beverages'],
              onCategory: (id) => opened = id,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ActionChip), findsNothing);
      expect(find.text('Snacks'), findsNothing);
      expect(find.text('Beverages'), findsNothing);
      expect(opened, isNull);
      expect(find.byKey(const ValueKey('home-campus-banners')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  for (final (size, scale, brightness) in [
    (const Size(375, 812), 1.0, Brightness.light),
    (const Size(320, 844), 2.0, Brightness.dark),
    (const Size(844, 390), 1.0, Brightness.light),
  ]) {
    testWidgets(
      'Home sections preserve loaded data without duplicate search at $size/$scale',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final catalog = HomeTestCatalog()..rows = [];
        var productCalls = 0;
        var facilityCalls = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                disableAnimations: true,
              ),
              child: child!,
            ),
            home: Scaffold(
              body: HomePage(
                firstName: 'Ana',
                onMarketplace: () {},
                onFacilities: () {},
                onServices: () {},
                onRefresh: () async {},
                catalog: catalog,
                loadProducts: () {
                  productCalls++;
                  return homeProducts();
                },
                loadFacilities: () async {
                  facilityCalls++;
                  return const FacilityServiceResult(success: true);
                },
                productBuilder: (product) => Text(product.name),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final banner = find.byKey(const ValueKey('home-campus-banners'));
        expect(banner, findsOneWidget);
        expect(
          tester.getTopLeft(banner).dy,
          greaterThan(tester.getBottomLeft(find.text('Welcome Back, Ana')).dy),
        );
        expect(find.byKey(const ValueKey('home-search')), findsNothing);
        expect(find.byKey(const ValueKey('home-filter-button')), findsNothing);
        expect(find.byTooltip('Filter Home'), findsNothing);
        expect(find.text('Marketplace'), findsOneWidget);
        expect(find.text('Test Chocolate'), findsOneWidget);
        expect(find.text('Test Notebook'), findsOneWidget);
        await tester.drag(
          find.byKey(const PageStorageKey('home-scroll')),
          const Offset(0, -1200),
        );
        await tester.pumpAndSettle();
        expect(find.text('Facilities'), findsNothing);
        expect(find.text('No facilities are currently listed.'), findsNothing);
        expect(find.text('Services'), findsNothing);
        expect(find.text('No services are currently available.'), findsNothing);
        expect(productCalls, 1);
        expect(facilityCalls, 1);
        expect(catalog.calls, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Home opens focused dedicated search and reuses loaded catalogs',
    (tester) async {
      final catalog = HomeTestCatalog();
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomePage(
              firstName: 'User',
              onMarketplace: () {},
              onFacilities: () {},
              onServices: () {},
              onRefresh: () async {},
              catalog: catalog,
              loadProducts: () {
                calls++;
                return homeProducts();
              },
              loadFacilities: homeFacilities,
              productBuilder: (row) => Text(row.name),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      tester.state<HomePageState>(find.byType(HomePage)).openSearch();
      await tester.pumpAndSettle();
      expect(find.byType(SearchPage), findsOneWidget);
      final input = find.byKey(const ValueKey('catalog-search-input'));
      expect(tester.widget<TextField>(input).focusNode!.hasFocus, isTrue);
      await tester.enterText(input, 'Chocolate');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.textContaining('Test Chocolate'), findsWidgets);
      expect(find.text('Test Notebook'), findsNothing);
      expect(calls, 1);
      expect(catalog.calls, 1);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(SearchPage), findsNothing);
      expect(find.text('Test Notebook'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('loading, catalog failure and empty results remain distinct', (
    tester,
  ) async {
    final catalog = HomeTestCatalog()..rows = [];
    final pending = Completer<List<ProductItem>>();
    var fail = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomePage(
            firstName: '',
            onMarketplace: () {},
            onFacilities: () {},
            onServices: () {},
            onRefresh: () async {},
            catalog: catalog,
            loadProducts: () => pending.future,
            loadFacilities: () async => FacilityServiceResult(success: !fail),
            productBuilder: (row) => Text(row.name),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    pending.complete([]);
    await tester.pumpAndSettle();
    expect(
      find.text('No marketplace products are available right now.'),
      findsNothing,
    );
    expect(find.text('Marketplace'), findsNothing);
    expect(find.text('Unable to load facilities.'), findsOneWidget);
    expect(find.text('No facilities are currently listed.'), findsNothing);
    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Unable to load facilities.'), findsNothing);
    expect(find.text('Facilities'), findsNothing);
    expect(find.text('No facilities are currently listed.'), findsNothing);
    expect(find.text('Services'), findsNothing);
    expect(find.text('No services are currently available.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Home quietly polls approved products every 15s without spinner, includes owned listings, and skips unchanged rebuilds',
    (tester) async {
      var products = <ProductItem>[
        ProductItem(
          'Initial Item',
          '\u20b150.00',
          Icons.shopping_bag_outlined,
          Colors.white,
          id: 1,
          stock: 10,
          soldCount: 0,
          sellerRef: 'mobile:8',
        ),
      ];
      var calls = 0;
      var builds = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomePage(
              firstName: 'User',
              showPromotionalBanners: false,
              onMarketplace: () {},
              onFacilities: () {},
              onServices: () {},
              onRefresh: () async {},
              viewerRef: 'mobile:7',
              catalog: HomeTestCatalog()..rows = [],
              loadFacilities: () async =>
                  const FacilityServiceResult(success: true),
              loadProducts: () async {
                calls++;
                return products;
              },
              productBuilder: (product) {
                builds++;
                return Text(product.name);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.text('Initial Item'), findsOneWidget);
      final initialBuilds = builds;

      // Unchanged response at 15s: polls once, no rebuilds, no spinner.
      await tester.pump(const Duration(seconds: 15));
      expect(calls, 2);
      expect(builds, initialBuilds);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      // Two new published listings, including one belonging to the viewer, appear in general browsing.
      products = [
        ...products,
        ProductItem(
          'Own Approved Item',
          '\u20b160.00',
          Icons.shopping_bag_outlined,
          Colors.white,
          id: 2,
          stock: 5,
          soldCount: 0,
          sellerRef: 'mobile:7',
        ),
        ProductItem(
          'Newly Approved Pizza',
          '\u20b1250.00',
          Icons.shopping_bag_outlined,
          Colors.white,
          id: 3,
          stock: 20,
          soldCount: 0,
          sellerRef: 'mobile:9',
        ),
      ];
      await tester.pump(const Duration(seconds: 15));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.pumpAndSettle();
      expect(calls, 3);
      expect(find.text('Newly Approved Pizza'), findsOneWidget);
      expect(find.text('Own Approved Item'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Home quiet refresh keeps current list when offline, pauses in background, resumes immediately, and stops on dispose',
    (tester) async {
      var products = <ProductItem>[
        ProductItem(
          'Saved Item',
          '\u20b150.00',
          Icons.shopping_bag_outlined,
          Colors.white,
          id: 1,
          stock: 10,
          soldCount: 0,
          sellerRef: 'mobile:8',
        ),
      ];
      var calls = 0;
      var fail = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomePage(
              firstName: 'User',
              showPromotionalBanners: false,
              onMarketplace: () {},
              onFacilities: () {},
              onServices: () {},
              onRefresh: () async {},
              viewerRef: 'mobile:7',
              catalog: HomeTestCatalog()..rows = [],
              loadFacilities: () async =>
                  const FacilityServiceResult(success: true),
              loadProducts: () async {
                calls++;
                if (fail) throw StateError('offline');
                return products;
              },
              productBuilder: (product) => Text(product.name),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.text('Saved Item'), findsOneWidget);

      // Server offline during quiet poll: keeps current list without error banner.
      fail = true;
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(find.text('Saved Item'), findsOneWidget);
      expect(find.text('Unable to load marketplace.'), findsNothing);

      // Backgrounded: timer ticks do not poll while paused.
      fail = false;
      products = [
        ...products,
        ProductItem(
          'Resumed Item',
          '\u20b175.00',
          Icons.shopping_bag_outlined,
          Colors.white,
          id: 4,
          stock: 8,
          soldCount: 0,
          sellerRef: 'mobile:8',
        ),
      ];
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 30));
      expect(calls, 2);
      expect(find.text('Resumed Item'), findsNothing);

      // Returning to foreground refreshes immediately.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(calls, 3);
      expect(find.text('Resumed Item'), findsOneWidget);

      // Disposing stops the timer with no post-dispose setState.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 30));
      expect(calls, 3);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'new-product banner shows after approval, opens details on View, auto-hides, and ignores edits/own/initial load',
    (tester) async {
      var products = <ProductItem>[
        ProductItem(
          'Initial Chips',
          '\u20b145.00',
          Icons.shopping_bag_outlined,
          Colors.white,
          id: 1,
          stock: 10,
          soldCount: 0,
          sellerRef: 'mobile:8',
        ),
      ];
      Widget buildHome({bool active = true}) => MaterialApp(
        home: Scaffold(
          body: HomePage(
            firstName: 'Buyer',
            active: active,
            showPromotionalBanners: false,
            onMarketplace: () {},
            onFacilities: () {},
            onServices: () {},
            onRefresh: () async {},
            viewerRef: 'mobile:7',
            catalog: HomeTestCatalog()..rows = [],
            loadFacilities: () async =>
                const FacilityServiceResult(success: true),
            loadProducts: () async => products,
            productBuilder: (p) => Text('${p.name} (${p.price}, ${p.stock})'),
          ),
        ),
      );

      await http.runWithClient(
        () async {
          await tester.pumpWidget(buildHome());
          await tester.pumpAndSettle();
          // Banner never shows on first app load.
          expect(find.byType(MaterialBanner), findsNothing);
          expect(find.text('Initial Chips (₱45.00, 10)'), findsOneWidget);

          // Stock/price change only → card updates, no banner.
          products = [
            ProductItem(
              'Initial Chips',
              '\u20b140.00',
              Icons.shopping_bag_outlined,
              Colors.white,
              id: 1,
              stock: 8,
              soldCount: 0,
              sellerRef: 'mobile:8',
            ),
          ];
          await tester.pump(const Duration(seconds: 15));
          await tester.pumpAndSettle();
          expect(find.text('Initial Chips (₱40.00, 8)'), findsOneWidget);
          expect(find.byType(MaterialBanner), findsNothing);

          // Buyer's own newly approved product → no banner.
          products = [
            ...products,
            ProductItem(
              'My Own Muffin',
              '\u20b155.00',
              Icons.shopping_bag_outlined,
              Colors.white,
              id: 2,
              stock: 5,
              soldCount: 0,
              sellerRef: 'mobile:7',
            ),
          ];
          await tester.pump(const Duration(seconds: 15));
          await tester.pumpAndSettle();
          expect(find.byType(MaterialBanner), findsNothing);

          // Another seller's product approved → banner + card; View opens ProductDetailsScreen.
          products = [
            ...products,
            ProductItem(
              'Matcha Latte',
              '\u20b185.00',
              Icons.shopping_bag_outlined,
              Colors.white,
              id: 3,
              stock: 15,
              soldCount: 0,
              sellerRef: 'mobile:8',
            ),
          ];
          await tester.pump(const Duration(seconds: 15));
          await tester.pumpAndSettle();
          expect(find.byType(MaterialBanner), findsOneWidget);
          expect(
            find.text('New in Marketplace: Matcha Latte · ₱85.00'),
            findsOneWidget,
          );
          expect(find.text('Matcha Latte (₱85.00, 15)'), findsOneWidget);

          await tester.tap(find.text('View'));
          await tester.pumpAndSettle();
          expect(find.byType(MaterialBanner), findsNothing);
          expect(find.byType(ProductDetailsScreen), findsOneWidget);
          final details = tester.widget<ProductDetailsScreen>(
            find.byType(ProductDetailsScreen),
          );
          expect(details.id, 3);
          expect(details.name, 'Matcha Latte');

          // Return to Home; two approvals between checks → "Pizza and 1 more", auto-hides after 4s.
          Navigator.of(tester.element(find.byType(ProductDetailsScreen))).pop();
          await tester.pumpAndSettle();
          products = [
            ...products,
            ProductItem(
              'Pizza',
              '\u20b1250.00',
              Icons.shopping_bag_outlined,
              Colors.white,
              id: 4,
              stock: 10,
              soldCount: 0,
              sellerRef: 'mobile:9',
            ),
            ProductItem(
              'Brownies',
              '\u20b165.00',
              Icons.shopping_bag_outlined,
              Colors.white,
              id: 5,
              stock: 12,
              soldCount: 0,
              sellerRef: 'mobile:10',
            ),
          ];
          await tester.pump(const Duration(seconds: 15));
          await tester.pumpAndSettle();
          expect(find.byType(MaterialBanner), findsOneWidget);
          expect(
            find.text('New in Marketplace: Pizza and 1 more'),
            findsOneWidget,
          );

          await tester.pump(const Duration(seconds: 4));
          await tester.pumpAndSettle();
          expect(find.byType(MaterialBanner), findsNothing);

          // Navigating away from Home (active=false) hides an active banner cleanly.
          products = [
            ...products,
            ProductItem(
              'Iced Coffee',
              '\u20b175.00',
              Icons.shopping_bag_outlined,
              Colors.white,
              id: 6,
              stock: 20,
              soldCount: 0,
              sellerRef: 'mobile:8',
            ),
          ];
          await tester.pump(const Duration(seconds: 11));
          await tester.pumpAndSettle();
          expect(find.byType(MaterialBanner), findsOneWidget);

          await tester.pumpWidget(buildHome(active: false));
          await tester.pumpAndSettle();
          expect(find.byType(MaterialBanner), findsNothing);
          expect(tester.takeException(), isNull);
        },
        () => MockClient(
          (request) async => http.Response(jsonEncode({'products': []}), 200),
        ),
      );
    },
  );

  testWidgets(
    'Home popularity remains sales-first even when preferences change',
    (tester) async {
      final catalogItems = [
        ProductItem(
          'Top Notebook',
          '₱50.00',
          Icons.shopping_bag_outlined,
          Colors.white,
          id: 1,
          category: 'School Supplies',
          soldCount: 25,
          sellerRef: 'mobile:8',
        ),
        ProductItem(
          'Campus Pen',
          '₱20.00',
          Icons.shopping_bag_outlined,
          Colors.white,
          id: 2,
          category: 'School Supplies',
          soldCount: 15,
          sellerRef: 'mobile:8',
        ),
        ProductItem(
          'Iced Tea',
          '₱35.00',
          Icons.local_cafe_outlined,
          Colors.white,
          id: 3,
          category: 'Beverages',
          soldCount: 5,
          sellerRef: 'mobile:8',
        ),
        ProductItem(
          'Banana Cue',
          '₱25.00',
          Icons.fastfood_outlined,
          Colors.white,
          id: 4,
          category: 'Snacks',
          soldCount: 10,
          sellerRef: 'mobile:8',
        ),
      ];

      Widget buildWithPrefs(List<String> prefs) => MaterialApp(
        home: Scaffold(
          body: HomePage(
            firstName: 'Ana',
            showPromotionalBanners: false,
            preferredCategories: prefs,
            onMarketplace: () {},
            onFacilities: () {},
            onServices: () {},
            onRefresh: () async {},
            catalog: HomeTestCatalog()..rows = [],
            loadProducts: () async => catalogItems,
            loadFacilities: () async =>
                const FacilityServiceResult(success: true),
            productBuilder: (product) => Text(product.name),
          ),
        ),
      );

      await tester.pumpWidget(buildWithPrefs(const ['Snacks', 'Beverages']));
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(find.text('Banana Cue')).dx,
        lessThan(tester.getTopLeft(find.text('Iced Tea')).dx),
      );
      expect(
        tester.getTopLeft(find.text('Top Notebook')).dx,
        lessThan(tester.getTopLeft(find.text('Iced Tea')).dx),
      );

      // Preferences do not override higher completed, paid sales.
      await tester.pumpWidget(buildWithPrefs(const ['School Supplies']));
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(find.text('Top Notebook')).dx,
        lessThan(tester.getTopLeft(find.text('Banana Cue')).dx),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
