import 'dart:async';
import 'dart:convert';

import 'package:campushub/module_app/config/api_config.dart';
import 'package:campushub/module_app/screens/home_page.dart';
import 'package:campushub/module_app/services/product_service.dart';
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
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomePage(
            firstName: 'User',
            active: false,
            onMarketplace: onMarketplace ?? () {},
            onFacilities: () {},
            onServices: () {},
            onRefresh: () async {},
            productBuilder: (product) => Text(product.name),
            catalog: HomeTestCatalog()..rows = [],
            loadProducts: homeProducts,
            loadFacilities: homeFacilities,
            loadRecommended: load,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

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
          find.text(personalized ? 'Picked for you' : 'Popular now'),
          findsOneWidget,
        );
        expect(
          find.text('Based on your activity'),
          personalized ? findsOneWidget : findsNothing,
        );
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
        expect(opened, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }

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
      expect(find.text('Picked for you'), findsNothing);
      expect(find.text('Popular now'), findsNothing);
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
      expect(find.text('Picked for you'), findsOneWidget);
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
    expect(find.text('Picked for you'), findsOneWidget);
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
