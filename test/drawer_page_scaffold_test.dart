import 'package:campushub/module_app/widgets/navigation/campushub_header.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:campushub/module_app/screens/facilities/facility_booking_history_screen.dart';
import 'package:campushub/module_app/screens/facilities/facility_booking_status_screen.dart';
import 'package:campushub/module_app/screens/profile_details_pages.dart';
import 'package:campushub/module_app/screens/seller_dashboard_page.dart';
import 'package:campushub/module_app/services/facility_booking_service.dart';
import 'package:campushub/module_app/theme/app_typography.dart';
import 'package:campushub/module_app/widgets/facilities/booking_widgets.dart';
import 'package:campushub/module_app/widgets/navigation/drawer_page_scaffold.dart';
import 'package:campushub/module_app/widgets/navigation/header_search_button.dart';
import 'package:campushub/module_app/widgets/navigation/scoped_search_page.dart';
import 'package:campushub/module_app/widgets/navigation/seller_drawer.dart';
import 'package:campushub/module_app/widgets/navigation/header_profile_button.dart';
import 'package:campushub/module_app/widgets/profile/profile_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'seller_home_layout_test.dart' show reviewFonts;
import 'seller_workspace_test.dart' show user, WorkspaceService, menu;

// In-memory test responses only; no production booking or order is created.
class HistoryService extends FacilityBookingService {
  int reads = 0;
  int cancels = 0;
  bool fail = false;
  List<Map<String, dynamic>> rows = [];
  @override
  Future<Map<String, dynamic>> request(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    if (path.endsWith('/cancel/')) {
      cancels++;
      final id = path.split('/')[1];
      final row = rows.firstWhere((item) => '${item['id']}' == id);
      row['status'] = 'cancelled';
      return {'booking': row};
    }
    expect(body, isNull);
    reads++;
    if (fail) throw const BookingException('History temporarily unavailable');
    if (path == 'bookings/') return {'bookings': rows};
    final id = path.split('/')[1];
    return {'booking': rows.firstWhere((item) => '${item['id']}' == id)};
  }
}

Future<void> openPage(WidgetTester tester, Widget page) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => page)),
            child: const Text('Open history'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open history'));
  await tester.pumpAndSettle();
}

void expectDrawerHeader(WidgetTester tester, String title) {
  expect(find.byType(AppBar), findsOneWidget);
  expect(find.byType(HeaderProfileButton), findsNothing);
  expect(find.byKey(const ValueKey('header-profile-outline')), findsNothing);
  final bar = tester.widget<AppBar>(find.byType(AppBar));
  expect(bar.backgroundColor, Colors.white);
  expect(bar.surfaceTintColor, Colors.white);
  expect(bar.elevation, 0);
  expect(bar.scrolledUnderElevation, 0);
  expect(bar.titleSpacing, 0);
  expect(bar.leading, isNull);
  expect(find.byType(HeaderBackButton), findsOneWidget);
  expect(find.byTooltip('Search'), findsOneWidget);
  expect(find.byTooltip('Notifications'), findsOneWidget);
  expect(
    tester.widget<Text>(find.text(title)).style,
    DrawerPageScaffold.titleStyle,
  );
  expect(
    tester.getRect(find.text(title)).top,
    lessThan(tester.getRect(find.byType(AppBar)).bottom),
  );
}

void expectNavyDrawerHeader(
  WidgetTester tester,
  String title, {
  required String searchHint,
  String searchKey = 'purchases-search-bar',
}) {
  expect(find.byType(HeaderProfileButton), findsNothing);
  expect(find.byKey(const ValueKey('header-profile-outline')), findsNothing);
  final headerFinder = find.byKey(const ValueKey('drawer-navy-header'));
  expect(headerFinder, findsOneWidget);
  final headerBox = tester.widget<DecoratedBox>(headerFinder);
  final decoration = headerBox.decoration as BoxDecoration;
  expect(decoration.color, const Color(0xFF1A1851));
  expect(
    decoration.borderRadius,
    const BorderRadius.vertical(bottom: Radius.circular(18)),
  );
  final titleWidget = tester.widget<Text>(find.text(title));
  expect(titleWidget.style?.color, Colors.white);
  expect(
    tester.getRect(find.text(title)).bottom,
    lessThan(tester.getRect(headerFinder).bottom),
  );
  expect(find.byTooltip('Notifications'), findsOneWidget);
  expect(
    find.descendant(
      of: find.byKey(ValueKey(searchKey)),
      matching: find.text(searchHint),
    ),
    findsOneWidget,
  );
  expect(find.byType(HeaderSearchButton), findsOneWidget);
  expect(
    tester.getRect(find.byKey(ValueKey(searchKey))).bottom,
    lessThanOrEqualTo(tester.getRect(headerFinder).bottom),
  );
}

