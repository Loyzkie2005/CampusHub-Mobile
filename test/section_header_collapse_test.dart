import 'dart:convert';

import 'package:campushub/module_app/models/service_item.dart';
import 'package:campushub/module_app/screens/dashboard_screen.dart';
import 'package:campushub/module_app/services/chat_service.dart';
import 'package:campushub/module_app/services/seller_application_service.dart';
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
    'status': 'none',
    'is_approved_seller': false,
  };
}

List<Map<String, dynamic>> _sampleProducts() => [
  for (var i = 1; i <= 8; i++)
    {
      'id': i,
      'name': 'Campus Item $i',
      'category': 'Snacks',
      'price': '${20 + i}.00',
      'stock': 10,
      'seller_ref': 'mobile:8',
      'seller': 'Seller $i',
    },
];

List<Map<String, dynamic>> _sampleFacilities() => [
  for (var i = 1; i <= 5; i++)
    {
      'id': 'facility-$i',
      'name': 'Campus Facility $i',
      'facility_type': 'covered_court',
      'status': 'available',
      'capacity': 100 + i * 20,
      'capacity_label': '${100 + i * 20} pax',
    },
];

List<ServiceItem> _sampleServices() => [
  for (var i = 1; i <= 5; i++)
    ServiceItem.fromJson({
      'id': 'service-$i',
      'name': 'Campus Service $i',
      'status': 'active',
      'facility_type': 'food_analysis',
      'category_label': 'Laboratory Service',
      'description': 'Service description $i',
      'location': 'Campus Office $i',
    }),
];

void main() {
  setUpAll(() async {
    await (FontLoader('SugarPie')
          ..addFont(rootBundle.load('assets/fonts/Sugar-Pie-W00-Regular.ttf')))
        .load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'campushub_logged_user': jsonEncode({
        'id': 7,
        'first_name': 'Ana',
        'full_name': 'Ana Student',
        'email': 'ana@example.test',
        'user_type': 'student',
        'program': 'BSIT',
        'year_section': '2-A',
        'profile_completed': true,
      }),
    });
  });

  testWidgets(
    'every DashboardScreen section hides logo and name on scroll down just like Home',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final catalog = HomeTestCatalog()..rows = _sampleServices();
      final products = _sampleProducts();
      final facilities = _sampleFacilities();
      addTearDown(() => ChatService.instance.disconnect());

      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            MaterialApp(
              home: DashboardScreen(
                sellerService: _BuyerAccess(),
                serviceCatalog: catalog,
                loadHomeProducts: homeProducts,
                loadHomeFacilities: homeFacilities,
              ),
            ),
          );
          await tester.pumpAndSettle();

          final tabs = <(int, String, Key)>[
            (0, 'Home', const PageStorageKey('home-scroll')),
            (1, 'Marketplace', const PageStorageKey('mobile-marketplace-list')),
            (2, 'Services', const PageStorageKey('mobile-services-list')),
            (3, 'Facilities', const PageStorageKey('mobile-facilities-list')),
            (4, 'Profile', const PageStorageKey('mobile-profile-scroll')),
          ];

          for (final (tabIndex, label, scrollKey) in tabs) {
            await tester.tap(find.byKey(ValueKey('navbar-item-$tabIndex')));
            await tester.pumpAndSettle();

            final brandHeader = find.byKey(
              const ValueKey('dashboard-brand-header'),
            );
            final logo = find.byKey(const ValueKey('home-brand-logo'));
            final wordmark = find.byKey(const ValueKey('home-brand-wordmark'));
            final searchBar = find.byKey(
              const ValueKey('dashboard-search-bar'),
            );
            final navyHeader = find.byKey(
              const ValueKey('seller-header-gradient'),
            );

            expect(
              brandHeader,
              findsOneWidget,
              reason: '$label brand header visible initially',
            );
            expect(logo, findsOneWidget, reason: '$label logo visible');
            expect(wordmark, findsOneWidget, reason: '$label name visible');
            expect(searchBar, findsOneWidget);
            expect(navyHeader, findsOneWidget);

            final scrollable = find.byKey(scrollKey);
            expect(
              scrollable,
              findsOneWidget,
              reason: '$label uses expected scroll view',
            );

            // Slide down: logo and name hide while pinned search bar remains.
            await tester.drag(scrollable, const Offset(0, -560));
            await tester.pumpAndSettle();

            expect(
              brandHeader,
              findsNothing,
              reason: '$label brand header hides on scroll down',
            );
            expect(
              logo,
              findsNothing,
              reason: '$label logo hides on scroll down',
            );
            expect(
              wordmark,
              findsNothing,
              reason: '$label name hides on scroll down',
            );
            expect(
              searchBar,
              findsOneWidget,
              reason: '$label search bar stays pinned on scroll down',
            );
            expect(navyHeader, findsOneWidget);

            final decoration =
                tester.widget<DecoratedBox>(navyHeader).decoration
                    as BoxDecoration;
            expect(
              decoration.boxShadow,
              const [BoxShadow(color: Color(0xFFFCB315), offset: Offset(0, 4))],
              reason: '$label keeps the gold edge under the pinned search bar',
            );

            // Slide back up: logo and name reappear.
            await tester.drag(scrollable, const Offset(0, 140));
            await tester.pumpAndSettle();

            expect(
              brandHeader,
              findsOneWidget,
              reason: '$label brand header returns on scroll up',
            );
            expect(logo, findsOneWidget);
            expect(wordmark, findsOneWidget);
            expect(tester.takeException(), isNull);
          }

          // Re-tapping an already active scrolled tab scrolls to top and restores header.
          final profileScroll = find.byKey(
            const PageStorageKey('mobile-profile-scroll'),
          );
          await tester.drag(profileScroll, const Offset(0, -560));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('dashboard-brand-header')),
            findsNothing,
          );
          await tester.tap(find.byKey(const ValueKey('navbar-item-4')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('dashboard-brand-header')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(const SizedBox.shrink());
        },
        () => MockClient((request) async {
          if (request.url.port == 8001) throw http.ClientException('offline');
          if (request.url.path == '/api/products/approved/') {
            return http.Response(jsonEncode({'products': products}), 200);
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
          if (request.url.path == '/api/facilities/') {
            return http.Response(jsonEncode({'facilities': facilities}), 200);
          }
          return http.Response('{}', 200);
        }),
      );
    },
  );
}
