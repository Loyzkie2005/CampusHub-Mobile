import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:campushub/module_app/screens/dashboard_screen.dart';
import 'package:campushub/module_app/screens/notification_inbox_page.dart';
import 'package:campushub/module_app/screens/profile_page.dart';
import 'package:campushub/module_app/widgets/home/home_preview_cards.dart';
import 'package:campushub/module_app/widgets/product_image.dart';
import 'package:campushub/module_app/widgets/navigation/seller_drawer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'home_test_fixtures.dart';

void main() {
  setUpAll(() async {
    await (FontLoader('SugarPie')
          ..addFont(rootBundle.load('assets/fonts/Sugar-Pie-W00-Regular.ttf')))
        .load();
  });
  for (final (width, scale) in [
    (320.0, 1.0),
    (360.0, 1.0),
    (375.0, 1.0),
    (390.0, 1.0),
    (320.0, 2.0),
    (844.0, 1.0),
  ]) {
    testWidgets('discovery header and production cards fit $width at $scale', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'campushub_logged_user': jsonEncode({
          'id': 1,
          'first_name': 'Lester',
          'full_name': 'Lester Bulay',
          'username': 'test-buyer',
        }),
      });
      final output = Platform.environment['DASHBOARD_REVIEW_DIR'];
      final font = Platform.environment['CHECKOUT_REVIEW_FONT'];
      if (output != null && font != null) {
        await tester.runAsync(() async {
          await (FontLoader('Roboto')..addFont(
                Future.value(
                  ByteData.sublistView(File(font).readAsBytesSync()),
                ),
              ))
              .load();
          await (FontLoader('Montserrat')..addFont(
                rootBundle.load(
                  'assets/fonts/Montserrat-VariableFont_wght.ttf',
                ),
              ))
              .load();
          await (FontLoader('Inter')..addFont(
                rootBundle.load('assets/fonts/inter/InterVariable.ttf'),
              ))
              .load();
          final poppins = FontLoader('Poppins');
          for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
            poppins.addFont(
              rootBundle.load('assets/fonts/poppins/Poppins-$weight.ttf'),
            );
          }
          await poppins.load();
          await (FontLoader('MaterialIcons')
                ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
              .load();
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
        });
      }
      final capture = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: RepaintBoundary(
            key: capture,
            child: DashboardScreen(
              serviceCatalog: HomeTestCatalog(),
              loadHomeProducts: homeProducts,
              loadHomeFacilities: homeFacilities,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Welcome Back,'), findsNothing);
      expect(find.byKey(const ValueKey('home-brand-wordmark')), findsOneWidget);
      expect(find.text('Welcome Back, Lester'), findsNothing);
      expect(find.byIcon(Iconsax.menu_1_copy), findsNothing);
      final header = find.byKey(const ValueKey('dashboard-brand-header'));
      expect(find.byKey(const ValueKey('home-brand-logo')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('dashboard-profile-name')),
        findsNothing,
      );
      // At 2x text, this header-only viewport leaves lazy cards below the fold.
      if (scale == 1) {
        final productCard = tester.widget<Container>(
          find
              .descendant(
                of: find.byType(MarketplacePreviewCard).first,
                matching: find.byType(Container),
              )
              .first,
        );
        expect((productCard.decoration! as BoxDecoration).color, Colors.white);
        final image = tester.widget<ProductImage>(
          find
              .descendant(
                of: find.byType(MarketplacePreviewCard).first,
                matching: find.byType(ProductImage),
              )
              .first,
        );
        expect(image.backgroundColor, HomeAppColors.bundleLight);
      }
      expect(find.byKey(const ValueKey('home-carousel')), findsNothing);
      expect(find.byTooltip('Search'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-search')), findsNothing);
      expect(find.byTooltip('Open menu'), findsOneWidget);
      expect(find.byTooltip('Messages'), findsNothing);
      expect(find.byTooltip('Notifications'), findsOneWidget);
      final notificationButton = find
          .ancestor(
            of: find.byTooltip('Notifications'),
            matching: find.byType(IconButton),
          )
          .first;
      final searchButton = find.byKey(const ValueKey('dashboard-search-bar'));
      expect(find.byTooltip('Open profile'), findsNothing);
      expect(
        tester.getRect(searchButton).top,
        greaterThanOrEqualTo(tester.getRect(notificationButton).bottom),
      );
      expect(find.text('Search CampusHub...'), findsOneWidget);
      expect(
        tester
            .widget<Container>(
              find.byKey(const ValueKey('dashboard-brand-header')),
            )
            .color,
        Colors.transparent,
      );
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
        Colors.white,
      );
      expect(
        find.byKey(const ValueKey('header-profile-outline')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('dashboard-profile-avatar')),
        findsNothing,
      );
      expect(find.byIcon(LucideIcons.shoppingCart), findsOneWidget);
      expect(
        find.byKey(const ValueKey('seller-header-gradient')),
        findsOneWidget,
      );
      final navyBlock = find.byKey(const ValueKey('seller-header-gradient'));
      final background =
          tester.widget<DecoratedBox>(navyBlock).decoration as BoxDecoration;
      expect(background.color, HomeAppColors.navy);
      expect(background.gradient, isNull);
      expect(background.boxShadow, const [
        BoxShadow(color: HomeAppColors.gold, offset: Offset(0, 4)),
      ]);
      expect(
        background.borderRadius,
        const BorderRadius.vertical(bottom: Radius.circular(18)),
      );
      expect(
        tester.getRect(navyBlock).top,
        closeTo(tester.getRect(header).bottom, 0.1),
      );
      expect(tester.getRect(navyBlock).left, 0);
      expect(tester.getRect(navyBlock).right, width);
      expect(
        tester.getRect(navyBlock).bottom,
        closeTo(tester.getRect(searchButton).bottom + 12, 0.1),
      );
      expect(tester.getRect(searchButton).left, 20);
      expect(tester.getRect(searchButton).right, width - 20);
      expect(find.bySemanticsLabel('Cart'), findsOneWidget);
      expect(
        tester.getSize(notificationButton).shortestSide,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester.getRect(notificationButton).right,
        lessThanOrEqualTo(width),
      );
      expect(find.text('Hot'), findsNothing);
      expect(find.text('New'), findsNothing);
      expect(tester.takeException(), isNull);
      if (output != null) {
        await tester.runAsync(() async {
          final boundary =
              capture.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          Directory(output).createSync(recursive: true);
          File(
            '$output/home-${width.toInt()}-$scale.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.drag(
        find.byKey(const PageStorageKey('home-scroll')),
        const Offset(0, -560),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(header, findsNothing);
      expect(searchButton, findsOneWidget);
      await tester.drag(
        find.byKey(const PageStorageKey('home-scroll')),
        const Offset(0, 140),
      );
      await tester.pumpAndSettle();
      expect(header, findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Test Laboratory'),
        220,
        scrollable: find
            .descendant(
              of: find.byKey(const PageStorageKey('home-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const PageStorageKey('home-scroll')),
        const Offset(0, 140),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();
      expect(find.byType(NotificationInboxPage), findsOneWidget);
      expect(tester.takeException(), isNull);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
      await tester.pumpAndSettle();
      expect(
        tester.state<ScaffoldState>(find.byType(Scaffold).first).isDrawerOpen,
        isTrue,
      );
      expect(find.byType(CampusHubDrawer), findsOneWidget);
      expect(find.byKey(const ValueKey('seller-menu-products')), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('navbar-item-4')));
      await tester.pumpAndSettle();
      expect(find.byType(ProfilePage), findsOneWidget);
      expect(
        tester.state<ScaffoldState>(find.byType(Scaffold).first).isDrawerOpen,
        isFalse,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