void expectPurchasesNavyHeader(WidgetTester tester) => expectNavyDrawerHeader(
  tester,
  'My Purchases',
  searchHint: 'Search your purchases\u2026',
  searchKey: 'purchases-search-bar',
);

void expectBookingsNavyHeader(WidgetTester tester) => expectNavyDrawerHeader(
  tester,
  'My Bookings',
  searchHint: 'Search your bookings\u2026',
  searchKey: 'bookings-search-bar',
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'shared header preserves actions, title semantics and route Back',
    (tester) async {
      var searches = 0, notifications = 0, extra = 0;
      await openPage(
        tester,
        DrawerPageScaffold(
          title: 'My Purchases',
          user: user,
          body: const Text('Saved content'),
          onProfile: () {},
          onSearch: () => searches++,
          onNotifications: () => notifications++,
          extraActions: [
            IconButton(
              tooltip: 'Extra',
              onPressed: () => extra++,
              icon: const Icon(Icons.more_horiz),
            ),
          ],
        ),
      );
      expectDrawerHeader(tester, 'My Purchases');
      final semantics = tester.ensureSemantics();
      expect(
        tester
            .getSemantics(find.text('My Purchases'))
            .getSemanticsData()
            .flagsCollection
            .isHeader,
        isTrue,
      );
      semantics.dispose();
      await tester.tap(find.byTooltip('Search'));
      await tester.tap(find.byTooltip('Notifications'));
      await tester.tap(find.byTooltip('Extra'));
      expect([searches, notifications, extra], [1, 1, 1]);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Open history'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'purchases reuse saved content; Profile and missing-user entries retain My Orders',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'campushub_logged_user': jsonEncode({'id': user.id, 'email': user.email}),
        'campushub_chat_token': 'test-token',
      });
      await http.runWithClient(
        () async {
          await openPage(
            tester,
            ProfileOrdersPage(fromDrawer: true, user: user, onSearch: () {}),
          );
          expectPurchasesNavyHeader(tester);
          expect(find.byType(HeaderBackButton), findsOneWidget);
          expect(
            tester
                .widget<ProfileDetailScaffold>(
                  find.byType(ProfileDetailScaffold),
                )
                .embedded,
            isTrue,
          );
          expect(find.text('Recorded test notebook'), findsOneWidget);
          expect(find.text('x2'), findsOneWidget);
          expect(find.text('My Orders'), findsNothing);
          await tester.tap(find.byTooltip('Back'));
          await tester.pumpAndSettle();
          for (final page in [
            const ProfileOrdersPage(),
            const ProfileOrdersPage(fromDrawer: true),
          ]) {
            await tester.pumpWidget(MaterialApp(home: page));
            await tester.pumpAndSettle();
            expect(find.text('My Purchases'), findsOneWidget);
            expect(find.byType(HeaderProfileButton), findsNothing);
            expect(
              tester
                  .widget<ProfileDetailScaffold>(
                    find.byType(ProfileDetailScaffold),
                  )
                  .embedded,
              isFalse,
            );
            expect(find.text('Recorded test notebook'), findsOneWidget);
            await tester.pumpWidget(const SizedBox.shrink());
          }
          expect(tester.takeException(), isNull);
        },
        () => MockClient(
          (_) async => http.Response(
            jsonEncode({
              'orders': [
                {
                  'id': 1,
                  'product_name': 'Recorded test notebook',
                  'quantity': 2,
                  'total_price': '40.00',
                  'option': 'Large',
                  'status': 'pending',
                },
              ],
            }),
            200,
            headers: const {'content-type': 'application/json'},
          ),
        ),
      );
    },
  );

  testWidgets(
    'bookings retain refresh, retry and detail header; Back restores history',
    (tester) async {
      final service = HistoryService();
      await openPage(
        tester,
        FacilityBookingHistoryScreen(
          fromDrawer: true,
          user: user,
          service: service,
          onSearch: () {},
        ),
      );
      expectBookingsNavyHeader(tester);
      expect(find.text('No Bookings Yet'), findsOneWidget);
      expect(
        find.text('Facility and service bookings will show here.'),
        findsOneWidget,
      );
      expect(find.text('Book a Facility'), findsOneWidget);
      expect(
        tester.widget<BookingScaffold>(find.byType(BookingScaffold)).embedded,
        isTrue,
      );
      final before = service.reads;
      service.rows = [
        {
          'id': 1,
          'status': 'pending',
          'status_label': 'Pending',
          'payment_status': 'unpaid',
          'date': '2026-11-13',
          'created_at': '2026-11-13T08:00:00+08:00',
          'start': '08:00',
          'end': '09:00',
          'total_amount': '500.00',
          'facility': {
            'id': '1',
            'name': 'Test Covered Court',
            'facility_type': 'covered_court',
          },
        },
      ];
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 350));
      await tester.pumpAndSettle();
      expect(service.reads, greaterThan(before));
      expect(find.text('Test Covered Court'), findsOneWidget);
      await tester.tap(find.text('Test Covered Court'));
      await tester.pumpAndSettle();
      expect(find.byType(FacilityBookingStatusScreen), findsOneWidget);
      expect(find.byType(HeaderProfileButton), findsNothing);
      expect(
        tester.widget<BookingScaffold>(find.byType(BookingScaffold)).embedded,
        isFalse,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expectBookingsNavyHeader(tester);
      service.fail = true;
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 350));
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsOneWidget);
      service.fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Test Covered Court'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'embedded booking keeps the theme and bottom widget without another Scaffold',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BookingScaffold(
              embedded: true,
              title: 'Embedded',
              bottom: const Text('Existing bottom action'),
              child: const Text('Existing booking content'),
            ),
          ),
        ),
      );
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);
      expect(find.text('Existing bottom action'), findsOneWidget);
      expect(
        tester.getRect(find.text('Existing bottom action')).top,
        greaterThan(
          tester.getRect(find.text('Existing booking content')).bottom,
        ),
      );
      expect(
        Theme.of(
          tester.element(find.text('Existing booking content')),
        ).colorScheme.primary,
        bookingNavy,
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: BookingScaffold(
            title: 'Original booking',
            child: Text('Original content'),
          ),
        ),
      );
      expect(find.byType(AppBar), findsOneWidget);
      expect(find.text('Original booking'), findsOneWidget);
      expect(find.byType(HeaderProfileButton), findsNothing);
      await tester.pumpWidget(
        MaterialApp(
          home: FacilityBookingHistoryScreen(service: HistoryService()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('My Bookings'), findsOneWidget);
      expect(find.byType(HeaderProfileButton), findsNothing);
      expect(
        tester.widget<BookingScaffold>(find.byType(BookingScaffold)).embedded,
        isFalse,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'seller drawer opens both personal histories with their own drawers',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SellerDashboardPage(user: user, service: WorkspaceService()),
        ),
      );
      await tester.pumpAndSettle();
      for (final title in ['My Purchases', 'My Bookings']) {
        await menu(tester, title);
        if (title == 'My Purchases') {
          expectPurchasesNavyHeader(tester);
        } else {
          expectBookingsNavyHeader(tester);
        }
        expect(find.byType(HeaderBackButton), findsNothing);
        expect(find.byKey(const ValueKey('drawer-menu-button')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
        await tester.pumpAndSettle();
        expect(find.byType(CampusHubDrawer), findsOneWidget);
        await tester.tap(find.text('Dashboard'));
        await tester.pumpAndSettle();
        expect(find.byType(SellerDashboardPage), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    },
  );

  for (final (width, height, scale, dark) in [
    (375.0, 812.0, 1.0, false),
    (375.0, 812.0, 1.0, true),
    (280.0, 812.0, 2.0, false),
    (844.0, 390.0, 1.0, false),
  ]) {
    testWidgets(
      'drawer histories fit $width/$height at $scale text, dark=$dark',
      (tester) async {
        tester.view.physicalSize = Size(width, height);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await reviewFonts(tester);
        for (final (name, page) in [
          (
            'purchases',
            ProfileOrdersPage(fromDrawer: true, user: user, onSearch: () {}),
          ),
          (
            'bookings',
            FacilityBookingHistoryScreen(
              fromDrawer: true,
              user: user,
              onSearch: () {},
              service: HistoryService(),
            ),
          ),
        ]) {
          final capture = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(
                fontFamily: AppTypography.family,
                brightness: dark ? Brightness.dark : Brightness.light,
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: RepaintBoundary(key: capture, child: page),
            ),
          );
          await tester.pumpAndSettle();
          if (name == 'purchases') {
            expectPurchasesNavyHeader(tester);
          } else {
            expectBookingsNavyHeader(tester);
          }
          expect(find.byType(HeaderBackButton), findsOneWidget);
          expect(
            tester
                .getRect(find.byKey(const ValueKey('drawer-navy-header')))
                .bottom,
            greaterThanOrEqualTo(100),
          );
          expect(tester.takeException(), isNull);
          final directory = Platform.environment['DRAWER_HEADERS_REVIEW_DIR'];
          if (directory != null) {
            await tester.runAsync(() async {
              final boundary =
                  capture.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final rendered = await boundary.toImage(pixelRatio: 1.5);
              final bytes = await rendered.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final file = File('$directory/$name-$width-$scale-$dark.png');
              file.parent.createSync(recursive: true);
              file.writeAsBytesSync(bytes!.buffer.asUint8List());
              rendered.dispose();
            });
          }
          await tester.pumpWidget(const SizedBox.shrink());
        }
      },
    );
  }

  testWidgets(
    'showLeading controls the inner Back action without showing the header profile button',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              appBar: DrawerPageScaffold.appBar(
                context,
                user: user,
                showLeading: false,
                onProfile: () {},
              ),
              body: const SizedBox.shrink(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Back'), findsNothing);
      final noLeadingBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(noLeadingBar.automaticallyImplyLeading, isFalse);
      expect(noLeadingBar.titleSpacing, 0);
      expect(find.byTooltip('Open profile'), findsNothing);
      expect(find.byType(HeaderProfileButton), findsNothing);
      expect(find.byTooltip('Notifications'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              appBar: DrawerPageScaffold.appBar(
                context,
                user: user,
                onProfile: () {},
              ),
              body: const SizedBox.shrink(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Back'), findsOneWidget);
      final defaultBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(defaultBar.automaticallyImplyLeading, isFalse);
      expect(defaultBar.titleSpacing, 0);
    },
  );

  testWidgets(
    'My Purchases shows navy header, chips, empty state, and Browse Products action',
    (tester) async {
      var browsed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: ProfileOrdersPage(
            fromDrawer: true,
            user: user,
            drawer: const Drawer(child: Text('Drawer menu')),
            onBrowseProducts: () => browsed++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expectPurchasesNavyHeader(tester);
      expect(find.byKey(const ValueKey('drawer-menu-button')), findsOneWidget);
      for (final chip in [
        'All',
        'Pending',
        'Processing',
        'Ready',
        'Completed',
        'Cancelled',
      ]) {
        expect(find.text(chip), findsOneWidget);
      }
      expect(find.text('No Purchases Yet'), findsOneWidget);
      expect(find.text('Orders you place will show here.'), findsOneWidget);
      await tester.tap(find.text('Browse Products'));
      await tester.pump();
      expect(browsed, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'My Purchases loads GET /api/orders/, filters, cancels pending order, and opens Order Details',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'campushub_logged_user': jsonEncode({'id': user.id, 'email': user.email}),
        'campushub_chat_token': 'test-token',
      });
      var cancelledOrderId = 0;
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            MaterialApp(
              home: ProfileOrdersPage(
                fromDrawer: true,
                user: user,
                drawer: const Drawer(child: Text('Drawer menu')),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Pending Lab Gown'), findsOneWidget);
          expect(find.text('Size M'), findsOneWidget);
          expect(find.text('x2'), findsOneWidget);
          expect(find.text('Processing Polo'), findsOneWidget);
          expect(find.text('Ready Hoodie'), findsOneWidget);
          expect(find.text('Order Received'), findsOneWidget);
          expect(find.text('Customer Pickup'), findsNothing);
          expect(find.text('Bundle'), findsNothing);
          expect(find.text('Regular'), findsNothing);

          await tester.tap(
            find.byKey(const ValueKey('purchases-chip-completed')),
          );
          await tester.pumpAndSettle();
          expect(find.text('Completed Mug'), findsOneWidget);
          // Completed and not rated yet: Rate comes first.
          expect(find.text('Rate'), findsOneWidget);

          await tester.tap(
            find.byKey(const ValueKey('purchases-chip-processing')),
          );
          await tester.pumpAndSettle();
          expect(find.text('Pending Lab Gown'), findsNothing);
          expect(find.text('Processing Polo'), findsOneWidget);

          await tester.tap(
            find.byKey(const ValueKey('purchases-chip-ready_for_pickup')),
          );
          await tester.pumpAndSettle();
          expect(find.text('Ready Hoodie'), findsOneWidget);
          expect(find.text('Order Received'), findsOneWidget);

          await tester.tap(find.byKey(const ValueKey('purchases-chip-pending')));
          await tester.pumpAndSettle();
          expect(find.text('Pending Lab Gown'), findsOneWidget);
          await tester.tap(find.text('Cancel Order'));
          await tester.pumpAndSettle();
          expect(find.text('Cancel Order?'), findsOneWidget);
          await tester.tap(find.widgetWithText(FilledButton, 'Cancel Order'));
          await tester.pumpAndSettle();
          expect(cancelledOrderId, 101);
          expect(find.text('Order cancelled.'), findsOneWidget);
          expect(find.text('Pending Lab Gown'), findsNothing);

          await tester.tap(find.byKey(const ValueKey('purchases-chip-all')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('purchases-search-bar')));
          await tester.pumpAndSettle();
          expect(
            find.byType(ScopedSearchPage<Map<String, dynamic>>),
            findsOneWidget,
          );
          final purchaseSearchField = find.byKey(
            const ValueKey('purchases-search-field'),
          );
          expect(
            tester.widget<TextField>(purchaseSearchField).focusNode!.hasFocus,
            isTrue,
          );
          await tester.enterText(purchaseSearchField, 'Hoodie');
          await tester.pumpAndSettle();
          expect(find.text('Ready Hoodie'), findsOneWidget);
          expect(find.text('Processing Polo'), findsNothing);

          await tester.tap(find.text('Ready Hoodie'));
          await tester.pumpAndSettle();
          expect(find.byType(OrderDetailsPage), findsOneWidget);
          ScaffoldMessenger.of(
            tester.element(find.byType(OrderDetailsPage)),
          ).clearSnackBars();
          await tester.pumpAndSettle();
          expect(find.text('#202600000103'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('Buy Again'),
            200,
            scrollable: find.byType(Scrollable).last,
          );
          expect(find.text('Buy Again'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('Report a Problem'),
            200,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.ensureVisible(find.text('Report a Problem'));
          await tester.pumpAndSettle();
          expect(find.text('Report a Problem'), findsOneWidget);
          await tester.tap(find.text('Report a Problem'));
          await tester.pumpAndSettle();
          expect(find.byType(ProfileProblemPage), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
        () => MockClient((request) async {
          if (request.method == 'GET' &&
              request.url.path.endsWith('/api/orders/')) {
            return http.Response(
              jsonEncode({
                'orders': [
                  {
                    'id': 101,
                    'order_code': '202600000101',
                    'product_id': 11,
                    'product_name': 'Pending Lab Gown',
                    'option': 'Size M',
                    'quantity': 2,
                    'unit_price': '175.00',
                    'total_price': '350.00',
                    'seller_name': 'USTP Merch',
                    'status': 'pending',
                    'created_at': '2026-11-30T08:00:00Z',
                  },
                  {
                    'id': 102,
                    'order_code': '202600000102',
                    'product_id': 12,
                    'product_name': 'Processing Polo',
                    'quantity': 1,
                    'total_price': '450.00',
                    'seller_name': 'USTP Merch',
                    'status': 'processing',
                    'created_at': '2026-11-29T08:00:00Z',
                  },
                  {
                    'id': 103,
                    'order_code': '202600000103',
                    'product_id': 13,
                    'product_name': 'Ready Hoodie',
                    'quantity': 1,
                    'unit_price': '750.00',
                    'total_price': '750.00',
                    'seller_name': 'BSIT Org',
                    'fulfillment_method': 'pickup',
                    'fulfillment_label': 'Customer Pickup',
                    'payment_method_label': 'Cash on Pickup',
                    'payment_status': 'unpaid',
                    'pickup_location': 'BEU Counter',
                    'status': 'ready_for_pickup',
                    'created_at': '2026-11-28T08:00:00Z',
                  },
                  {
                    'id': 104,
                    'order_code': '202600000104',
                    'product_id': 14,
                    'product_name': 'Completed Mug',
                    'quantity': 1,
                    'total_price': '150.00',
                    'seller_name': 'BSIT Org',
                    'seller_ref': 'mobile:9',
                    'status': 'completed',
                    'created_at': '2026-11-27T08:00:00Z',
                  },
                ],
              }),
              200,
              headers: const {'content-type': 'application/json'},
            );
          }
          if (request.method == 'POST' &&
              request.url.path.endsWith('/api/orders/101/cancel/')) {
            cancelledOrderId = 101;
            return http.Response(
              jsonEncode({
                'message': 'Order cancelled.',
                'order': {
                  'id': 101,
                  'order_code': '202600000101',
                  'product_id': 11,
                  'product_name': 'Pending Lab Gown',
                  'option': 'Size M',
                  'quantity': 2,
                  'unit_price': '175.00',
                  'total_price': '350.00',
                  'seller_name': 'USTP Merch',
                  'status': 'cancelled',
                  'cancellation_reason': 'Cancelled by buyer.',
                  'cancelled_at': '2026-11-30T09:00:00Z',
                  'created_at': '2026-11-30T08:00:00Z',
                },
              }),
              200,
              headers: const {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 404);
        }),
      );
    },
  );

  testWidgets(
    'My Bookings shows navy header, tabs, empty state, Book a Facility, and tab empty state',
    (tester) async {
      var booked = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: FacilityBookingHistoryScreen(
            fromDrawer: true,
            user: user,
            service: HistoryService(),
            drawer: const Drawer(child: Text('Drawer menu')),
            onBookFacility: () => booked++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expectBookingsNavyHeader(tester);
      expect(find.byKey(const ValueKey('drawer-menu-button')), findsOneWidget);
      for (final tab in [
        'All',
        'Pending',
        'Approved',
        'Completed',
        'Rejected',
        'Cancelled',
      ]) {
        expect(find.text(tab), findsOneWidget);
      }
      expect(find.text('No Bookings Yet'), findsOneWidget);
      expect(
        find.text('Facility and service bookings will show here.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Book a Facility'));
      await tester.pump();
      expect(booked, 1);

      await tester.tap(find.byKey(const ValueKey('bookings-chip-pending')));
      await tester.pumpAndSettle();
      expect(find.text('No Pending Bookings'), findsOneWidget);
      expect(find.text('Nothing here right now.'), findsOneWidget);
      expect(find.text('Book a Facility'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'My Bookings filters by search/tab, styles status pills, cancels pending booking, and opens details',
    (tester) async {
      final service = HistoryService()
        ..rows = [
          {
            'id': 1,
            'status': 'pending',
            'can_cancel': true,
            'date': '2026-12-01',
            'start': '08:00',
            'end': '10:00',
            'facility': {'id': '1', 'name': 'Gym Covered Court'},
          },
          {
            'id': 2,
            'status': 'approved',
            'status_label': 'Approved',
            'payment_status': 'unpaid',
            'date': '2026-12-02',
            'created_at': '2026-11-29T08:00:00+08:00',
            'start': '13:00',
            'end': '15:00',
            'total_amount': '1200.00',
            'facility': {
              'id': '2',
              'name': 'Hostel Suite',
              'facility_type': 'hostel',
            },
          },
          {
            'id': 3,
            'status': 'completed',
            'date': '2026-11-20',
            'start': '09:00',
            'end': '11:00',
            'facility': {'id': '3', 'name': 'Food Analysis Lab'},
          },
          {
            'id': 4,
            'status': 'rejected',
            'date': '2026-11-18',
            'start': '10:00',
            'end': '12:00',
            'facility': {'id': '4', 'name': 'Training Kitchen'},
          },
        ];
      await tester.pumpWidget(
        MaterialApp(
          home: FacilityBookingHistoryScreen(
            fromDrawer: true,
            user: user,
            service: service,
            drawer: const Drawer(child: Text('Drawer menu')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      BoxDecoration pillDecor(String id) =>
          (tester
                      .widget<Container>(
                        find.byKey(ValueKey('booking-status-pill-$id')),
                      )
                      .decoration!
                  as BoxDecoration);
      TextStyle pillStyle(String id) => tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(ValueKey('booking-status-pill-$id')),
              matching: find.byType(Text),
            ),
          )
          .style!;

      expect(pillDecor('1').color, const Color(0xFFEEF0F8));
      expect(pillStyle('1').color, const Color(0xFF1A1851));
      expect(pillDecor('2').color, const Color(0xFFFFF4D6));
      expect(pillStyle('2').color, const Color(0xFF7A5200));
      expect(pillDecor('3').color, const Color(0xFFE1F5EE));
      expect(pillStyle('3').color, const Color(0xFF085041));

      await tester.tap(find.byKey(const ValueKey('bookings-chip-rejected')));
      await tester.pumpAndSettle();
      expect(find.text('Training Kitchen'), findsOneWidget);
      expect(pillDecor('4').color, const Color(0xFFEEF0F8));
      expect(pillStyle('4').color, const Color(0xFF17172A));

      await tester.tap(find.byKey(const ValueKey('bookings-chip-all')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('bookings-search-bar')));
      await tester.pumpAndSettle();
      expect(
        find.byType(ScopedSearchPage<Map<String, dynamic>>),
        findsOneWidget,
      );
      final bookingSearchField = find.byKey(
        const ValueKey('bookings-search-field'),
      );
      expect(
        tester.widget<TextField>(bookingSearchField).focusNode!.hasFocus,
        isTrue,
      );
      await tester.enterText(bookingSearchField, 'Gym');
      await tester.pumpAndSettle();
      expect(find.text('Gym Covered Court'), findsOneWidget);
      expect(find.text('Hostel Suite'), findsNothing);
      expect(find.text('Dec 1, 2026 · 8:00 AM - 10:00 AM'), findsOneWidget);

      await tester.tap(find.text('Cancel Booking'));
      await tester.pumpAndSettle();
      expect(find.text('Cancel Booking?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel Booking'));
      await tester.pumpAndSettle();
      expect(service.cancels, 1);

      await tester.enterText(bookingSearchField, '');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hostel Suite'));
      await tester.pumpAndSettle();
      expect(find.byType(FacilityBookingStatusScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'My Bookings collapses title row on scroll down and pins search',
    (tester) async {
      final service = HistoryService()
        ..rows = List<Map<String, dynamic>>.generate(
          10,
          (i) => {
            'id': i + 1,
            'status': 'pending',
            'can_cancel': true,
            'date': '2026-12-0${(i % 9) + 1}',
            'start': '08:00',
            'end': '10:00',
            'facility': {'id': '${i + 1}', 'name': 'Facility Room ${i + 1}'},
          },
        );
      await tester.pumpWidget(
        MaterialApp(
          home: FacilityBookingHistoryScreen(
            fromDrawer: true,
            user: user,
            service: service,
            drawer: const Drawer(child: Text('Drawer menu')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final appBar = tester.widget<SliverAppBar>(find.byType(SliverAppBar));
      expect(appBar.floating, isTrue);
      expect(appBar.snap, isTrue);
      expect(appBar.pinned, isFalse);
      expect(find.byType(RefreshIndicator), findsOneWidget);
      expect(find.text('My Bookings'), findsOneWidget);

      await tester.drag(
        find.byKey(const PageStorageKey('bookings-scroll')),
        const Offset(0, -320),
      );
      await tester.pumpAndSettle();
      expect(find.text('My Bookings'), findsNothing);
      expect(
        find.byKey(const ValueKey('bookings-search-bar')),
        findsOneWidget,
      );

      await tester.drag(
        find.byKey(const PageStorageKey('bookings-scroll')),
        const Offset(0, 120),
      );
      await tester.pumpAndSettle();
      expect(find.text('My Bookings'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
