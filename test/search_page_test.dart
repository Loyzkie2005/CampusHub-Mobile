import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:campushub/module_app/models/product_item.dart';
import 'package:campushub/module_app/models/service_item.dart';
import 'package:campushub/module_app/screens/facility_details_screen.dart';
import 'package:campushub/module_app/screens/product_details_screen.dart';
import 'package:campushub/module_app/screens/search_page.dart';
import 'package:campushub/module_app/services/facility_service.dart';
import 'package:campushub/module_app/services/search_history_service.dart';
import 'package:campushub/module_app/theme/marketplace_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_fixtures.dart';

Future<List<ProductItem>> noRecommendations() async => [];

Future<List<Map<String, dynamic>>> noOrders() async => const [];

Future<void> openSearch(
  WidgetTester tester, {
  Future<List<ProductItem>> Function() products = homeProducts,
  Future<List<ProductItem>> Function() recommendations = noRecommendations,
  Future<List<Map<String, dynamic>>> Function() orders = noOrders,
  Future<FacilityServiceResult> Function() facilities = homeFacilities,
  HomeTestCatalog? catalog,
  double scale = 1,
  Brightness brightness = Brightness.light,
}) async {
  if (Platform.environment['SEARCH_REVIEW_DIR'] != null) {
    await tester.runAsync(() async {
      for (final family in [
        'Ahem',
        'Montserrat',
        'Montserrat_regular',
        'Montserrat_500',
        'Montserrat_600',
        'Montserrat_700',
      ]) {
        await (FontLoader(family)..addFont(
              rootBundle.load('assets/fonts/Montserrat-VariableFont_wght.ttf'),
            ))
            .load();
      }
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
  }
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
      home: RepaintBoundary(
        key: const ValueKey('search-review'),
        child: SearchPage(
          loadProducts: products,
          loadFacilities: facilities,
          loadRecommendations: recommendations,
          loadOrders: orders,
          catalog: catalog ?? HomeTestCatalog(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> captureSearch(WidgetTester tester, String name) async {
  final directory = Platform.environment['SEARCH_REVIEW_DIR'];
  if (directory == null) return;
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('search-review')),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(directory).createSync(recursive: true);
    File('$directory/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final input = find.byKey(const ValueKey('catalog-search-input'));

  testWidgets('round chevron back button pops SearchPage', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => SearchPage(
                    loadProducts: homeProducts,
                    loadFacilities: homeFacilities,
                    catalog: HomeTestCatalog(),
                  ),
                ),
              ),
              child: const Text('Go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Go'));
    await tester.pumpAndSettle();
    expect(find.byType(SearchPage), findsOneWidget);

    final backFinder = find.byTooltip('Back');
    expect(backFinder, findsOneWidget);
    final backButton = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(LucideIcons.chevronLeft),
        matching: find.byType(IconButton),
      ),
    );
    expect((backButton.icon as Icon).icon, LucideIcons.chevronLeft);
    expect(
      backButton.style?.backgroundColor?.resolve({}),
      ProductDetailsColors.headerControlSurface,
    );
    expect(backButton.style?.shape?.resolve({}), isA<CircleBorder>());

    await tester.tap(backFinder);
    await tester.pumpAndSettle();
    expect(find.byType(SearchPage), findsNothing);
    expect(find.text('Go'), findsOneWidget);
  });

  testWidgets(
    'idle view omits old discovery headings and shows white canvas + focused search bar',
    (tester) async {
      await openSearch(tester);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
        Colors.white,
      );
      expect(tester.widget<TextField>(input).focusNode!.hasFocus, isTrue);
      for (final removed in [
        'Search Suggestions',
        'Picked for you',
        'Recently Added Products',
        'Explore Available Products',
        'See all categories',
      ]) {
        expect(find.text(removed), findsNothing);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'recent searches deduplicates case-insensitively, removes one, clears all, and caps at 10',
    (tester) async {
      await openSearch(tester);

      for (var i = 1; i <= 11; i++) {
        await tester.enterText(input, 'item $i');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();

      var history = await SearchHistoryService.instance.searches();
      expect(history.length, 10);
      expect(history.first, 'item 11');
      expect(history.contains('item 1'), isFalse);

      await tester.enterText(input, 'pizza');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tester.enterText(input, 'chocolate');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tester.enterText(input, 'Pizza');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();

      await SearchHistoryService.instance.addViewed(101);
      history = await SearchHistoryService.instance.searches();
      expect(history.first, 'Pizza');
      expect(history.where((e) => e.toLowerCase() == 'pizza').length, 1);
      expect(find.text('Recent searches'), findsOneWidget);
      expect(find.text('Pizza'), findsOneWidget);

      final recentSection = find.byKey(const ValueKey('recent-searches-section'));
      expect(
        find.descendant(of: recentSection, matching: find.byType(Container)),
        findsNothing,
      );
      expect(tester.getRect(find.text('Pizza')).height, greaterThan(0));
      final pizzaRow = find.ancestor(
        of: find.text('Pizza'),
        matching: find.byType(InkWell),
      );
      expect(tester.getRect(pizzaRow).height, greaterThanOrEqualTo(48));

      await tester.tap(find.byTooltip('Remove').first);
      await tester.pumpAndSettle();
      expect(find.text('Pizza'), findsNothing);
      expect(find.text('Recent searches'), findsOneWidget);

      await tester.tap(find.text('Clear all'));
      await tester.pumpAndSettle();
      expect(find.text('Clear recent searches?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Recent searches'), findsOneWidget);
      expect(await SearchHistoryService.instance.searches(), isNotEmpty);

      await tester.tap(find.text('Clear all'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm-clear-searches-button')));
      await tester.pumpAndSettle();
      expect(find.text('Recent searches'), findsNothing);
      expect(await SearchHistoryService.instance.searches(), isEmpty);
      expect(await SearchHistoryService.instance.viewed(), [101]);
    },
  );

  testWidgets(
    'recent searches and recently viewed are scoped per logged-in user',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'campushub_logged_user': jsonEncode({'id': 101, 'username': 'user-a'}),
      });
      await SearchHistoryService.instance.addSearch('account a snack');
      await SearchHistoryService.instance.addViewed(55);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'campushub_logged_user',
        jsonEncode({'id': 202, 'username': 'user-b'}),
      );
      await SearchHistoryService.instance.addSearch('account b book');
      await SearchHistoryService.instance.addViewed(88);

      expect(await SearchHistoryService.instance.searches(), [
        'account b book',
      ]);
      expect(await SearchHistoryService.instance.viewed(), [88]);

      await prefs.setString(
        'campushub_logged_user',
        jsonEncode({'id': 101, 'username': 'user-a'}),
      );
      expect(await SearchHistoryService.instance.searches(), [
        'account a snack',
      ]);
      expect(await SearchHistoryService.instance.viewed(), [55]);
    },
  );

  testWidgets(
    'trending on campus hides with zero orders/bookings and ranks real sales and bookings only',
    (tester) async {
      final zeroCatalog = HomeTestCatalog()
        ..rows = [
          ServiceItem.fromJson({
            'id': 'test-lab',
            'name': 'Test Laboratory',
            'status': 'active',
            'facility_type': 'food_analysis',
            'category_label': 'Laboratory Service',
            'booking_count': 0,
          }),
        ];
      await openSearch(
        tester,
        products: () async => [
          ProductItem.fromJson({
            'id': 1,
            'name': 'Notebook',
            'category': 'School Supplies',
            'price': '30.00',
            'sold_count': 0,
          }),
          ProductItem.fromJson({
            'id': 2,
            'name': 'Ballpen',
            'category': 'School Supplies',
            'price': '15.00',
            'sold_count': 0,
          }),
        ],
        facilities: () async => const FacilityServiceResult(
          success: true,
          facilities: [
            {
              'id': 'test-court',
              'name': 'Covered Court',
              'facility_type': 'covered_court',
              'status': 'available',
              'booking_count': 0,
            },
          ],
        ),
        catalog: zeroCatalog,
      );
      expect(find.text('Trending on campus'), findsNothing);
      expect(find.text('School Supplies'), findsNothing);
      expect(find.text('Covered Court'), findsNothing);
      expect(find.text('Test Laboratory'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      final activeCatalog = HomeTestCatalog()
        ..rows = [
          ServiceItem.fromJson({
            'id': 'test-lab',
            'name': 'Food Testing',
            'status': 'active',
            'facility_type': 'food_analysis',
            'category_label': 'Laboratory Service',
            'booking_count': 0,
          }),
          ServiceItem.fromJson({
            'id': 'booked-kitchen',
            'name': 'Baking Workshop',
            'status': 'active',
            'facility_type': 'training_kitchen',
            'category_label': 'Kitchen Service',
            'booking_count': 2,
          }),
        ];
      await SearchHistoryService.instance.addSearch('Single Sale Term');
      await openSearch(
        tester,
        products: () async => [
          ProductItem.fromJson({
            'id': 1,
            'name': 'Chocolate Ice Cream',
            'category': 'Desserts',
            'price': '45.00',
            'sold_count': 3,
          }),
          ProductItem.fromJson({
            'id': 2,
            'name': 'Brownie',
            'category': 'Desserts',
            'price': '40.00',
            'sold_count': 0,
          }),
          ProductItem.fromJson({
            'id': 3,
            'name': 'Lemonade',
            'category': 'Drinks',
            'price': '25.00',
            'sold_count': 1,
          }),
        ],
        facilities: () async => const FacilityServiceResult(
          success: true,
          facilities: [
            {
              'id': 'court-1',
              'name': 'Covered Court',
              'facility_type': 'covered_court',
              'status': 'available',
              'booking_count': 2,
            },
            {
              'id': 'room-101',
              'name': 'Room 101',
              'facility_type': 'function_hall',
              'status': 'available',
              'booking_count': 1,
            },
          ],
        ),
        catalog: activeCatalog,
      );
      expect(find.text('Trending on campus'), findsOneWidget);
      expect(find.byIcon(LucideIcons.trendingUp), findsOneWidget);

      final iconContainer = tester.widget<Container>(
        find.byKey(const ValueKey('trending-icon-badge')),
      );
      final badgeDecoration = iconContainer.decoration! as BoxDecoration;
      expect(badgeDecoration.color, Colors.white);
      expect(badgeDecoration.shape, BoxShape.circle);
      expect(badgeDecoration.border, isA<Border>());
      expect(
        (badgeDecoration.border! as Border).top.color,
        const Color(0xFFE2E8F0),
      );
      final trendingIcon = tester.widget<Icon>(
        find.byIcon(LucideIcons.trendingUp),
      );
      expect(trendingIcon.color, const Color(0xFFB42318));

      expect(find.text('1'), findsNothing);
      expect(find.text('2'), findsNothing);
      expect(find.text('Chocolate Ice Cream'), findsOneWidget);
      expect(find.text('Desserts'), findsOneWidget);
      expect(find.text('Baking Workshop'), findsOneWidget);
      expect(find.text('Kitchen Service'), findsOneWidget);
      expect(find.text('Covered Court'), findsOneWidget);
      expect(find.text('Brownie'), findsNothing);
      expect(find.text('Lemonade'), findsNothing);
      expect(find.text('Drinks'), findsNothing);
      expect(find.text('Room 101'), findsNothing);
      expect(find.text('Food Testing'), findsNothing);
      expect(find.text('Laboratory Service'), findsNothing);
      // Search history terms must never be promoted into Trending on campus.
      expect(
        tester.widgetList<Wrap>(find.byType(Wrap)).where((w) => w.children.any((c) => '$c'.contains('Single Sale Term'))),
        isEmpty,
      );

      final topChipMaterial = tester.widget<Material>(
        find
            .ancestor(
              of: find.text('Chocolate Ice Cream'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(topChipMaterial.color, const Color(0xFFEEF0F8));

      await tester.tap(find.text('Chocolate Ice Cream'));
      await tester.pumpAndSettle();
      expect(find.text('1 result for "Chocolate Ice Cream"'), findsOneWidget);
      expect(find.text('Products · 1'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('search-content-submitted')),
          matching: find.text('Chocolate Ice Cream'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'opening a product updates recently viewed and skips archived missing products',
    (tester) async {
      final pizza = ProductItem.fromJson({
        'id': 11,
        'name': 'Pizza',
        'category': 'Snacks',
        'price': '250.00',
      });
      await openSearch(tester, products: () async => [pizza]);

      await tester.enterText(input, 'piz');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(LucideIcons.arrowUpLeft));
      await tester.pumpAndSettle();
      expect(find.text('Search Results'), findsNothing);
      expect(tester.widget<TextField>(input).controller!.text, 'Pizza');

      await tester.tap(find.text('Snacks \u00b7 \u20b1250.00'));
      await tester.pumpAndSettle();
      expect(find.byType(ProductDetailsScreen), findsOneWidget);

      Navigator.of(tester.element(find.byType(ProductDetailsScreen))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();

      expect(find.text('Recently viewed'), findsOneWidget);
      expect(find.text('Pizza'), findsWidgets);

      // Simulate archived product (id 999 not in catalog) alongside id 11.
      await SearchHistoryService.instance.addViewed(999);
      await tester.pumpWidget(const SizedBox.shrink());
      await openSearch(tester, products: () async => [pizza]);
      expect(find.text('Recently viewed'), findsOneWidget);
      expect(find.text('Pizza'), findsWidgets);
    },
  );

  testWidgets(
    'typing gives grouped live suggestions (PRODUCTS, CATEGORIES, FACILITIES & SERVICES) and clear returns to idle',
    (tester) async {
      var calls = 0;
      const samplePng =
          'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';
      final catalog = HomeTestCatalog()
        ..rows = [
          ServiceItem.fromJson({
            'id': 'svc-piz',
            'name': 'Pizza Catering Service',
            'status': 'active',
            'facility_type': 'training_kitchen',
            'category_label': 'Food Service',
            'images': [samplePng],
          }),
        ];
      await openSearch(
        tester,
        products: () {
          calls++;
          return Future.value([
            ProductItem.fromJson({
              'id': 11,
              'name': 'Pizza',
              'category': 'Pizza & Snacks',
              'price': '250.00',
            }),
            ProductItem.fromJson({
              'id': 12,
              'name': 'Chocolate Ice Cream',
              'category': 'School Supplies',
              'price': '30.00',
            }),
          ]);
        },
        facilities: () async => const FacilityServiceResult(
          success: true,
          facilities: [
            {
              'id': 'fac-piz',
              'name': 'Canteen Pizza Stall',
              'facility_type': 'lease_space',
              'status': 'available',
            },
            {
              'id': 'fac-hotel',
              'name': 'Mock Hotel',
              'facility_type': 'hostel',
              'status': 'available',
              'image_url': samplePng,
            },
            {
              'id': 'fac-hotel-no-img',
              'name': 'Campus Hostel Annex',
              'facility_type': 'hostel',
              'status': 'available',
            },
          ],
        ),
        catalog: catalog,
      );

      await tester.enterText(input, 'h');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.text('Mock Hotel'), findsOneWidget);
      expect(find.text('Campus Hostel Annex'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      expect(find.byIcon(Icons.hotel_outlined), findsOneWidget);

      await tester.enterText(input, 'piz');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('search-live-submit-row')),
        findsOneWidget,
      );
      expect(find.text('PRODUCTS'), findsOneWidget);
      expect(find.text('CATEGORIES'), findsOneWidget);
      expect(find.text('FACILITIES & SERVICES'), findsOneWidget);
      expect(find.textContaining('Pizza'), findsWidgets);
      expect(find.byIcon(LucideIcons.tag), findsOneWidget);
      expect(find.byIcon(LucideIcons.building2), findsNothing);
      expect(find.byIcon(LucideIcons.wrench), findsNothing);
      expect(find.byIcon(Icons.business_outlined), findsOneWidget);
      expect(find.text('Chocolate Ice Cream'), findsNothing);

      await tester.tap(find.byTooltip('Use this'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('search-content-submitted')), findsNothing);
      expect(tester.widget<TextField>(input).controller!.text, 'Pizza');

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('search-content-idle')), findsOneWidget);
      expect(tester.widget<TextField>(input).focusNode!.hasFocus, isTrue);

      await tester.enterText(input, 'choc');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('search-content-submitted')), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('1 result for "choc"'), findsOneWidget);
      expect(find.text('Products · 1'), findsOneWidget);
      expect(find.textContaining('Facilities ·'), findsNothing);
      expect(find.textContaining('Services ·'), findsNothing);
      expect(find.text('Chocolate Ice Cream'), findsOneWidget);

      await tester.enterText(input, 'Pizza');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text('3 results for "Pizza"'), findsOneWidget);
      expect(find.text('Products · 1'), findsOneWidget);
      expect(find.text('Facilities · 1'), findsOneWidget);
      expect(find.text('Services · 1'), findsOneWidget);
      await tester.tap(find.text('Canteen Pizza Stall'));
      await tester.pumpAndSettle();
      expect(find.byType(FacilityDetailsScreen), findsOneWidget);
      expect(calls, 1);
      expect(catalog.calls, 1);
    },
  );

  testWidgets('loading, failure, retry and no results remain distinct', (
    tester,
  ) async {
    final pending = Completer<List<ProductItem>>();
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: SearchPage(
          loadProducts: () {
            calls++;
            return calls == 1 ? pending.future : homeProducts();
          },
          loadFacilities: homeFacilities,
          catalog: HomeTestCatalog(),
          loadRecommendations: noRecommendations,
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    pending.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(
      find.text('Unable to load products. Check your connection and retry.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Trending on campus'), findsOneWidget);
    await tester.enterText(input, 'hh');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('No results for "hh"'), findsOneWidget);
    expect(
      find.text('Check the spelling or try a product, facility, or service name.'),
      findsOneWidget,
    );
    expect(find.byIcon(LucideIcons.searchX), findsOneWidget);
    expect(find.text('No matching products. Try another name or category.'), findsNothing);
    expect(find.text('No matching facilities. Try another name or category.'), findsNothing);
    expect(find.text('No matching services. Try another name or category.'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Clear Search'), findsNothing);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('search-content-idle')), findsOneWidget);
    expect(tester.widget<TextField>(input).controller!.text, isEmpty);
    expect(tester.widget<TextField>(input).focusNode!.hasFocus, isTrue);
    expect(calls, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('facility and service catalog failures do not block product results', (
    tester,
  ) async {
    final catalog = HomeTestCatalog()..fail = true;
    await openSearch(
      tester,
      catalog: catalog,
      facilities: () async => const FacilityServiceResult(success: false),
    );
    expect(find.text('Trending on campus'), findsOneWidget);
    await tester.enterText(input, 'Test');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('2 results for "Test"'), findsOneWidget);
    expect(find.text('Products · 2'), findsOneWidget);
    expect(find.text('Test Chocolate'), findsOneWidget);
    expect(find.textContaining('Facilities ·'), findsNothing);
    expect(find.textContaining('Services ·'), findsNothing);
  });

  testWidgets(
    'typing shows up to 3 prefix-prioritized recent search suggestions first without duplicate category terms',
    (tester) async {
      await SearchHistoryService.instance.addSearch('Dark Snack');
      await SearchHistoryService.instance.addSearch('Snacks');
      await SearchHistoryService.instance.addSearch('Snack Bar');
      await SearchHistoryService.instance.addSearch('Sweet Snacks');
      await openSearch(
        tester,
        products: () async => [
          ProductItem.fromJson({
            'id': 10,
            'name': 'Cheese Snack',
            'category': 'Snacks',
            'price': '20.00',
            'sold_count': 2,
          }),
        ],
      );

      await tester.enterText(input, 'snack');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      expect(find.text('RECENT SEARCHES'), findsOneWidget);
      final recentHeaderDy = tester.getTopLeft(find.text('RECENT SEARCHES')).dy;
      final productsHeaderDy = tester.getTopLeft(find.text('PRODUCTS')).dy;
      expect(recentHeaderDy, lessThan(productsHeaderDy));

      // Prefix matches ('Snack Bar', 'Snacks') precede partial matches; capped at 3.
      expect(find.text('Snack Bar'), findsOneWidget);
      expect(find.text('Snacks'), findsOneWidget);
      expect(find.text('Sweet Snacks'), findsOneWidget);
      expect(find.text('Dark Snack'), findsNothing);
      // 'Snacks' already appears in RECENT SEARCHES so CATEGORIES omits duplicate.
      expect(find.text('CATEGORIES'), findsNothing);
    },
  );

  testWidgets(
    'Suggested for you hides when empty, merges completed orders + recommendations + search categories, and handles errors',
    (tester) async {
      await openSearch(
        tester,
        products: () async => [
          ProductItem.fromJson({
            'id': 1,
            'name': 'Notebook',
            'category': 'School Supplies',
            'price': '30.00',
            'sold_count': 0,
          }),
        ],
        orders: () async => throw StateError('orders offline'),
      );
      expect(find.text('Suggested for you'), findsNothing);
      expect(find.text('Notebook'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());

      final products = [
        for (var i = 1; i <= 8; i++)
          ProductItem.fromJson({
            'id': i,
            'name': 'Snack Item $i',
            'category': 'Snacks',
            'price': '${10 * i}.00',
            'sold_count': i == 1 ? 5 : i,
            'stock': 10,
          }),
        ProductItem.fromJson({
          'id': 90,
          'name': 'Cancelled Pen',
          'category': 'School Supplies',
          'price': '15.00',
          'sold_count': 0,
          'stock': 10,
        }),
        ProductItem.fromJson({
          'id': 91,
          'name': 'Pending Marker',
          'category': 'School Supplies',
          'price': '25.00',
          'sold_count': 0,
          'stock': 10,
        }),
      ];
      await SearchHistoryService.instance.addViewed(2);

      await openSearch(
        tester,
        products: () async => products,
        recommendations: () async => [products[0], products[0], products[1]],
        orders: () async => [
          {'product_id': 1, 'category': 'Snacks', 'status': 'completed'},
          {'product_id': 90, 'category': 'School Supplies', 'status': 'cancelled'},
          {'product_id': 91, 'category': 'School Supplies', 'status': 'pending'},
        ],
      );

      final trendingFinder = find.text('Trending on campus');
      final suggestedFinder = find.byKey(
        const ValueKey('search-suggested-for-you'),
      );
      final viewedFinder = find.byKey(const ValueKey('search-recently-viewed'));

      expect(trendingFinder, findsOneWidget);
      expect(find.text('Suggested for you'), findsOneWidget);
      expect(viewedFinder, findsOneWidget);
      expect(
        tester.getTopLeft(suggestedFinder).dy,
        greaterThan(tester.getTopLeft(trendingFinder).dy),
      );
      expect(
        tester.getTopLeft(viewedFinder).dy,
        greaterThan(tester.getTopLeft(suggestedFinder).dy),
      );

      // ListView.separated has 2*N - 1 children (6 items + 5 SizedBox separators = 11).
      final suggestedList = tester.widget<ListView>(
        find.descendant(of: suggestedFinder, matching: find.byType(ListView)),
      );
      expect(
        (suggestedList.childrenDelegate as SliverChildBuilderDelegate)
            .childCount,
        11,
      );
      expect(
        find.descendant(
          of: suggestedFinder,
          matching: find.textContaining('Snack Item'),
        ),
        findsNWidgets(6),
      );
      expect(
        find.descendant(
          of: suggestedFinder,
          matching: find.text('Snack Item 1'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: suggestedFinder,
          matching: find.text('Cancelled Pen'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: suggestedFinder,
          matching: find.text('Pending Marker'),
        ),
        findsNothing,
      );
    },
  );

  for (final (size, scale, brightness) in [
    (const Size(375, 812), 1.0, Brightness.light),
    (const Size(320, 844), 2.0, Brightness.dark),
    (const Size(844, 390), 2.0, Brightness.dark),
  ]) {
    testWidgets('search fits $size at text scale $scale', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await SearchHistoryService.instance.addSearch('chocolate');
      await openSearch(tester, scale: scale, brightness: brightness);
      await captureSearch(tester, '${size.width.toInt()}-discovery');
      expect(find.text('Recent searches'), findsOneWidget);
      expect(find.text('Trending on campus'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.enterText(input, 'Test');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      await captureSearch(tester, '${size.width.toInt()}-suggestions');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Test Laboratory'),
        150,
        scrollable: find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
