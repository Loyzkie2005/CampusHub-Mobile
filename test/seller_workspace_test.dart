import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:campushub/module_app/screens/seller_dashboard_page.dart';
import 'package:campushub/module_app/screens/profile_page.dart';
import 'package:campushub/module_app/routes/app_routes.dart';
import 'package:campushub/module_app/screens/messages_screen.dart';
import 'package:campushub/module_app/screens/seller_bundle_form.dart';
import 'package:campushub/module_app/screens/dashboard_screen.dart';
import 'package:campushub/module_app/screens/home_page.dart';
import 'package:campushub/module_app/screens/seller_workspace_content.dart';
import 'package:campushub/module_app/screens/profile_details_pages.dart';
import 'package:campushub/module_app/services/auth_service.dart';
import 'package:campushub/module_app/services/theme_service.dart';
import 'package:campushub/module_app/services/seller_application_service.dart';
import 'package:campushub/module_app/session/session_service.dart';
import 'package:campushub/module_app/widgets/navigation/floating_bottom_navbar.dart';
import 'package:campushub/module_app/widgets/navigation/seller_drawer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:campushub/module_app/widgets/product_image.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_fixtures.dart';
import 'seller_test_fixtures.dart';

final user = AuthUser.fromJson({
  'id': 1,
  'username': 'test-seller',
  'full_name': 'Test Student Seller',
  'first_name': 'Test',
  'email': 'student.seller@example.edu',
  'program': 'BSIT',
  'year_section': '2-A',
  'user_type': 'student',
  'role': 'User',
  'profile_completed': true,
});

class WorkspaceService extends SellerApplicationService {
  bool approved = true, fail = false;
  int loads = 0;
  String period = '30';
  final data = sellerWorkspaceFixture();
  String? choice;
  @override
  Future<Map<String, dynamic>> recommendations(String source) async => {
    'source': source,
    'rows': <Map<String, dynamic>>[],
    'error': false,
  };
  @override
  Future<Map<String, dynamic>> status([String? ignoredLegacyId]) async => {
    'is_approved_seller': approved,
  };
  @override
  Future<Map<String, dynamic>> workspace({
    String period = '30',
    int ordersPage = 1,
  }) async {
    loads++;
    if (fail) throw const SellerApplicationException('Workspace offline');
    this.period = period;
    (data['analytics'] as Map)['period'] = period;
    return data;
  }

