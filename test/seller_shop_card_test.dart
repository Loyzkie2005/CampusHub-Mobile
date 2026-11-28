import 'dart:async';
import 'dart:convert';

import 'package:campushub/module_app/screens/dashboard_screen.dart';
import 'package:campushub/module_app/screens/home_page.dart';
import 'package:campushub/module_app/screens/seller_dashboard_page.dart';
import 'package:campushub/module_app/services/auth_service.dart';
import 'package:campushub/module_app/services/seller_application_service.dart';
import 'package:campushub/module_app/widgets/home/campus_home_banners.dart';
import 'package:campushub/module_app/widgets/navigation/seller_drawer.dart';
import 'package:campushub/module_app/widgets/seller/seller_shop_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_fixtures.dart';
import 'seller_test_fixtures.dart';

class _ShopCardService extends SellerApplicationService {
  bool approved = true;
  bool failWorkspace = false;
  int pendingOrders = 0;
  String revenue = '80.00';
  String label = 'Last 30 Days';
  int workspaceCalls = 0;
  String? lastPeriod;
  Completer<Map<String, dynamic>>? pendingRequest;

  @override
  Future<Map<String, dynamic>> status([String? ignoredLegacyId]) async => {
    'status': approved ? 'approved' : 'none',
    'is_approved_seller': approved,
  };

  @override
  Future<Map<String, dynamic>> workspace({
    String period = '30',
    int ordersPage = 1,
  }) async {
    workspaceCalls++;
    lastPeriod = period;
    if (pendingRequest != null) {
      return pendingRequest!.future;
    }
    if (failWorkspace) {
      throw const SellerApplicationException('Offline');
    }
    final data = sellerWorkspaceFixture();
    (data['overview'] as Map)['pending_orders'] = pendingOrders;
    (data['analytics'] as Map)['period'] = period;
    (data['analytics'] as Map)['revenue'] = revenue;
    (data['analytics'] as Map)['label'] = label;
    return data;
  }

  @override
  Future<Map<String, dynamic>> recommendations(String source) async => {
    'source': source,
    'rows': <Map<String, dynamic>>[],
    'error': false,
  };
}

