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
import 'package:campushub/module_app/widgets/navigation/header_profile_button.dart';
import 'package:campushub/module_app/widgets/profile/profile_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'seller_home_layout_test.dart' show reviewFonts;
import 'seller_workspace_test.dart' show user, WorkspaceService, menu;

// In-memory test responses only; no production booking or order is created.
class HistoryService extends FacilityBookingService {
  int reads = 0;
  bool fail = false;
  List<Map<String, dynamic>> rows = [];
  @override
  Future<Map<String, dynamic>> request(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    expect(body, isNull);
    reads++;
    if (fail) throw const BookingException('History temporarily unavailable');
    return path == 'bookings/' ? {'bookings': rows} : {'booking': rows.single};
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
  expect(find.byType(HeaderProfileButton), findsOneWidget);
  expect(
    tester
        .widget<HeaderProfileButton>(find.byType(HeaderProfileButton))
        .outlinedAvatar,
    isTrue,
  );
  expect(find.byKey(const ValueKey('header-profile-outline')), findsOneWidget);
  final bar = tester.widget<AppBar>(find.byType(AppBar));
  expect(bar.backgroundColor, Colors.white);
  expect(bar.surfaceTintColor, Colors.white);
  expect(bar.elevation, 0);
  expect(bar.scrolledUnderElevation, 0);
  expect(bar.titleSpacing, 0);
  expect(bar.leading, isA<BackButton>());
  expect(find.byTooltip('Search'), findsOneWidget);
  expect(find.byTooltip('Notifications'), findsOneWidget);
  expect(
    tester.widget<Text>(find.text(title)).style,
    DrawerPageScaffold.titleStyle,
  );
  expect(
    tester.getRect(find.text(title)).top,
    greaterThan(tester.getRect(find.byType(AppBar)).bottom),
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'shared header preserves actions, title semantics and route Back',
    (tester) async {
      var profiles = 0, searches = 0, notifications = 0, extra = 0;
      await openPage(
        tester,
        DrawerPageScaffold(
          title: 'My Purchases',
          user: user,
          body: const Text('Saved content'),
          onProfile: () => profiles++,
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
      await tester.tap(find.byType(HeaderProfileButton));
      await tester.tap(find.byTooltip('Search'));
      await tester.tap(find.byTooltip('Notifications'));
      await tester.tap(find.byTooltip('Extra'));
      expect([profiles, searches, notifications, extra], [1, 1, 1, 1]);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Open history'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'purchases reuse saved content; Profile and missing-user entries retain My Orders',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'campushub_order_history': jsonEncode([
          {
            'product_name': 'Recorded test notebook',
            'quantity': 2,
            'total_price': '40.00',
            'option': 'Large',
          },
        ]),
      });
      await openPage(
        tester,
        ProfileOrdersPage(fromDrawer: true, user: user, onSearch: () {}),
      );
      expectDrawerHeader(tester, 'My Purchases');
      expect(
        tester
            .widget<ProfileDetailScaffold>(find.byType(ProfileDetailScaffold))
            .embedded,
        isTrue,
      );
      expect(find.text('Recorded test notebook'), findsOneWidget);
      expect(find.text('My Orders'), findsNothing);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      for (final page in [
        const ProfileOrdersPage(),
        const ProfileOrdersPage(fromDrawer: true),
      ]) {
        await tester.pumpWidget(MaterialApp(home: page));
        await tester.pumpAndSettle();
        expect(find.text('My Orders'), findsOneWidget);
        expect(find.byType(HeaderProfileButton), findsNothing);
        expect(
          tester
              .widget<ProfileDetailScaffold>(find.byType(ProfileDetailScaffold))
              .embedded,
          isFalse,
        );
        expect(find.text('Recorded test notebook'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      }
      expect(tester.takeException(), isNull);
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
      expectDrawerHeader(tester, 'My Bookings');
      expect(find.text('No booking requests yet.'), findsOneWidget);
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
      await tester.drag(find.byType(ListView), const Offset(0, 350));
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
      expectDrawerHeader(tester, 'My Bookings');
      service.fail = true;
      await tester.drag(find.byType(ListView), const Offset(0, 350));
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
    'seller drawer opens both personal histories through the shared header',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SellerDashboardPage(user: user, service: WorkspaceService()),
        ),
      );
      await tester.pumpAndSettle();
      final original = tester.state(find.byType(SellerDashboardPage));
      expect(
        tester
            .widget<HeaderProfileButton>(find.byType(HeaderProfileButton))
            .outlinedAvatar,
        isTrue,
      );
      for (final title in ['My Purchases', 'My Bookings']) {
        await menu(tester, title);
        expectDrawerHeader(tester, title);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(tester.state(find.byType(SellerDashboardPage)), same(original));
        expect(find.byTooltip('Open seller menu'), findsNothing);
        expect(
          find.byKey(const ValueKey('seller-header-profile-avatar')),
          findsOneWidget,
        );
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
          expectDrawerHeader(
            tester,
            name == 'purchases' ? 'My Purchases' : 'My Bookings',
          );
          expect(
            tester.getSize(find.byType(AppBar)).height,
            greaterThanOrEqualTo(scale == 2 ? 92 : 56),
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
    'appBar(showLeading: false) hides BackButton and passes profileActionLabel; default keeps BackButton',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              appBar: DrawerPageScaffold.appBar(
                context,
                user: user,
                showLeading: false,
                profileActionLabel: 'Open menu',
                onProfile: () {},
              ),
              body: const SizedBox.shrink(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BackButton), findsNothing);
      final noLeadingBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(noLeadingBar.automaticallyImplyLeading, isFalse);
      expect(noLeadingBar.titleSpacing, 14);
      expect(find.byTooltip('Open menu'), findsOneWidget);
      final semantics = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.byType(HeaderProfileButton)).label,
        contains('Open menu'),
      );
      semantics.dispose();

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
      expect(find.byType(BackButton), findsOneWidget);
      final defaultBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(defaultBar.automaticallyImplyLeading, isTrue);
      expect(defaultBar.titleSpacing, 0);
    },
  );
}