  bool failListing = false;
  int listingCalls = 0;
  @override
  Future<Map<String, dynamic>> manageProduct(
    int id,
    Map<String, dynamic> payload,
  ) async {
    listingCalls++;
    if (failListing) throw const SellerApplicationException('Listing offline');
    final product = (data['products'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((p) => p['id'] == id);
    switch (payload['action']) {
      case 'edit':
        for (final field in ['name', 'price', 'description', 'pickup_spot']) {
          product[field] = payload[field];
        }
      case 'unpublish':
        product['approval_status'] = 'pending';
        product['seller_unpublished'] = true;
      case 'publish':
        product['approval_status'] = 'approved';
        product['seller_unpublished'] = false;
      case 'archive':
        product['is_archived'] = true;
        product['seller_archived'] = true;
      case 'restore':
        product['is_archived'] = false;
        product['seller_archived'] = false;
    }
    return {'product': product};
  }

  Map<String, dynamic>? lastProduct;
  @override
  Future<Map<String, dynamic>> recommendationAction(
    Map<String, dynamic> row,
    String action, {
    String? reason,
  }) async {
    if (action == 'validate') {
      final ids = (row['products'] as List).map((p) => p['id']).toSet();
      return {
        'id': row['id'],
        'source': row['source'] ?? 'live',
        'products': (data['products'] as List)
            .where((p) => ids.contains(p['id']))
            .toList(),
      };
    }
    choice = '${row['id']}:dismiss';
    return {'message': 'Dismissed'};
  }

  @override
  Future<Map<String, dynamic>> createProduct(
    Map<String, dynamic> fields,
  ) async {
    lastProduct = fields;
    final row = {
      'id': 9,
      'name': fields['name'],
      'price': fields['price'],
      'category': fields['category'],
      'product_type': 'bundle',
      'approval_status': 'approved',
    };
    data['bundle_submissions'] = [row];
    (data['products'] as List).add(row);
    return {'product': row};
  }

  @override
  Future<void> suggestionChoice(String pairId, String action) async {
    choice = '$pairId:$action';
    if (action == 'save') data['saved_suggestions'] = [sellerPairFixture()];
    if (action == 'remove') {
      data['saved_suggestions'] = <Map<String, dynamic>>[];
    }
    if (action == 'dismiss') {
      (data['recommendations'] as Map)['rows'] = <Map<String, dynamic>>[];
    }
  }
}

Future<void> menu(WidgetTester tester, String label) async {
  if (label == 'Suggested Product Bundles') {
    final section = find.byKey(
      const ValueKey('seller-section-recommendations'),
    );
    await tester.scrollUntilVisible(
      section,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    final seeAll = find.descendant(
      of: section,
      matching: find.byType(TextButton),
    );
    await Scrollable.ensureVisible(tester.element(seeAll), alignment: .5);
    await tester.pumpAndSettle();
    expect(seeAll.hitTestable(), findsOneWidget);
    await tester.tap(seeAll);
    await tester.pumpAndSettle();
    return;
  }
  expect(find.byTooltip('Open seller menu'), findsNothing);
  await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
  await tester.pumpAndSettle();
  expect(find.byType(SellerDrawer), findsOneWidget);
  final item = find.descendant(
    of: find.byType(SellerDrawer),
    matching: find.text(label),
  );
  await tester.scrollUntilVisible(
    item,
    150,
    scrollable: find
        .descendant(
          of: find.byType(SellerDrawer),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await Scrollable.ensureVisible(tester.element(item), alignment: .5);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('standalone seller Home opens the existing dashboard route', (
    tester,
  ) async {
    final service = WorkspaceService();
    await SessionService.saveUser(user);
    await tester.pumpWidget(
      MaterialApp(
        routes: {
          AppRoutes.dashboard: (_) => DashboardScreen(
            sellerService: service,
            serviceCatalog: HomeTestCatalog(),
            loadHomeProducts: homeProducts,
            loadHomeFacilities: homeFacilities,
          ),
        },
        home: SellerDashboardPage(
          user: user,
          service: service,
          initialDestination: SellerDestination.products,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await menu(tester, 'Home');
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(
      ModalRoute.of(
        tester.element(find.byType(DashboardScreen)),
      )!.settings.name,
      AppRoutes.dashboard,
    );
    expect(
      tester
          .widget<FloatingBottomNavbar>(find.byType(FloatingBottomNavbar))
          .currentIndex,
      0,
    );
    expect(find.byKey(ValueKey('home-seller-card-${user.id}')), findsOneWidget);
    expect(find.byTooltip('Open seller menu'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'capture seller overview and drawer when SELLER_REVIEW_DIR is provided',
    (tester) async {
      final directory = Platform.environment['SELLER_REVIEW_DIR'];
      if (directory == null) return;
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        final poppins = FontLoader('Poppins');
        for (final face in [
          'Regular',
          'Medium',
          'SemiBold',
          'Bold',
          'ExtraBold',
          'Black',
        ]) {
          poppins.addFont(
            rootBundle.load('assets/fonts/poppins/Poppins-$face.ttf'),
          );
        }
        await poppins.load();
        await (FontLoader('packages/iconsax_flutter/FlutterIconsax')..addFont(
              rootBundle.load(
                'packages/iconsax_flutter/fonts/FlutterIconsax.ttf',
              ),
            ))
            .load();
        await (FontLoader('packages/lucide_icons/Lucide')..addFont(
              rootBundle.load('packages/lucide_icons/assets/lucide.ttf'),
            ))
            .load();
        await (FontLoader('Montserrat')..addFont(
              rootBundle.load('assets/fonts/Montserrat-VariableFont_wght.ttf'),
            ))
            .load();
        await (FontLoader(
              'Inter',
            )..addFont(rootBundle.load('assets/fonts/inter/InterVariable.ttf')))
            .load();
        await (FontLoader(
          'MaterialIcons',
        )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
        await (FontLoader('SugarPie')..addFont(
              rootBundle.load('assets/fonts/Sugar-Pie-W00-Regular.ttf'),
            ))
            .load();
      });
      await ThemeService.instance.setLightMode(true);
      final capture = GlobalKey();
      final service = WorkspaceService();
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: capture,
            child: SellerDashboardPage(
              user: user,
              service: service,
              onMessages: () {},
              onNotifications: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => precacheImage(
          const AssetImage('assets/img/logo_light.png'),
          tester.element(find.byType(SellerDashboardPage)),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> save(String name) => tester.runAsync(() async {
        final boundary =
            capture.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final rendered = await boundary.toImage(pixelRatio: 2);
        final bytes = await rendered.toByteData(format: ui.ImageByteFormat.png);
        Directory(directory).createSync(recursive: true);
        File(
          '$directory/$name.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        rendered.dispose();
      });
      await save('seller-overview');
      await tester.scrollUntilVisible(
        find.text('Recent Orders'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await save('seller-overview-bottom');
      await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
      await tester.pumpAndSettle();
      expect(find.byType(SellerDrawer), findsOneWidget);
      await save('seller-drawer-top');
      await tester.scrollUntilVisible(
        find.text('Messages'),
        120,
        scrollable: find
            .descendant(
              of: find.byType(SellerDrawer),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await Scrollable.ensureVisible(
        tester.element(
          find.descendant(
            of: find.byType(SellerDrawer),
            matching: find.text('Messages'),
          ),
        ),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await save('seller-drawer-bottom');
      tester.state<ScaffoldState>(find.byType(Scaffold)).closeDrawer();
      await tester.pumpAndSettle();
      await menu(tester, 'Products');
      await save('seller-my-products');
      await tester.enterText(
        find.widgetWithText(TextField, 'Search my products'),
        'Notebook',
      );
      await tester.pumpAndSettle();
      await save('seller-my-products-search');
      await tester.enterText(
        find.widgetWithText(TextField, 'Search my products'),
        '',
      );
      await tester.pumpAndSettle();
      (service.data['products'] as List).clear();
      await menu(tester, 'Inventory');
      await menu(tester, 'Products');
      await save('seller-my-products-empty');
      expect(tester.takeException(), isNull);
    },
  );
  test(
    'seller workspace transport keeps bearer auth and never retries writes',
    () async {
      SharedPreferences.setMockInitialValues({
        'campushub_chat_token': 'test-token',
      });
      var posts = 0;
      await http.runWithClient(
        () async {
          final service = SellerApplicationService();
          await service.workspace(period: '7', ordersPage: 2);
          await service.suggestionChoice('1|2', 'save');
          expect(posts, 1);
        },
        () => MockClient((request) async {
          expect(request.headers['authorization'], 'Bearer test-token');
          if (request.method == 'POST') {
            posts++;
            expect(jsonDecode(request.body), {'action': 'save'});
            return http.Response('{"message":"Saved"}', 200);
          }
          expect(request.url.path, '/api/mobile/seller/workspace/');
          expect(request.url.queryParameters, {
            'period': '7',
            'orders_page': '2',
          });
          return http.Response(jsonEncode(sellerWorkspaceFixture()), 200);
        }),
      );
      await http.runWithClient(
        () async {
          await expectLater(
            SellerApplicationService().workspace(),
            throwsA(
              isA<SellerApplicationException>().having(
                (error) => error.statusCode,
                'status',
                403,
              ),
            ),
          );
        },
        () => MockClient(
          (_) async =>
              http.Response('{"error":"Seller access suspended"}', 403),
        ),
      );
    },
  );
  testWidgets(
    'profile seller header and six home sections preserve actions and See All',
    (tester) async {
      var messages = 0, notifications = 0, profiles = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: SellerDashboardPage(
            user: user,
            service: WorkspaceService(),
            onProfile: () => profiles++,
            onMessages: () => messages++,
            onNotifications: () => notifications++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.backgroundColor, Colors.white);
      expect(appBar.foregroundColor, const Color(0xFF1A1851));
      expect(
        find.byKey(const ValueKey('seller-header-profile-avatar')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('seller-header-profile-name')),
        findsNothing,
      );
      expect(find.byTooltip('Messages'), findsNothing);
      expect(find.byTooltip('Search'), findsNothing);
      expect(find.byTooltip('Notifications'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('seller-header-profile-avatar')),
        findsNothing,
      );
      await menu(tester, 'Messages');
      expect(find.byKey(const ValueKey('drawer-navy-header')), findsOneWidget);
      // Messages now uses a floating SliverAppBar and pinned search header.
      expect(find.byType(SliverAppBar), findsOneWidget);
      expect(
        tester.widget<SliverAppBar>(find.byType(SliverAppBar)).backgroundColor,
        const Color(0xFF1A1851),
      );
      expect(find.byKey(const ValueKey('messages-search-bar')), findsOneWidget);
      expect(find.byTooltip('Search'), findsOneWidget);
      expect(
        (tester
                    .widget<DecoratedBox>(
                      find.byKey(const ValueKey('drawer-navy-header')),
                    )
                    .decoration
                as BoxDecoration)
            .borderRadius,
        const BorderRadius.vertical(bottom: Radius.circular(18)),
      );
      await tester.tap(find.byTooltip('Notifications'));
      expect(messages, 0);
      expect(find.byType(MessagesPage), findsOneWidget);
      expect(
        find.byKey(const ValueKey('seller-header-profile-name')),
        findsNothing,
      );
      expect(find.byType(Scaffold), findsOneWidget);
      await menu(tester, 'Dashboard');
      expect(notifications, 1);
      expect(find.byType(SellerDrawer), findsNothing);
      expect(profiles, 0);
      expect(find.byType(SellerDashboardPage), findsOneWidget);
      for (final section in [
        'To Do',
        'Sales Overview',
        'Sales Trend',
        'Recent Orders',
        'Inventory Alerts',
        'Suggested Product Bundles',
      ]) {
        await tester.scrollUntilVisible(
          find.text(section),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(section), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      final section = find.byKey(
        const ValueKey('seller-section-recommendations'),
      );
      await tester.scrollUntilVisible(
        section,
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(tester.element(section), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: section, matching: find.text('See All')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bundle Suggestions'), findsOneWidget);
      expect(
        find.byKey(const PageStorageKey('seller-recommendations')),
        findsOneWidget,
      );
      await menu(tester, 'Bundle Suggestions');
      expect(
        find.byKey(const PageStorageKey('seller-recommendations')),
        findsOneWidget,
      );
      expect(find.text('Bundle Suggestions'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('seller-section-recommendations')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('overview subtitle omits empty or Unassigned programs', (
    tester,
  ) async {
    for (final program in ['', ' Unassigned ']) {
      final profile = AuthUser.fromJson({
        'id': 1,
        'full_name': 'Test Student Seller',
        'first_name': 'Test',
        'program': program,
      });
      await tester.pumpWidget(
        MaterialApp(
          home: SellerDashboardPage(user: profile, service: WorkspaceService()),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('seller-overview-subtitle')),
        findsNothing,
      );
      expect(find.text('Seller Dashboard'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
    'all seller sections keep a white shell and the same branded header',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: SellerDashboardPage(user: user, service: WorkspaceService()),
        ),
      );
      await tester.pumpAndSettle();
      final shell = tester.state(find.byType(Scaffold));
      for (final destination in SellerDrawer.drawerDestinations) {
        if (destination == SellerDestination.profile ||
            destination == SellerDestination.messages ||
            destination == SellerDestination.bundles ||
            destination == SellerDestination.help ||
            destination == SellerDestination.settings) {
          continue;
        }
        await menu(tester, destination.label);
        expect(tester.state(find.byType(Scaffold)), same(shell));
        expect(
          tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
          Colors.white,
        );
        expect(
          find.byKey(const ValueKey('seller-header-profile-avatar')),
          findsNothing,
        );
        expect(find.byType(AppBar), findsOneWidget);
        expect(find.byTooltip('Notifications'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('seller-overview-subtitle')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('seller-header-profile-avatar')),
          findsNothing,
        );
        expect(find.byTooltip('Search'), findsNothing);
        expect(find.byTooltip('Search my products'), findsNothing);
        expect(find.byTooltip('Notifications'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  for (final size in [const Size(320, 812), const Size(844, 390)]) {
    testWidgets('seller profile header and zero sales fit $size at 2x text', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final service = WorkspaceService();
      (service.data['analytics'] as Map)['trend'] = {
        'labels': ['Oct 18'],
        'sales': [0],
      };
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(2),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: SellerDashboardPage(user: user, service: service),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('seller-header-profile-name')),
        findsNothing,
      );
      await tester.scrollUntilVisible(
        find.text('Sales Trend'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('No Sales Yet'), findsOneWidget);
      expect(
        find.text('Paid orders will show here as a sales trend.'),
        findsOneWidget,
      );
      expect(find.text('Highest daily sales: ₱0.00'), findsNothing);
      expect(
        find.text('No completed paid sales in this period.'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('seller order count uses parentheses for Ready', (tester) async {
    final service = WorkspaceService();
    final orders = service.data['orders'] as List;
    (orders.first as Map)['status'] = 'Ready for Pickup';
    await tester.pumpWidget(
      MaterialApp(
        home: SellerDashboardPage(user: user, service: service),
      ),
    );
    await tester.pumpAndSettle();
    await menu(tester, 'Orders');
    expect(find.text('All (1)'), findsOneWidget);
    expect(find.text('Ready (1)'), findsOneWidget);
    expect(find.text('Ready 1'), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey('seller-order-chip-ready_for_pickup')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('seller-order-card-7')), findsOneWidget);
  });

  testWidgets(
    'seller sections use real workspace shape and Add Product belongs only to products',
    (tester) async {
      final service = WorkspaceService();
      await tester.pumpWidget(
        MaterialApp(
          home: SellerDashboardPage(user: user, service: service),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sales Overview'), findsOneWidget);
      expect(find.text('Add Product'), findsNothing);
      expect(find.byType(FloatingBottomNavbar), findsNothing);
      await menu(tester, 'Products');
      expect(find.byKey(const ValueKey('seller-add-product')), findsOneWidget);
      expect(find.text('Test Notebook'), findsOneWidget);
      await menu(tester, 'Inventory');
      expect(find.text('Large · SKU: TST-L-001'), findsOneWidget);
      expect(find.text('On Hand'), findsOneWidget);
      expect(find.text('Reserved'), findsOneWidget);
      await menu(tester, 'Bundle Suggestions');
      expect(find.text('Add Product'), findsNothing);
      await menu(tester, 'Orders');
      expect(find.text('All (1)'), findsOneWidget);
      expect(find.text('Processing (1)'), findsOneWidget);
      expect(find.text('Processing 1'), findsNothing);
      final orderCard = find.byKey(const ValueKey('seller-order-card-7'));
      expect(orderCard, findsOneWidget);
      expect(
        find.descendant(
          of: orderCard,
          matching: find.textContaining(
            'Order #TEST-ORDER',
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(orderCard);
      await tester.tap(orderCard);
      await tester.pumpAndSettle();
      expect(find.text('Cash on Pickup'), findsNothing);
      expect(find.text('Not recorded'), findsWidgets);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(service.loads, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'My Products search is local, collapsible and preserves status/type filters',
    (tester) async {
      final service = WorkspaceService();
      final products = service.data['products'] as List;
      (products[1] as Map)['approval_status'] = 'pending';
      (products[2] as Map)['is_archived'] = true;
      var globalSearches = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: SellerDashboardPage(
            user: user,
            service: service,
            initialDestination: SellerDestination.products,
            onSearch: () => globalSearches++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final search = find.widgetWithText(TextField, 'Search my products');
      expect(search, findsOneWidget);
      expect(find.byKey(const ValueKey('seller-product-1')), findsOneWidget);
      final headerTop = tester.getTopLeft(find.text('Products')).dy;
      await tester.enterText(search, 'Notebook');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('seller-product-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('seller-product-2')), findsNothing);
      expect(globalSearches, 0);
      expect(service.loads, 1);
      await tester.enterText(search, '');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('seller-product-2')), findsOneWidget);
      expect(tester.getTopLeft(find.text('Products')).dy, headerTop);
      Future<void> filter(String label) async {
        if (['All', 'Single', 'Bundles'].contains(label)) {
          final chip = find.widgetWithText(ChoiceChip, label);
          await tester.ensureVisible(chip);
          await tester.tap(chip);
        } else {
          await tester.tap(find.byTooltip('Filter products'));
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(PopupMenuItem<String>, label));
        }
        await tester.pumpAndSettle();
      }

      await filter('Bundles');
      expect(find.byKey(const ValueKey('seller-product-3')), findsOneWidget);
      expect(find.byKey(const ValueKey('seller-product-1')), findsNothing);
      await filter('Single');
      expect(find.byKey(const ValueKey('seller-product-3')), findsNothing);
      await filter('Unpublished');
      expect(find.byKey(const ValueKey('seller-product-2')), findsOneWidget);
      expect(find.byKey(const ValueKey('seller-product-1')), findsNothing);
      await filter('Published');
      expect(find.byKey(const ValueKey('seller-product-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('seller-product-3')), findsNothing);
      await filter('Restricted');
      expect(find.text('No Restricted Products'), findsOneWidget);
      expect(find.text('No products match this filter.'), findsOneWidget);
      await filter('All');
      expect(find.byKey(const ValueKey('seller-product-1')), findsNothing);
      await filter('All Statuses');
      expect(find.byKey(const ValueKey('seller-product-1')), findsOneWidget);
      await filter('Single');
      await filter('Archived');
      expect(find.byKey(const ValueKey('seller-product-3')), findsNothing);
      await filter('Bundles');
      expect(find.byKey(const ValueKey('seller-product-3')), findsOneWidget);
      await tester.tap(find.byTooltip('Product actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View Details'));
      await tester.pumpAndSettle();
      expect(find.text('Listing Status'), findsOneWidget);
      expect(find.text('Bundle Components'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Product actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View Inventory'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('seller-inventory-product-scope')),
        findsOneWidget,
      );
      expect(
        find.text('No inventory records for this product.'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('seller-inventory-card-TST-L-001')),
        findsNothing,
      );
      expect(service.loads, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'product card white surface, temporary ink, keyboard outline and menu dismissal',
    (tester) async {
      final service = WorkspaceService();
      await tester.pumpWidget(
        MaterialApp(
          home: SellerDashboardPage(
            user: user,
            service: service,
            initialDestination: SellerDestination.products,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final card = find.byKey(const ValueKey('seller-product-1'));
      final interaction = find.descendant(
        of: card,
        matching: find.byKey(const ValueKey('seller-product-interaction-1')),
      );
      final inkFinder = find.descendant(
        of: interaction,
        matching: find.byType(InkWell),
      );
      final outline = find.descendant(
        of: card,
        matching: find.byKey(
          const ValueKey('seller-product-interaction-outline'),
        ),
      );
      Color borderColor() =>
          ((tester.widget<DecoratedBox>(outline).decoration as BoxDecoration)
                      .border!
                  as Border)
              .top
              .color;
      void checkWhite() {
        expect(
          (tester.widget<Container>(card).decoration as BoxDecoration).color,
          Colors.white,
        );
        final ink = tester.widget<InkWell>(inkFinder);
        expect(ink.hoverColor, Colors.transparent);
        expect(ink.focusColor, Colors.transparent);
        expect(ink.highlightColor!.a, greaterThan(0));
        expect(ink.splashColor!.a, greaterThan(0));
      }

      checkWhite();
      final image = tester.widget<ProductImage>(
        find.descendant(of: card, matching: find.byType(ProductImage)),
      );
      expect(image.fit, BoxFit.cover);
      expect(image.backgroundColor, Colors.white);
      expect(
        tester.getSize(
          find.descendant(of: card, matching: find.byType(ProductImage)),
        ),
        const Size(72, 72),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(interaction));
      await tester.pumpAndSettle();
      checkWhite();
      expect(borderColor(), isNot(Colors.transparent));
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(borderColor(), Colors.transparent);
      await mouse.removePointer();

      // Cancel a touch press without opening a detail route.
      final touch = await tester.startGesture(tester.getCenter(interaction));
      await tester.pump(const Duration(milliseconds: 120));
      await touch.cancel();
      await tester.pumpAndSettle();
      checkWhite();
      expect(borderColor(), Colors.transparent);

      final oldStrategy = FocusManager.instance.highlightStrategy;
      addTearDown(() => FocusManager.instance.highlightStrategy = oldStrategy);
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      Focus.of(tester.element(outline)).requestFocus();
      await tester.pumpAndSettle();
      checkWhite();
      expect(borderColor(), isNot(Colors.transparent));
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTouch;
      await tester.pumpAndSettle();
      expect(borderColor(), Colors.transparent);
      await tester.tap(
        find.descendant(of: card, matching: find.byTooltip('Product actions')),
      );
      await tester.pumpAndSettle();
      expect(find.text('View Details'), findsOneWidget);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.text('View Details'), findsNothing);
      checkWhite();
      expect(borderColor(), Colors.transparent);
      await tester.tap(interaction);
      await tester.pumpAndSettle();
      expect(find.text('Listing Status'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      checkWhite();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('product menus combine filters and exercise every sort', (
    tester,
  ) async {
    final service = WorkspaceService();
    await tester.pumpWidget(
      MaterialApp(
        home: SellerDashboardPage(
          user: user,
          service: service,
          initialDestination: SellerDestination.products,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Single'));
    await tester.pumpAndSettle();
    Future<void> select(String tooltip, String label) async {
      await tester.tap(find.byTooltip(tooltip));
      await tester.pumpAndSettle();
      final option = find.widgetWithText(PopupMenuItem<String>, label);
      await tester.ensureVisible(option);
      await tester.tap(option);
      await tester.pumpAndSettle();
      expect(option, findsNothing);
    }

    await select('Filter products', 'Published');
    final chip = find.byKey(const ValueKey('seller-product-status-chip'));
    expect(chip, findsOneWidget);
    expect(find.text('2 products'), findsOneWidget);
    final notebook = find.byKey(const ValueKey('seller-product-1'));
    final pen = find.byKey(const ValueKey('seller-product-2'));
    for (final (label, penFirst) in [
      ('Newest First', false),
      ('Oldest First', true),
      ('Name (A\u2013Z)', false),
      ('Name (Z\u2013A)', true),
      ('Price: Low to High', true),
      ('Price: High to Low', false),
      ('Stock: Low to High', true),
      ('Stock: High to Low', false),
    ]) {
      await select('Sort products', label);
      expect(
        tester.getTopLeft(pen).dy < tester.getTopLeft(notebook).dy,
        penFirst,
        reason: label,
      );
      expect(chip, findsOneWidget);
    }
    tester.widget<InputChip>(chip).onDeleted!();
    await tester.pumpAndSettle();
    expect(chip, findsNothing);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Single'))
          .selected,
      isTrue,
    );
    expect(find.byKey(const ValueKey('seller-product-3')), findsNothing);
    expect(service.loads, 1);
    expect(tester.takeException(), isNull);
  });

  for (final (size, scale) in [
    (const Size(320, 720), 1.0),
    (const Size(390, 844), 1.0),
    (const Size(320, 812), 2.0),
    (const Size(844, 390), 2.0),
  ]) {
    testWidgets('product popups fit $size at ${scale}x text', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final service = WorkspaceService();
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: SellerDashboardPage(
            user: user,
            service: service,
            initialDestination: SellerDestination.products,
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final (tooltip, heading, label) in [
        ('Filter products', 'Product status', 'Published'),
        ('Sort products', 'Sort by', 'Stock: High to Low'),
      ]) {
        final trigger = find.byTooltip(tooltip);
        if (tooltip == 'Sort products') {
          final status = find.byKey(
            const ValueKey('seller-product-status-trigger'),
          );
          final sort = find.byKey(
            const ValueKey('seller-product-sort-trigger'),
          );
          expect(
            tester.getRect(sort).right,
            closeTo(tester.getRect(status).right, 1),
          );
        }
        final ink = find.descendant(
          of: trigger,
          matching: find.byType(InkWell),
        );
        expect(ink, findsOneWidget);
        expect(
          tester.widget<InkWell>(ink).borderRadius,
          BorderRadius.circular(10),
        );
        await tester.ensureVisible(trigger);
        await tester.tap(trigger);
        await tester.pumpAndSettle();
        expect(find.text(heading), findsOneWidget);
        final option = find.widgetWithText(PopupMenuItem<String>, label);
        await tester.ensureVisible(option);
        await tester.pumpAndSettle();
        final rect = tester.getRect(option);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(size.width));
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.bottom, lessThanOrEqualTo(size.height));
        await tester.tap(option);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets(
    'product sorting, restock deduplication and exact inventory scope',
    (tester) async {
      final service = WorkspaceService();
      final inventory = (service.data['inventory'] as List)
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
      service.data['inventory'] = inventory;
      inventory[0].addAll({
        'sku_id': 11,
        'can_receive': true,
        'status': 'low_stock',
      });
      inventory.add({...inventory[0], 'sku_id': 12, 'sku': 'SECOND'});
      inventory.add({
        ...inventory[0],
        'product_id': 2,
        'product_name': 'Test Pen',
        'sku_id': 21,
        'status': 'out_of_stock',
      });
      inventory.add({
        ...inventory[0],
        'product_id': 3,
        'sku_id': 31,
        'derived': true,
        'can_receive': false,
        'status': 'out_of_stock',
      });
      await tester.pumpWidget(
        MaterialApp(
          home: SellerDashboardPage(
            user: user,
            service: service,
            initialDestination: SellerDestination.products,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 products need restocking'), findsOneWidget);
      expect(find.text('3 products'), findsOneWidget);
      await tester.tap(find.byTooltip('Sort products'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(PopupMenuItem<String>, 'Price: Low to High'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Price (low)'), findsOneWidget);
      final pen = find.byKey(const ValueKey('seller-product-2'));
      final notebook = find.byKey(const ValueKey('seller-product-1'));
      expect(
        tester.getTopLeft(pen).dy,
        lessThan(tester.getTopLeft(notebook).dy),
      );
      await tester.tap(
        find.descendant(
          of: notebook,
          matching: find.byTooltip('Product actions'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('View Inventory'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('seller-inventory-product-scope')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('seller-inventory-card-11')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('seller-inventory-card-12')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('seller-inventory-card-21')),
        findsNothing,
      );
      final scope = tester.widget<InputChip>(
        find.byKey(const ValueKey('seller-inventory-product-scope')),
      );
      scope.onDeleted!();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('seller-inventory-product-scope')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final size in [
    const Size(320, 720),
    const Size(390, 844),
    const Size(844, 390),
  ]) {
    testWidgets(
      'seller listing actions edit, retry, hide, publish, archive and restore at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final service = WorkspaceService();
        await tester.pumpWidget(
          MaterialApp(
            home: SellerDashboardPage(
              user: user,
              service: service,
              initialDestination: SellerDestination.products,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final product = find.byKey(const ValueKey('seller-product-1'));
        Future<void> action(String label) async {
          final search = find.widgetWithText(TextField, 'Search my products');
          await tester.enterText(search, 'Notebook');
          tester.testTextInput.hide();
          await tester.pumpAndSettle();
          final button = find.descendant(
            of: product,
            matching: find.byTooltip('Product actions'),
          );
          await tester.ensureVisible(button);
          await tester.tap(button);
          await tester.pumpAndSettle();
          final choice = find.text(label);
          await tester.ensureVisible(choice);
          await tester.tap(choice);
          await tester.pumpAndSettle();
        }

        final confirm = find.byKey(const ValueKey('seller-listing-confirm'));
        await action('Edit Product');
        await tester.ensureVisible(
          find.widgetWithText(TextFormField, 'Product Name'),
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Product Name'),
          'Updated Notebook',
        );
        await tester.ensureVisible(find.widgetWithText(TextFormField, 'Price'));
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Price'),
          '25.50',
        );
        tester.testTextInput.hide();
        service.failListing = true;
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Listing offline'));
        expect(find.text('Listing offline'), findsOneWidget);
        service.failListing = false;
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(find.text('Updated Notebook'), findsOneWidget);
        await action('Unpublish');
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: product, matching: find.text('Unpublished')),
          findsOneWidget,
        );
        await action('Publish Product');
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: product, matching: find.text('Published')),
          findsOneWidget,
        );
        await action('Archive Product');
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: product, matching: find.text('Archived')),
          findsOneWidget,
        );
        await action('Restore Product');
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: product, matching: find.text('Published')),
          findsOneWidget,
        );
        expect(service.listingCalls, 6);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'empty My Products keeps working Add menu callbacks without sample records',
    (tester) async {
      var singles = 0;
      final destinations = <SellerDestination>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SellerWorkspaceContent(
              destination: SellerDestination.products,
              data: sellerWorkspaceFixture(products: []),
              onNavigate: destinations.add,
              onAddProduct: () => singles++,
              onCreateBundle: (_) {},
              onReload: () {},
              onPeriod: (_) {},
              onOrdersPage: (_) {},
              sellerFirstName: '',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No Products Yet'), findsOneWidget);
      expect(
        find.text('Tap Add Product to list your first item.'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(TextField, 'Search my products'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final (size, scale) in [
    (const Size(320, 812), 2.0),
    (const Size(844, 390), 2.0),
  ]) {
    testWidgets('My Products fixed header and search fit $size at ${scale}x', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: SellerDashboardPage(
            user: user,
            service: WorkspaceService(),
            initialDestination: SellerDestination.products,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final headingTop = tester.getTopLeft(find.text('Products')).dy;
      expect(
        find.widgetWithText(TextField, 'Search my products'),
        findsOneWidget,
      );
      await tester.drag(
        find.byKey(const PageStorageKey('seller-products')),
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Products')).dy, headingTop);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'qualifying pair opens existing Product workflow and shows actual review status',
    (tester) async {
      final service = WorkspaceService();
      await tester.pumpWidget(
        MaterialApp(
          home: SellerDashboardPage(user: user, service: service),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Welcome back, Test!'), findsNothing);
      expect(
        find.byKey(const ValueKey('seller-overview-subtitle')),
        findsNothing,
      );
      expect(
        tester.getRect(find.text('Seller Dashboard')).bottom,
        lessThan(tester.getRect(find.text('To Do')).top),
      );
      for (final label in [
        'Total Sales',
        'Completed',
        'Cancelled',
        'Pending Now',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.byIcon(Iconsax.wallet_2_copy), findsOneWidget);
      expect(find.byIcon(Icons.cancel_outlined), findsOneWidget);
      expect(find.byIcon(Iconsax.tick_circle_copy), findsOneWidget);
      expect(find.byIcon(Iconsax.clock_copy), findsOneWidget);
      await menu(tester, 'Suggested Product Bundles');
      for (final label in ['Support', 'Confidence', 'Lift', 'SYNTHETIC']) {
        expect(find.text(label), findsNothing);
      }
      expect(find.text('View Suggestion'), findsNothing);
      await Scrollable.ensureVisible(
        tester.element(find.text('Create Bundle')),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create Bundle'));
      await tester.pumpAndSettle();
      expect(find.byType(SellerBundleForm), findsOneWidget);
      expect(find.text('Stock Quantity'), findsNothing);
      final bundleScroll = find
          .descendant(
            of: find.byType(SellerBundleForm),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Publish Bundle'),
        150,
        scrollable: bundleScroll,
      );
      await Scrollable.ensureVisible(
        tester.element(find.text('Publish Bundle')),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish Bundle'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.widgetWithText(TextFormField, 'Bundle Price (₱)'),
        -150,
        scrollable: bundleScroll,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Enter a valid price with at most two decimal places.'),
        findsOneWidget,
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Bundle Price (₱)'),
        '25',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('School Supplies').last);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Publish Bundle'),
        150,
        scrollable: bundleScroll,
      );
      await Scrollable.ensureVisible(
        tester.element(find.text('Publish Bundle')),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish Bundle'));
      await tester.pumpAndSettle();
      expect(service.lastProduct?['product_type'], 'bundle');
      expect(service.lastProduct?['stock'], isNull);
      expect(find.text('Products'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('seller-product-9')),
        160,
        scrollable: find
            .descendant(
              of: find.byKey(const PageStorageKey('seller-products')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('seller-product-9')),
          matching: find.text('Published'),
        ),
        findsOneWidget,
      );
      expect(find.text('My Bundle Suggestions'), findsNothing);
      expect(tester.takeException(), isNull);
      await menu(tester, 'Sales');
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Sales')),
        findsOneWidget,
      );
      final weekly = find.byKey(const ValueKey('seller-sales-period-7'));
      expect(
        find.byKey(const ValueKey('seller-sales-period-chips')),
        findsOneWidget,
      );
      expect(weekly.hitTestable(), findsOneWidget);
      expect(
        find.descendant(of: weekly, matching: find.text('Weekly')),
        findsOneWidget,
      );
      // The Sales screen can already be on Weekly. Select Daily first so
      // the subsequent Weekly action exercises a real change of period.
      final daily = find.byKey(const ValueKey('seller-sales-period-day'));
      await tester.tap(daily);
      await tester.pumpAndSettle();
      expect(service.period, 'day');
      expect(tester.widget<InkWell>(daily).onTap, isNull);
      final loadsBeforeWeekly = service.loads;
      await tester.tap(weekly);
      await tester.pumpAndSettle();
      expect(service.period, '7');
      expect(service.loads, loadsBeforeWeekly + 1);
      expect(tester.widget<InkWell>(weekly).onTap, isNull);
      // Settings is removed from drawer; header Profile still opens Profile with Account & Security.
      await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsNothing);
      await tester.tap(find.byTooltip('Open Profile'));
      await tester.pumpAndSettle();
      final profile = find.byType(ProfilePage);
      expect(profile, findsOneWidget);
      expect(tester.widget<ProfilePage>(profile).initialSection, isNull);
      expect(find.byType(AccountSecurityPage), findsNothing);
    },
  );

  testWidgets(
    'unapproved seller cannot open navigation; transient failure retries; revocation hides drawer',
    (tester) async {
      final service = WorkspaceService()..approved = false;
      await tester.pumpWidget(
        MaterialApp(
          home: SellerDashboardPage(user: user, service: service),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Open seller menu'), findsNothing);
      expect(find.byType(SellerDrawer), findsNothing);
      expect(service.loads, 0);
      service.approved = true;
      service.fail = true;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Workspace offline'), findsOneWidget);
      service.fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Sales Overview'), findsOneWidget);
      service.approved = false;
      await tester.drag(find.byType(ListView).first, const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Open seller menu'), findsNothing);
      expect(
        find.text('Approved active seller access is required.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'unapproved seller shows BackButton without header profile avatar or drawer button',
    (tester) async {
      final service = WorkspaceService()..approved = false;
      await tester.pumpWidget(
        MaterialApp(
          home: SellerDashboardPage(
            user: user,
            service: service,
            onProfile: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(find.byTooltip('Open seller menu'), findsNothing);
      expect(
        find.byKey(const ValueKey('seller-header-profile-avatar')),
        findsNothing,
      );
      expect(find.byType(SellerDrawer), findsNothing);
    },
  );

  testWidgets(
    'seller additions share Home and navbar; existing tools return without hiding catalogs',
    (tester) async {
      final service = WorkspaceService();
      SharedPreferences.setMockInitialValues({
        'campushub_logged_user': jsonEncode({
          'id': 1,
          'username': 'test-seller',
          'first_name': 'Ana',
          'full_name': 'Ana Seller',
          'user_type': 'student',
          'role': 'User',
          'profile_completed': true,
        }),
      });
      await http.runWithClient(
        () async {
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
          // Keep this navigation test isolated from ChatService's WebSocket.
          final preferences = await SharedPreferences.getInstance();
          await preferences.setString('campushub_chat_token', 'test-token');
          expect(find.byType(FloatingBottomNavbar), findsOneWidget);
          expect(find.byTooltip('Open menu'), findsOneWidget);
          expect(find.byTooltip('Open seller menu'), findsNothing);
          expect(
            find.byKey(const ValueKey('home-seller-card-1')),
            findsOneWidget,
          );
          expect(find.text('Sales Overview'), findsNothing);
          await tester.tap(find.byKey(const ValueKey('home-seller-card-1')));
          await tester.pumpAndSettle();
          expect(find.text('Sales Overview'), findsOneWidget);
          expect(find.textContaining('Total Sales ·'), findsNothing);
          expect(find.byType(DropdownButtonFormField<String>), findsNothing);
          final previousLoads = service.loads;
          final filterRect = tester.getRect(
            find.byTooltip('Filter sales period'),
          );
          await tester.tap(find.byTooltip('Filter sales period'));
          await tester.pumpAndSettle();
          expect(
            tester
                .getRect(
                  find.widgetWithText(CheckedPopupMenuItem<String>, 'Daily'),
                )
                .top,
            greaterThanOrEqualTo(filterRect.bottom + 8),
          );
          expect(
            tester
                .widget<CheckedPopupMenuItem<String>>(
                  find.widgetWithText(CheckedPopupMenuItem<String>, 'Weekly'),
                )
                .checked,
            isTrue,
          );
          await tester.tap(
            find.widgetWithText(CheckedPopupMenuItem<String>, 'Daily'),
          );
          await tester.pumpAndSettle();
          expect(service.period, 'day');
          expect(service.loads, previousLoads + 1);
          final dailyFilterRect = tester.getRect(
            find.byTooltip('Filter sales period'),
          );
          await tester.tap(find.byTooltip('Filter sales period'));
          await tester.pumpAndSettle();
          expect(
            tester
                .getRect(
                  find.widgetWithText(CheckedPopupMenuItem<String>, 'Daily'),
                )
                .top,
            greaterThanOrEqualTo(dailyFilterRect.bottom + 8),
          );
          expect(
            tester
                .widget<CheckedPopupMenuItem<String>>(
                  find.widgetWithText(CheckedPopupMenuItem<String>, 'Daily'),
                )
                .checked,
            isTrue,
          );
          await tester.tap(
            find.widgetWithText(CheckedPopupMenuItem<String>, 'Monthly'),
          );
          await tester.pumpAndSettle();
          expect(service.period, 'month');
          await menu(tester, 'Home');
          expect(find.byType(FloatingBottomNavbar), findsOneWidget);
          await tester.tap(find.byKey(const Key('navbar-center-add-button')));
          await tester.pumpAndSettle();
          expect(find.text('Product Details'), findsOneWidget);
          expect(find.byType(FloatingBottomNavbar), findsNothing);
          await tester.tap(find.byType(BackButton));
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<FloatingBottomNavbar>(find.byType(FloatingBottomNavbar))
                .currentIndex,
            0,
          );
          await tester.tap(find.byKey(const ValueKey('navbar-item-2')));
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<FloatingBottomNavbar>(find.byType(FloatingBottomNavbar))
                .currentIndex,
            2,
          );
          await tester.tap(find.byKey(const ValueKey('navbar-item-3')));
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<FloatingBottomNavbar>(find.byType(FloatingBottomNavbar))
                .currentIndex,
            3,
          );
          await tester.tap(find.byKey(const ValueKey('navbar-item-0')));
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('home-search')), findsNothing);
          expect(find.byTooltip('Search'), findsOneWidget);
          await tester.tap(find.byTooltip('Open menu'));
          await tester.pumpAndSettle();
          expect(find.byType(CampusHubDrawer), findsOneWidget);
          expect(
            find.descendant(
              of: find.byType(CampusHubDrawer),
              matching: find.text('Marketplace'),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: find.byType(CampusHubDrawer),
              matching: find.text('Facilities Booking'),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: find.byType(CampusHubDrawer),
              matching: find.text('My Cart'),
            ),
            findsNothing,
          );
          final productTool = find.descendant(
            of: find.byType(Drawer),
            matching: find.text('Products'),
          );
          await tester.scrollUntilVisible(
            productTool,
            180,
            scrollable: find
                .descendant(
                  of: find.byType(Drawer),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.tap(productTool);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('seller-add-product')),
            findsOneWidget,
          );
          // Header omits profile avatar; Profile remains reachable from the drawer.
          expect(
            find.byKey(const ValueKey('seller-header-profile-avatar')),
            findsNothing,
          );
          expect(find.byType(SellerDrawer), findsNothing);
          await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
          await tester.pumpAndSettle();
          expect(find.byType(SellerDrawer), findsOneWidget);
          await tester.ensureVisible(
            find.byKey(const ValueKey('seller-profile-avatar')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Open Profile'));
          await tester.pumpAndSettle();
          expect(find.byType(ProfilePage), findsOneWidget);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byTooltip('Open seller menu'), findsNothing);
          // Back from Profile returns to the seller workspace; Home exits it.
          await menu(tester, 'Home');
          await tester.pumpAndSettle();
          expect(find.byType(FloatingBottomNavbar), findsOneWidget);
          await tester.tap(find.byTooltip('Open menu'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Products'));
          await tester.pumpAndSettle();
          await menu(tester, 'Home');
          expect(find.byTooltip('Open seller menu'), findsNothing);
          final nav = tester.widget<FloatingBottomNavbar>(
            find.byType(FloatingBottomNavbar),
          );
          expect(nav.currentIndex, 0);
          expect(nav.effectiveItems.map((item) => item.label), [
            'Home',
            'Marketplace',
            'Services',
            'Facilities',
          ]);
          expect((await SessionService.loadUser())!.id, 1);
          expect(
            find.byKey(const ValueKey('home-brand-wordmark')),
            findsOneWidget,
          );
          await tester.tap(find.byTooltip('Open menu'));
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(const ValueKey('seller-profile-avatar')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.descendant(
              of: find.byType(CampusHubDrawer),
              matching: find.byTooltip('Open Profile'),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('profile-apply-to-sell')),
            findsNothing,
          );
          expect(find.text('Seller Dashboard'), findsNothing);
          await tester.binding.handlePopRoute(); // Return from Profile to Home.
          await tester.pumpAndSettle();
          expect(find.byType(FloatingBottomNavbar), findsOneWidget);
          tester
              .widget<FloatingBottomNavbar>(find.byType(FloatingBottomNavbar))
              .onTap(0);
          await tester.pumpAndSettle();
          expect(find.byTooltip('Open menu'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('home-seller-card-1')),
            findsOneWidget,
          );
          // Mount the lazy catalog section, then let its FutureBuilder resolve.
          await tester.scrollUntilVisible(
            find.descendant(
              of: find.byType(HomePage),
              matching: find.text('Marketplace'),
            ),
            240,
            scrollable: find
                .descendant(
                  of: find.byType(HomePage),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.text('Test Chocolate'),
            240,
            scrollable: find
                .descendant(
                  of: find.byType(HomePage),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.pumpAndSettle();
          expect(find.text('Test Chocolate'), findsWidgets);
          expect(find.byType(FloatingBottomNavbar), findsOneWidget);

          expect(tester.takeException(), isNull);
        },
        () => MockClient(
          (request) async => http.Response(
            jsonEncode(
              request.url.path.contains('/workspace/')
                  ? sellerWorkspaceFixture()
                  : request.url.path.contains('/access-status/')
                  ? {'status': 'approved', 'is_approved_seller': true}
                  : {'products': [], 'facilities': []},
            ),
            200,
          ),
        ),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
