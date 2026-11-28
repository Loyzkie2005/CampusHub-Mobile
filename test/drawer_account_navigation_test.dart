import 'dart:convert';

import 'package:campushub/module_app/controllers/chat_controller.dart';
import 'package:campushub/module_app/screens/dashboard_screen.dart';
import 'package:campushub/module_app/screens/help_support_page.dart';
import 'package:campushub/module_app/screens/profile_details_pages.dart';
import 'package:campushub/module_app/screens/facilities/facility_booking_history_screen.dart';
import 'package:campushub/module_app/screens/messages_screen.dart';
import 'package:campushub/module_app/screens/profile_page.dart';
import 'package:campushub/module_app/screens/seller_application_form.dart';
import 'package:campushub/module_app/screens/seller_application_page.dart';
import 'package:campushub/module_app/screens/seller_dashboard_page.dart';
import 'package:campushub/module_app/services/seller_application_service.dart';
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

  testWidgets('first Home visit shows menu hint only once after Got It', (
    tester,
  ) async {
    savedStudent();
    await studentHome(tester);
    expect(find.byKey(const ValueKey('drawer-menu-button')), findsOneWidget);
    expect(
      find.text('Tap here for your purchases, bookings, and shop.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Got It'));
    await tester.pumpAndSettle();
    expect(
      find.text('Tap here for your purchases, bookings, and shop.'),
      findsNothing,
    );
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('campushub_drawer_hint_seen_921'), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await studentHome(tester);
    expect(
      find.text('Tap here for your purchases, bookings, and shop.'),
      findsNothing,
    );
  });

  Future<void> openHeaderProfile(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
    await tester.pumpAndSettle();
    final header = find.descendant(
      of: find.byType(CampusHubDrawer),
      matching: find.byTooltip('Open Profile'),
    );
    await tester.ensureVisible(header);
    await tester.pumpAndSettle();
    await tester.tap(header);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'student Profile opens tab 4 without Settings drawer row, Account & Security remains in Profile',
    (tester) async {
      savedStudent();
      await studentHome(tester);
      await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsNothing);
      final header = find.descendant(
        of: find.byType(CampusHubDrawer),
        matching: find.byTooltip('Open Profile'),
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

  testWidgets(
    'drawer menu stays accessible in purchases, bookings and messages',
    (tester) async {
      savedStudent();
      await studentHome(tester);
      await select(tester, SellerDestination.purchases);
      expect(find.byType(ProfileOrdersPage), findsOneWidget);
      expect(find.byKey(const ValueKey('drawer-menu-button')), findsOneWidget);
      await select(tester, SellerDestination.bookings);
      expect(find.byType(FacilityBookingHistoryScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('drawer-menu-button')), findsOneWidget);
      await select(tester, SellerDestination.messages);
      expect(find.byType(MessagesPage), findsOneWidget);
      expect(find.byKey(const ValueKey('drawer-menu-button')), findsOneWidget);
      await select(tester, SellerDestination.home);
      expect(find.byType(DashboardScreen), findsOneWidget);
    },
  );

  testWidgets(
    'seller header opens Profile with Account & Security, no Settings row, and Help & Support opens FAQ',
    (tester) async {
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
      expect(find.text('Settings'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await select(tester, SellerDestination.help);
      expect(find.byType(HelpSupportPage), findsOneWidget);
      expect(find.text('Help & Support'), findsOneWidget);
      expect(find.text('Still need help?'), findsOneWidget);
    },
  );

  testWidgets(
    'Apply to Sell opens intro for none, form for pending/rejected, and Help opens HelpSupportPage',
    (tester) async {
      for (final (status, cardTitle, cardSubtitle, expectsIntro) in [
        ('none', 'Apply to Sell', 'Sell your products on campus', true),
        ('pending', 'Seller application', 'Waiting for admin review', false),
        (
          'rejected',
          'Apply to Sell',
          'Not approved yet. You can reapply.',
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
      await select(tester, SellerDestination.help);
      expect(find.byType(HelpSupportPage), findsOneWidget);
      expect(find.byType(ProfileFaqPage), findsOneWidget);
      expect(find.text('Help & Support'), findsOneWidget);
      expect(find.byType(ExpansionTile), findsNWidgets(7));
      expect(find.text('How do I pay for orders?'), findsOneWidget);
      expect(
        find.text("Pickup or campus meet-up \u2014 what's the difference?"),
        findsOneWidget,
      );
      await tester.tap(find.text('How do I pay for orders?'));
      await tester.pumpAndSettle();
      final answer = tester.widget<Text>(
        find.text(
          'All marketplace orders are paid in cash. You pay the seller when you pick up the item or at the campus meet-up spot. There is no online payment.',
        ),
      );
      expect(answer.style?.color, const Color(0xFF17172A));
      expect(find.textContaining('on delivery'), findsNothing);
      final tile = tester.widget<ExpansionTile>(
        find.byType(ExpansionTile).first,
      );
      expect(tile.iconColor, const Color(0xFF1A1851));
      expect(tile.collapsedIconColor, const Color(0xFF1A1851));
      expect(find.text('Still need help?'), findsOneWidget);
      expect(
        find.text(
          'Contact the USTP Oroquieta campus office responsible for your concern.',
        ),
        findsOneWidget,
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
      for (final key in [
        'seller-menu-overview',
        'seller-menu-products',
        'seller-menu-inventory',
        'seller-menu-orders',
        'seller-menu-bundles',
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
