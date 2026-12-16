import 'dart:convert';

import 'package:campushub/module_app/routes/app_routes.dart';
import 'package:campushub/module_app/services/chat_service.dart';
import 'package:campushub/module_app/services/auth_service.dart';
import 'package:campushub/module_app/widgets/navigation/seller_drawer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final drawerUser = AuthUser.fromJson({
  'id': 71,
  'username': 'sidebar-test',
  'full_name': 'Test Student Seller',
  'program': 'BFPT',
  'year_section': '2-A',
  'email': 'student.seller@example.edu',
});

void main() {
  testWidgets(
    'Messages keeps its live unread badge inside Main for both roles',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'campushub_chat_token': 'drawer-badge-test',
      });
      final chat = ChatService.instance;
      await chat.disconnect();
      addTearDown(chat.disconnect);
      // No saved user: prepare the token without opening a websocket.
      expect(await chat.initialize(), isFalse);
      var unread = 3;
      await http.runWithClient(
        () async {
          for (final seller in [false, true]) {
            unread = 3;
            await chat.refreshConversations();
            await tester.pumpWidget(
              MaterialApp(
                home: Scaffold(
                  body: CampusHubDrawer(
                    user: drawerUser,
                    sellerApproved: seller,
                    onSelected: (_) {},
                  ),
                ),
              ),
            );
            final messages = find.byKey(const ValueKey('seller-menu-messages'));
            expect(
              find.descendant(
                of: find.byType(CampusHubDrawer),
                matching: messages,
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(of: messages, matching: find.text('3')),
              findsOneWidget,
            );
            unread = 105;
            await chat.refreshConversations();
            await tester.pump();
            expect(
              find.descendant(of: messages, matching: find.text('99+')),
              findsOneWidget,
            );
            unread = 0;
            await chat.refreshConversations();
            await tester.pump();
            expect(
              find.descendant(of: messages, matching: find.byType(Badge)),
              findsNothing,
            );
          }
        },
        () => MockClient((request) async {
          expect(request.url.path, '/conversations');
          return http.Response(
            jsonEncode({
              'conversations': [
                {'id': 1, 'unread_count': unread},
              ],
            }),
            200,
          );
        }),
      );
    },
  );

  for (final seller in [false, true]) {
    for (final (size, scale, dark) in [
      (const Size(375, 812), 1.0, false),
      (const Size(320, 640), 2.0, false),
      (const Size(844, 390), 2.0, true),
      (const Size(768, 1024), 1.3, true),
      (const Size(360, 640), 1.0, false),
      (const Size(430, 932), 1.3, false),
    ]) {
      testWidgets('role drawer seller=$seller fits $size/$scale dark=$dark', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        SellerDestination? selected;
        final destinations = [
          SellerDestination.home,
          SellerDestination.purchases,
          SellerDestination.bookings,
          SellerDestination.messages,
          if (seller) ...[
            SellerDestination.overview,
            SellerDestination.orders,
            SellerDestination.products,
            SellerDestination.inventory,
            SellerDestination.recommendations,
            SellerDestination.analytics,
          ],
          SellerDestination.settings,
        ];
        var profileOpens = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? ThemeData.dark() : ThemeData.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                disableAnimations: true,
              ),
              child: child!,
            ),
            home: StatefulBuilder(
              builder: (context, update) => Scaffold(
                body: CampusHubDrawer(
                  user: drawerUser,
                  sellerApproved: seller,
                  sellerStatus: seller ? 'approved' : 'none',
                  selected: selected,
                  onSelected: (value) => update(() => selected = value),
                  onProfile: () => profileOpens++,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Test Student Seller'), findsOneWidget);
        const academicLabel = 'BFPT 2-A';
        final profileTarget = seller
            ? find.byTooltip('Open Profile')
            : find.byKey(const ValueKey('regular-drawer-profile'));
        expect(find.text(academicLabel), findsOneWidget);
        expect(find.text('View Profile'), findsOneWidget);
        expect(find.byType(Divider), findsNothing);
        if (!seller) expect(find.byTooltip('Open Profile'), findsNothing);
        expect(find.text('Profile'), findsNothing);
        expect(find.text('student.seller@example.edu'), findsNothing);
        expect(find.text('Student Account'), findsNothing);
        expect(find.text('Seller Access'), findsNothing);
        expect(
          tester
              .widget<CampusHubDrawer>(find.byType(CampusHubDrawer))
              .destinations,
          destinations,
        );
        expect(find.text('Main'), findsNothing);
        expect(find.text('Account'), findsNothing);
        expect(find.text('MESSAGES'), findsNothing);
        expect(find.text('MENU'), findsOneWidget);
        expect(tester.widget<Text>(find.text('MENU')).style?.fontSize, 11);
        expect(
          tester.widget<Text>(find.text('MENU')).style?.letterSpacing,
          0.4,
        );
        for (final groupKey in [
          'seller-menu-group-MAIN',
          'seller-menu-group-MY SHOP',
          'seller-menu-group-ACCOUNT',
          'seller-menu-group-MORE',
          'seller-menu-group-MESSAGES',
        ]) {
          expect(find.byKey(ValueKey(groupKey)), findsNothing);
        }
        if (!seller) {
          expect(find.text('Dashboard'), findsNothing);
          expect(find.text('Seller Dashboard'), findsNothing);
          expect(find.text('MY SHOP'), findsNothing);
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('drawer-apply-to-sell')),
            100,
          );
          expect(
            find.byKey(const ValueKey('drawer-apply-to-sell')),
            findsOneWidget,
          );
          expect(find.text('Apply to Sell'), findsOneWidget);
          expect(find.text('Start selling on campus'), findsOneWidget);
        } else {
          await tester.scrollUntilVisible(find.text('MY SHOP'), 100);
          expect(find.text('MY SHOP'), findsOneWidget);
          await tester.scrollUntilVisible(find.text('Dashboard'), 100);
          expect(find.text('Dashboard'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('drawer-apply-to-sell')),
            findsNothing,
          );
        }
        final drawerBounds = tester.getRect(find.byType(Drawer));
        expect(find.text('Help & Support'), findsNothing);
        expect(find.text('Bundles'), findsNothing);
        expect(find.byKey(const ValueKey('seller-menu-bundles')), findsNothing);
        for (final label in ['ACCOUNT', 'Settings', 'Log Out']) {
          final target = find.text(label);
          if (label != 'Log Out') {
            await tester.scrollUntilVisible(target, 100);
          }
          expect(target, findsOneWidget);
        }
        expect(find.text('CampusHub v1.0 \u00b7 USTP Oroquieta'), findsNothing);
        expect(find.text('Approved seller'), findsNothing);
        expect(find.text('Account Settings'), findsNothing);
        // Return the scrollable menu to the top before checking the header.
        tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: find.byKey(const ValueKey('seller-navigation-list')),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        if (!seller) {
          expect(find.text('MY SHOP'), findsNothing);
          expect(
            find.byKey(const ValueKey('seller-menu-recommendations')),
            findsNothing,
          );
        }
        expect(
          tester
              .widget<CampusHubDrawer>(find.byType(CampusHubDrawer))
              .destinations
              .first,
          SellerDestination.home,
        );
        expect(find.text('Suggested Product Bundles'), findsNothing);
        expect(
          tester.widget<Drawer>(find.byType(Drawer)).backgroundColor,
          Colors.white,
        );
        expect(
          tester
              .widget<Text>(find.text('Test Student Seller'))
              .style
              ?.fontFamily,
          'Inter',
        );
        for (final (label, weight) in [
          ('Test Student Seller', FontWeight.w600),
          (academicLabel, FontWeight.w400),
          if (seller) ('MY SHOP', FontWeight.w600),
        ]) {
          await tester.scrollUntilVisible(find.text(label), 100);
          final style = tester.widget<Text>(find.text(label)).style!;
          expect(style.fontFamily, 'Inter');
          expect(style.fontWeight, weight);
          expect(style.fontVariations!.single.value, weight.value.toDouble());
        }
        await tester.scrollUntilVisible(profileTarget, -100);
        await tester.ensureVisible(profileTarget);
        await tester.pumpAndSettle();
        expect(find.byType(CircleAvatar), findsOneWidget);
        expect(
          find.descendant(
            of: profileTarget,
            matching: find.byIcon(LucideIcons.chevronRight),
          ),
          findsOneWidget,
        );
        final systemStyle = tester
            .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
              find
                  .descendant(
                    of: find.byType(CampusHubDrawer),
                    matching: find.byType(
                      AnnotatedRegion<SystemUiOverlayStyle>,
                    ),
                  )
                  .first,
            )
            .value;
        expect(systemStyle.statusBarIconBrightness, Brightness.dark);
        expect(systemStyle.systemNavigationBarColor, Colors.white);
        expect(systemStyle.systemNavigationBarIconBrightness, Brightness.dark);
        expect(
          tester.widget<Text>(find.text('Test Student Seller')).style!.color,
          const Color(0xFF1A1851),
        );

        final background = tester
            .widget<Drawer>(find.byType(Drawer))
            .backgroundColor!;
        final foreground = tester
            .widget<Text>(find.text(academicLabel))
            .style!
            .color!;
        final a = background.computeLuminance(),
            b = foreground.computeLuminance();
        expect(
          ((a > b ? a : b) + .05) / ((a > b ? b : a) + .05),
          greaterThanOrEqualTo(4.5),
        );
        await tester.ensureVisible(profileTarget);
        await tester.pumpAndSettle();
        await tester.tap(profileTarget);
        expect(profileOpens, 1);
        for (final destination in destinations) {
          final target = find.byKey(
            ValueKey('seller-menu-${destination.name}'),
          );
          await tester.scrollUntilVisible(target, 130);
          await Scrollable.ensureVisible(tester.element(target), alignment: .5);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
          expect(selected, destination);
          // Both roles use the same inset rounded row.
          final activeRow = find.byKey(
            ValueKey('seller-menu-active-${destination.name}'),
          );
          expect(activeRow, findsOneWidget);
          final activeMaterial = tester.widget<Material>(activeRow);
          expect(activeMaterial.color, const Color(0xFFEEF0F8));
          expect(activeMaterial.borderRadius, BorderRadius.circular(8));
          final activeBounds = tester.getRect(activeRow);
          expect(activeBounds.left, closeTo(drawerBounds.left + 10, 0.1));
          expect(activeBounds.right, closeTo(drawerBounds.right - 10, 0.1));
          expect(
            find.byWidgetPredicate(
              (widget) =>
                  widget is Positioned &&
                  (widget.key?.toString().contains('seller-menu-indicator') ??
                      false),
            ),
            findsNothing,
          );
          final menuStyle = tester
              .widget<Text>(find.text(destination.label))
              .style!;
          expect(menuStyle.color, const Color(0xFF1A1851));
          expect(menuStyle.fontWeight, FontWeight.w600);
          expect(menuStyle.fontVariations!.single.value, 600);
          expect(menuStyle.fontSize, 14);
          expect(
            tester.widget<Text>(find.text(destination.label)).style?.fontFamily,
            'Inter',
          );
          expect(
            find.descendant(
              of: target,
              matching: find.byIcon(LucideIcons.chevronRight),
            ),
            findsNothing,
          );
          expect(tester.takeException(), isNull);
        }
        if (!seller) {
          for (final restricted in CampusHubDrawer.sellerDestinations) {
            expect(
              find.byKey(ValueKey('seller-menu-${restricted.name}')),
              findsNothing,
            );
          }
        }
        final logoutButton = find.byKey(
          const ValueKey('campushub-drawer-logout'),
        );

        expect(find.text('Log Out'), findsOneWidget);
        expect(tester.widget<Text>(find.text('Log Out')).style?.fontSize, 14);
        expect(
          tester.widget<Text>(find.text('Log Out')).style?.color,
          const Color(0xFFB42318),
        );
        {
          final footerBounds = tester.getRect(logoutButton);
          final scrollable = tester.state<ScrollableState>(
            find
                .descendant(
                  of: find.byKey(const ValueKey('seller-navigation-list')),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
          await tester.pumpAndSettle();
          expect(tester.getRect(logoutButton), footerBounds);
        }
        expect(
          find.descendant(
            of: logoutButton,
            matching: find.byIcon(LucideIcons.chevronRight),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: logoutButton,
            matching: find.byIcon(Iconsax.arrow_right_3_copy),
          ),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
    'missing academic fields use real username without fake identity or email',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CampusHubDrawer(
              user: AuthUser.fromJson({
                'id': 1,
                'username': 'existing-user',
                'email': 'private@example.test',
              }),
              sellerApproved: false,
              onSelected: (_) {},
            ),
          ),
        ),
      );
      expect(find.text('existing-user'), findsOneWidget);
      expect(find.textContaining('Year / Section'), findsNothing);
      expect(find.textContaining('private@example.test'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets('Logout dialog stays white with navy actions in $brightness', (
      tester,
    ) async {
      const navy = Color(0xFF1A1851);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            brightness: brightness,
            colorSchemeSeed: brightness == Brightness.dark
                ? const Color(0xFFFCB315)
                : navy,
          ),
          home: Scaffold(
            body: CampusHubDrawer(
              user: drawerUser,
              sellerApproved: true,
              onSelected: (_) {},
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('campushub-drawer-logout')));
      await tester.pumpAndSettle();

      Material surface(Finder parent) => tester.widget<Material>(
        find.descendant(of: parent, matching: find.byType(Material)).first,
      );
      final dialog = surface(find.byType(AlertDialog));
      expect(dialog.color, Colors.white);
      expect(dialog.surfaceTintColor, Colors.transparent);
      final confirm = find.widgetWithText(FilledButton, 'Log Out');
      expect(surface(confirm).color, navy);
      final label = find.descendant(
        of: confirm,
        matching: find.text('Log Out'),
      );
      expect(
        DefaultTextStyle.of(tester.element(label)).style.color,
        Colors.white,
      );
      final cancel = find.text('Cancel');
      expect(DefaultTextStyle.of(tester.element(cancel)).style.color, navy);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });
  }

  testWidgets(
    'Logout confirmation preserves session on cancel and clears it on confirm',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'campushub_logged_user': '{"id":71}',
        'campushub_chat_token': 'test-only',
        'campushub_remember_me': true,
      });
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        MaterialApp(
          routes: {
            AppRoutes.login: (_) =>
                const Scaffold(body: Text('Existing login route')),
          },
          home: Scaffold(
            drawer: CampusHubDrawer(
              user: drawerUser,
              sellerApproved: false,
              onSelected: (_) {},
            ),
            body: const Text('Home'),
          ),
        ),
      );
      tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
      await tester.pumpAndSettle();
      final logoutFinder = find.byKey(
        const ValueKey('campushub-drawer-logout'),
      );
      await tester.scrollUntilVisible(logoutFinder, 100);
      await tester.tap(logoutFinder);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(prefs.containsKey('campushub_logged_user'), isTrue);
      await tester.tap(logoutFinder);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Log Out'));
      await tester.pumpAndSettle();
      expect(find.text('Existing login route'), findsOneWidget);
      expect(prefs.containsKey('campushub_logged_user'), isFalse);
      expect(prefs.containsKey('campushub_chat_token'), isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Apply to Sell card renders pending and rejected copy and triggers callback',
    (tester) async {
      final lester = AuthUser.fromJson({
        'id': 88,
        'username': 'lester',
        'full_name': 'Lester Bulay',
        'program': 'BFPT',
        'year_section': '4A',
      });
      for (final (status, title, subtitle) in [
        ('none', 'Apply to Sell', 'Start selling on campus'),
        ('pending', 'Application Pending', 'View your application status'),
        ('rejected', 'Application Unsuccessful', 'View details or reapply'),
        (
          'needs_revision',
          'Application Needs Revision',
          'Review the requested changes',
        ),
        (
          'suspended',
          'Seller Access Suspended',
          'View your seller access details',
        ),
        ('surrendered', 'Apply to Sell Again', 'Reapply to sell on campus'),
        ('approved', 'Seller Application', 'View your seller access details'),
      ]) {
        SellerDestination? tapped;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CampusHubDrawer(
                user: lester,
                sellerApproved: false,
                sellerStatus: status,
                onSelected: (value) => tapped = value,
              ),
            ),
          ),
        );
        expect(find.text('Lester Bulay'), findsOneWidget);
        expect(find.text('BFPT 4A'), findsOneWidget);
        final card = find.byKey(const ValueKey('drawer-apply-to-sell'));
        expect(card, findsOneWidget);
        expect(find.text('MY SHOP'), findsNothing);
        expect(
          find.descendant(of: card, matching: find.text(title)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: card, matching: find.text(subtitle)),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: card,
            matching: find.byIcon(LucideIcons.chevronRight),
          ),
          findsOneWidget,
        );
        final material = tester.widget<Material>(
          find.ancestor(of: card, matching: find.byType(Material)).first,
        );
        expect(material.color, switch (status) {
          'rejected' || 'suspended' => const Color(0xFFFDECEC),
          'pending' || 'needs_revision' => const Color(0xFFFEF3D6),
          _ => const Color(0xFFEEF0F8),
        });
        await tester.tap(card);
        expect(tapped, SellerDestination.applyToSell);
      }
    },
  );

  testWidgets('MY SHOP Orders hides zero and shows live pending count', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CampusHubDrawer(
            user: null,
            sellerApproved: true,
            onSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('seller-menu-orders')),
      100,
    );
    final ordersBadge = find.byKey(const ValueKey('seller-menu-orders-badge'));
    expect(ordersBadge, findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CampusHubDrawer(
            user: null,
            sellerApproved: true,
            pendingOrders: 4,
            onSelected: (_) {},
          ),
        ),
      ),
    );
    expect(
      find.descendant(of: ordersBadge, matching: find.text('4')),
      findsOneWidget,
    );
  });
}
