import 'dart:convert';

import 'package:campushub/module_app/controllers/chat_controller.dart';
import 'package:campushub/module_app/screens/dashboard_screen.dart';
import 'package:campushub/module_app/screens/profile_details_pages.dart';
import 'package:campushub/module_app/screens/facilities/facility_booking_history_screen.dart';
import 'package:campushub/module_app/screens/messages_screen.dart';
import 'package:campushub/module_app/screens/profile_page.dart';
import 'package:campushub/module_app/screens/settings_page.dart';
import 'package:campushub/module_app/screens/seller_application_form.dart';
import 'package:campushub/module_app/screens/seller_application_page.dart';
import 'package:campushub/module_app/screens/seller_dashboard_page.dart';
import 'package:campushub/module_app/services/seller_application_service.dart';
import 'package:campushub/module_app/widgets/navigation/campushub_header.dart';
import 'package:campushub/module_app/widgets/navigation/floating_bottom_navbar.dart';
import 'package:campushub/module_app/widgets/navigation/seller_drawer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_fixtures.dart';
import 'seller_workspace_test.dart' show user, WorkspaceService;

class _StudentAccess extends SellerApplicationService {
  _StudentAccess({
    this.statusValue = 'none',
    this.approved = false,
    this.failOnce = false,
  });

  String statusValue;
  bool approved;
  bool failOnce;
  int statusCalls = 0;

  @override
  Future<Map<String, dynamic>> status([String? unused]) async {
    statusCalls++;
    if (failOnce && statusCalls == 1) {
      throw const SellerApplicationException('Temporary network failure');
    }
    return {
      'status': statusValue,
      'is_approved_seller': approved,
      'categories': ['Snacks'],
      'programs': [
        {'id': 1, 'code': 'BFPT', 'name': 'Food Processing'},
      ],
      'majors': <Map<String, dynamic>>[],
      'supporting_document_required': false,
      if (statusValue != 'none' && statusValue != 'approved')
        'seller_request': {
          'id': 4,
          'status': statusValue,
          'category': 'Snacks',
          'contact_number': '09171234567',
          'course_section': '4A',
          'message': 'Snacks',
          'rejection_reason': 'Incomplete details',
          'application_data': {
            'products_intended': 'Snacks',
            'confirmations': {
              'accuracy': true,
              'rules': true,
              'approval': true,
            },
          },
        },
    };
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void savedStudent() => SharedPreferences.setMockInitialValues({
    'campushub_logged_user': jsonEncode({
      'id': 921,
      'username': 'menu-test',
      'full_name': 'Menu Test Student',
      'first_name': 'Menu',
      'user_type': 'student',
      'profile_completed': true,
    }),
  });

  Future<void> studentHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          sellerService: _StudentAccess(),
          serviceCatalog: HomeTestCatalog(),
          loadHomeProducts: homeProducts,
          loadHomeFacilities: homeFacilities,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> select(
    WidgetTester tester,
    SellerDestination destination,
  ) async {
    await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
    await tester.pumpAndSettle();
    final drawer = find.byType(CampusHubDrawer);
    expect(drawer, findsOneWidget);
    final key = find.byKey(ValueKey('seller-menu-${destination.name}'));
    await tester.scrollUntilVisible(
      key,
      120,
      scrollable: find
          .descendant(of: drawer, matching: find.byType(Scrollable))
          .first,
    );
    await tester.ensureVisible(key);
    await tester.pumpAndSettle();
    await tester.tap(key);
    await tester.pumpAndSettle();
  }

  testWidgets('first Home visit does not show drawer menu hint overlay', (
    tester,
  ) async {
    savedStudent();
    await studentHome(tester);
    expect(find.byKey(const ValueKey('drawer-menu-button')), findsOneWidget);
    expect(
      find.text('Tap here for your purchases, bookings, and shop.'),
      findsNothing,
    );
    expect(find.text('Got It'), findsNothing);
  });

  Future<void> openHeaderProfile(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
    await tester.pumpAndSettle();
    final header = find.descendant(
      of: find.byType(CampusHubDrawer),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Tooltip && widget.message == 'Open Profile' ||
            widget.key == const ValueKey('regular-drawer-profile'),
      ),
    );
    await tester.ensureVisible(header);
    await tester.pumpAndSettle();
    await tester.tap(header);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'student Profile opens tab 4 and Account & Security remains in Profile',
    (tester) async {
      savedStudent();
      await studentHome(tester);
      await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
      await tester.pumpAndSettle();
      expect(find.text('Help & Support'), findsNothing);
      expect(find.text('Settings'), findsOneWidget);
      final header = find.descendant(
        of: find.byType(CampusHubDrawer),
        matching: find.byKey(const ValueKey('regular-drawer-profile')),
      );
      await tester.ensureVisible(header);
      await tester.pumpAndSettle();
      await tester.tap(header);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FloatingBottomNavbar>(find.byType(FloatingBottomNavbar))
            .currentIndex,
        4,
      );
      final profile = find.byType(ProfilePage);
      expect(profile, findsOneWidget);
      expect(find.text('Account & Security'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('navbar-item-0')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('dashboard-profile-avatar')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('navbar-item-4')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FloatingBottomNavbar>(find.byType(FloatingBottomNavbar))
            .currentIndex,
        4,
      );
      expect(
        tester.state<ScaffoldState>(find.byType(Scaffold).first).isDrawerOpen,
        isFalse,
      );
    },
  );