final _sellerUser = AuthUser.fromJson({
  'id': 1,
  'username': 'seller-card-user',
  'first_name': 'Ana',
  'full_name': 'Ana Seller',
  'user_type': 'student',
  'role': 'User',
  'profile_completed': true,
});

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'campushub_logged_user': jsonEncode({
        'id': 1,
        'username': 'seller-card-user',
        'first_name': 'Ana',
        'full_name': 'Ana Seller',
        'user_type': 'student',
        'role': 'User',
        'profile_completed': true,
      }),
    }),
  );

  testWidgets(
    'SellerShopCard renders loading, pending counts, zero orders, and error',
    (tester) async {
      final service = _ShopCardService()
        ..pendingRequest = Completer<Map<String, dynamic>>();
      var opens = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SellerShopCard(
              user: _sellerUser,
              service: service,
              refreshRevision: 0,
              onOpen: () => opens++,
            ),
          ),
        ),
      );

      expect(find.text('Your shop · No orders waiting'), findsOneWidget);
      expect(find.text('Loading your shop…'), findsOneWidget);
      expect(find.text('Open →'), findsOneWidget);
      expect(service.lastPeriod, '30');

      final data = sellerWorkspaceFixture();
      (data['overview'] as Map)['pending_orders'] = 1;
      (data['analytics'] as Map)['revenue'] = '1250.50';
      (data['analytics'] as Map)['label'] = 'Last 30 Days';
      service.pendingRequest!.complete(data);
      await tester.pumpAndSettle();

      expect(find.text('Your shop · 1 order to prepare'), findsOneWidget);
      expect(find.text('₱1,250.50 sales · last 30 days'), findsOneWidget);

      await tester.tap(find.byType(SellerShopCard));
      expect(opens, 1);

      // Plural pending orders via refreshRevision change.
      service.pendingRequest = null;
      service.pendingOrders = 3;
      service.revenue = '450.00';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SellerShopCard(
              user: _sellerUser,
              service: service,
              refreshRevision: 1,
              onOpen: () => opens++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Your shop · 3 orders to prepare'), findsOneWidget);
      expect(find.text('₱450.00 sales · last 30 days'), findsOneWidget);

      // Zero orders waiting.
      service.pendingOrders = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SellerShopCard(
              user: _sellerUser,
              service: service,
              refreshRevision: 2,
              onOpen: () => opens++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Your shop · No orders waiting'), findsOneWidget);

      // Error state.
      service.failWorkspace = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SellerShopCard(
              user: _sellerUser,
              service: service,
              refreshRevision: 3,
              onOpen: () => opens++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Your shop · No orders waiting'), findsOneWidget);
      expect(find.text('Open your seller dashboard'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('SellerShopCard ignores late response after dispose', (
    tester,
  ) async {
    final completer = Completer<Map<String, dynamic>>();
    final service = _ShopCardService()..pendingRequest = completer;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SellerShopCard(
            user: _sellerUser,
            service: service,
            refreshRevision: 0,
            onOpen: () {},
          ),
        ),
      ),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    completer.complete(sellerWorkspaceFixture());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('SellerShopCard wraps cleanly on narrow screen with 2x text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(280, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final service = _ShopCardService()
      ..pendingOrders = 12
      ..revenue = '98765.43';
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2.0)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: SellerShopCard(
              user: _sellerUser,
              service: service,
              refreshRevision: 0,
              onOpen: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Your shop · 12 orders to prepare'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Buyer Home shows banners without SellerShopCard or Seller Tools',
    (tester) async {
      final service = _ShopCardService()..approved = false;
      await tester.pumpWidget(
        MaterialApp(
          home: DashboardScreen(
            sellerService: service,
            serviceCatalog: HomeTestCatalog(),
            loadHomeProducts: homeProducts,
            loadHomeFacilities: homeFacilities,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SellerShopCard), findsNothing);
      expect(find.byType(CampusHomeBanners), findsOneWidget);
      expect(find.byType(SellerDashboardPage), findsNothing);

      await tester.tap(find.byTooltip('Open menu'));
      await tester.pumpAndSettle();
      final drawer = find.byType(CampusHubDrawer);
      expect(
        find.descendant(of: drawer, matching: find.text('Home')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: drawer, matching: find.text('My Purchases')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: drawer, matching: find.text('My Bookings')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: drawer, matching: find.text('Messages')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: drawer, matching: find.text('My shop')),
        findsNothing,
      );
      expect(
        find.descendant(of: drawer, matching: find.text('Seller Dashboard')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Approved seller Home opens Seller Dashboard via card and drawer, refreshes on pull and return',
    (tester) async {
      final service = _ShopCardService()
        ..approved = true
        ..pendingOrders = 2
        ..revenue = '120.00';

      await tester.pumpWidget(
        MaterialApp(
          home: DashboardScreen(
            sellerService: service,
            serviceCatalog: HomeTestCatalog(),
            loadHomeProducts: homeProducts,
            loadHomeFacilities: homeFacilities,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Home has only SellerShopCard, banners once, and marketplace products.
      expect(find.byType(SellerShopCard), findsOneWidget);
      expect(find.byType(CampusHomeBanners), findsOneWidget);
      expect(find.byType(SellerDashboardPage), findsNothing);
      expect(find.text('Your shop · 2 orders to prepare'), findsOneWidget);
      expect(find.text('₱120.00 sales · last 30 days'), findsOneWidget);

      // Drawer from Home highlights Home and lists all updated labels.
      await tester.tap(find.byTooltip('Open menu'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<CampusHubDrawer>(find.byType(CampusHubDrawer)).selected,
        SellerDestination.home,
      );
      for (final label in [
        'Home',
        'My Purchases',
        'My Bookings',
        'Messages',
        'Dashboard',
        'Products',
        'Inventory',
        'Orders',
        'Bundles',
        'Bundle Suggestions',
        'Sales',
      ]) {
        final target = find.descendant(
          of: find.byType(CampusHubDrawer),
          matching: find.text(label),
        );
        await tester.scrollUntilVisible(
          target,
          120,
          scrollable: find
              .descendant(
                of: find.byType(CampusHubDrawer),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(target, findsOneWidget);
      }

      // Open Seller Dashboard from drawer.
      await tester.ensureVisible(
        find.byKey(const ValueKey('seller-menu-overview')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('seller-menu-overview')));
      await tester.pumpAndSettle();
      expect(find.byType(SellerDashboardPage), findsOneWidget);
      expect(find.text('Seller Dashboard'), findsOneWidget);
      expect(find.text('Sales Overview'), findsOneWidget);

      // The menu opens the seller drawer; the separate avatar opens Profile.
      expect(find.byTooltip('Open seller menu'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
      await tester.pumpAndSettle();
      expect(find.byType(SellerDrawer), findsOneWidget);
      expect(
        tester
            .state<ScaffoldState>(
              find.descendant(
                of: find.byType(SellerDashboardPage),
                matching: find.byType(Scaffold),
              ),
            )
            .isDrawerOpen,
        isTrue,
      );
      expect(
        tester.widget<SellerDrawer>(find.byType(SellerDrawer)).selected,
        SellerDestination.overview,
      );
      await tester.tap(find.byKey(const ValueKey('seller-menu-home')));
      await tester.pumpAndSettle();
      expect(find.byType(SellerDashboardPage), findsNothing);
      expect(find.byType(SellerShopCard), findsOneWidget);

      // Tap SellerShopCard -> opens Seller Dashboard; simulate finishing order & pop back.
      service.pendingOrders = 1;
      service.revenue = '200.00';
      await tester.tap(find.byType(SellerShopCard));
      await tester.pumpAndSettle();
      expect(find.byType(SellerDashboardPage), findsOneWidget);
      expect(find.text('Seller Dashboard'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(SellerDashboardPage), findsNothing);
      expect(find.text('Your shop · 1 order to prepare'), findsOneWidget);
      expect(find.text('₱200.00 sales · last 30 days'), findsOneWidget);

      // Pull to refresh on Home updates the card numbers.
      service.pendingOrders = 0;
      service.revenue = '350.00';
      final homeScroll = find
          .descendant(
            of: find.byKey(const PageStorageKey('home-scroll')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.dragFrom(
        tester.getTopLeft(homeScroll) + const Offset(20, 80),
        const Offset(0, 400),
      );
      await tester.pumpAndSettle();
      expect(find.text('Your shop · No orders waiting'), findsOneWidget);
      expect(find.text('₱350.00 sales · last 30 days'), findsOneWidget);
      expect(find.byType(HomePage), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