  testWidgets('drawer menu stays accessible in purchases, bookings and messages', (
    tester,
  ) async {
    savedStudent();
    await studentHome(tester);
    await select(tester, SellerDestination.purchases);
    expect(find.byType(ProfileOrdersPage), findsOneWidget);
    expect(find.byKey(const ValueKey('drawer-menu-button')), findsOneWidget);
    expect(find.byType(HeaderBackButton), findsNothing);
    final samePurchasesState = tester.state(find.byType(ProfileOrdersPage));
    await select(tester, SellerDestination.purchases);
    expect(
      tester.state(find.byType(ProfileOrdersPage)),
      same(samePurchasesState),
    );
    await select(tester, SellerDestination.bookings);
    expect(find.byType(FacilityBookingHistoryScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('drawer-menu-button')), findsOneWidget);
    expect(find.byType(HeaderBackButton), findsNothing);
    await select(tester, SellerDestination.messages);
    expect(find.byType(MessagesPage), findsOneWidget);
    expect(find.byKey(const ValueKey('drawer-menu-button')), findsOneWidget);
    expect(find.byType(HeaderBackButton), findsNothing);
    // pushReplacement kept Home directly underneath Messages so Android back returns to Home.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.byType(MessagesPage), findsNothing);
    expect(find.byType(ProfileOrdersPage), findsNothing);
    expect(find.byType(FacilityBookingHistoryScreen), findsNothing);

    // Re-open purchases via drawer and verify tapping Home pops back cleanly too.
    await select(tester, SellerDestination.purchases);
    expect(find.byType(ProfileOrdersPage), findsOneWidget);
    await select(tester, SellerDestination.home);
    expect(find.byType(DashboardScreen), findsOneWidget);
  });

  testWidgets('seller header opens Profile, Settings opens SettingsPage', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'campushub_logged_user': jsonEncode({
        'id': user.id,
        'username': 'test-seller',
        'full_name': user.fullName,
        'first_name': user.firstName,
        'user_type': 'student',
        'profile_completed': true,
      }),
    });
    await tester.pumpWidget(
      MaterialApp(
        home: SellerDashboardPage(user: user, service: WorkspaceService()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('drawer-menu-button')), findsOneWidget);
    await openHeaderProfile(tester);
    expect(find.byType(ProfilePage), findsOneWidget);
    expect(find.text('Account & Security'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
    await tester.pumpAndSettle();
    final drawer = find.byType(CampusHubDrawer);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('seller-menu-settings')),
      120,
      scrollable: find
          .descendant(of: drawer, matching: find.byType(Scrollable))
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Help & Support'), findsNothing);
    expect(find.text('Settings'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await select(tester, SellerDestination.settings);
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    for (final item in [
      'Account & Security',
      'App Settings',
      'Help & FAQ',
      'Report a Problem',
      'About CampusHub',
    ]) {
      expect(find.text(item), findsOneWidget);
    }
    await tester.tap(find.text('Account & Security'));
    await tester.pumpAndSettle();
    expect(find.byType(AccountSecurityPage), findsOneWidget);
  });

  testWidgets(
    'Apply to Sell opens intro for none, form for pending/rejected, and Settings opens Settings',
    (tester) async {
      for (final (status, cardTitle, cardSubtitle, expectsIntro) in [
        ('none', 'Apply to Sell', 'Start selling on campus', true),
        (
          'pending',
          'Application Pending',
          'View your application status',
          false,
        ),
        (
          'rejected',
          'Application Unsuccessful',
          'View details or reapply',
          false,
        ),
      ]) {
        savedStudent();
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            home: DashboardScreen(
              sellerService: _StudentAccess(statusValue: status),
              serviceCatalog: HomeTestCatalog(),
              loadHomeProducts: homeProducts,
              loadHomeFacilities: homeFacilities,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
        await tester.pumpAndSettle();
        final card = find.byKey(const ValueKey('drawer-apply-to-sell'));
        expect(card, findsOneWidget);
        expect(
          find.descendant(of: card, matching: find.text(cardTitle)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: card, matching: find.text(cardSubtitle)),
          findsOneWidget,
        );
        await tester.tap(card);
        await tester.pumpAndSettle();
        if (expectsIntro) {
          expect(find.byType(SellerApplicationPage), findsOneWidget);
        } else {
          expect(find.byType(SellerApplicationForm), findsOneWidget);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }

      savedStudent();
      await studentHome(tester);
      await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
      await tester.pumpAndSettle();
      final drawer = find.byType(CampusHubDrawer);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('seller-menu-settings')),
        120,
        scrollable: find
            .descendant(of: drawer, matching: find.byType(Scrollable))
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Help & Support'), findsNothing);
      expect(find.text('Settings'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await select(tester, SellerDestination.settings);
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Account & Security')).dy,
        lessThan(tester.getTopLeft(find.text('App Settings')).dy),
      );
      expect(
        tester.getTopLeft(find.text('App Settings')).dy,
        lessThan(tester.getTopLeft(find.text('Help & FAQ')).dy),
      );
      expect(
        tester.getTopLeft(find.text('Help & FAQ')).dy,
        lessThan(tester.getTopLeft(find.text('Report a Problem')).dy),
      );
      expect(
        tester.getTopLeft(find.text('Report a Problem')).dy,
        lessThan(tester.getTopLeft(find.text('About CampusHub')).dy),
      );
    },
  );

  testWidgets(
    'opening drawer retries seller status after startup failure and shows MY SHOP',
    (tester) async {
      savedStudent();
      final service = _StudentAccess(
        statusValue: 'approved',
        approved: true,
        failOnce: true,
      );
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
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
      expect(service.statusCalls, 1);

      await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
      await tester.pumpAndSettle();
      expect(service.statusCalls, 2);
      expect(find.text('MY SHOP'), findsOneWidget);
      expect(find.byKey(const ValueKey('drawer-apply-to-sell')), findsNothing);
      expect(find.byKey(const ValueKey('seller-menu-bundles')), findsNothing);
      for (final key in [
        'seller-menu-overview',
        'seller-menu-orders',
        'seller-menu-products',
        'seller-menu-inventory',
        'seller-menu-recommendations',
        'seller-menu-analytics',
      ]) {
        expect(find.byKey(ValueKey(key)), findsOneWidget);
      }
      final activeHome = find.byKey(const ValueKey('seller-menu-active-home'));
      expect(activeHome, findsOneWidget);
      expect(
        tester.widget<Material>(activeHome).color,
        const Color(0xFFEEF0F8),
      );
    },
  );

  testWidgets(
    'Home loads fresh avatar photo when cached user has empty photo URL and keeps cached user on failure',
    (tester) async {
      addTearDown(ChatController.instance.disconnect);
      SharedPreferences.setMockInitialValues({
        'campushub_logged_user': jsonEncode({
          'id': 921,
          'username': 'menu-test',
          'full_name': 'Lester Bulay',
          'first_name': 'Lester',
          'program': 'BFPT',
          'year_section': '4A',
          'user_type': 'student',
          'profile_completed': true,
        }),
        'campushub_chat_token': 'photo-test-token',
      });
      await http.runWithClient(
        () async {
          await studentHome(tester);
          await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
          await tester.pumpAndSettle();
          final avatar = tester.widget<CircleAvatar>(
            find.byKey(const ValueKey('seller-profile-avatar')),
          );
          expect(avatar.foregroundImage, isA<NetworkImage>());
          expect(
            (avatar.foregroundImage! as NetworkImage).url,
            contains('/media/avatars/lester.png'),
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 9));
          await ChatController.instance.disconnect();
        },
        () => MockClient((request) async {
          if (request.url.path == '/api/mobile/profile/photo/') {
            return http.Response(
              jsonEncode({
                'user': {
                  'id': 921,
                  'username': 'menu-test',
                  'full_name': 'Lester Bulay',
                  'first_name': 'Lester',
                  'program': 'BFPT',
                  'year_section': '4A',
                  'user_type': 'student',
                  'profile_completed': true,
                  'profile_photo_url': '/media/avatars/lester.png',
                },
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
      );

      // Failure keeps the cached user identity intact.
      SharedPreferences.setMockInitialValues({
        'campushub_logged_user': jsonEncode({
          'id': 921,
          'username': 'menu-test',
          'full_name': 'Lester Bulay',
          'first_name': 'Lester',
          'program': 'BFPT',
          'year_section': '4A',
          'user_type': 'student',
          'profile_completed': true,
        }),
        'campushub_chat_token': 'photo-test-token',
      });
      await http.runWithClient(
        () async {
          await studentHome(tester);
          await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
          await tester.pumpAndSettle();
          expect(find.text('Lester Bulay'), findsOneWidget);
          expect(find.text('BFPT 4A'), findsOneWidget);
          final avatar = tester.widget<CircleAvatar>(
            find.byKey(const ValueKey('seller-profile-avatar')),
          );
          expect(avatar.foregroundImage, isNull);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 9));
          await ChatController.instance.disconnect();
        },
        () => MockClient((request) async {
          if (request.url.path == '/api/mobile/profile/photo/') {
            return http.Response('{"error":"offline"}', 500);
          }
          return http.Response('{}', 200);
        }),
      );
    },
  );
}
