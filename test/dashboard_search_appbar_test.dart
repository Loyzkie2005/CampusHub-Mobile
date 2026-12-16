import 'package:campushub/module_app/screens/dashboard_screen.dart';
import 'package:campushub/module_app/widgets/navigation/floating_bottom_navbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'home_test_fixtures.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('drawer keeps Home and dedicated search returns to Home', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          serviceCatalog: HomeTestCatalog(),
          loadHomeProducts: homeProducts,
          loadHomeFacilities: homeFacilities,
        ),
      ),
    );
    await tester.pumpAndSettle();
    // The nested banner may swipe; the outer bottom-navigation tabs may not.
    final tabs = find.byType(PageView).first;
    await tester.drag(tabs, const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FloatingBottomNavbar>(find.byType(FloatingBottomNavbar))
          .currentIndex,
      0,
    );
    expect(find.byTooltip('Search'), findsOneWidget);
    expect(find.byKey(const ValueKey('dashboard-search-bar')), findsOneWidget);
    expect(find.text('Search CampusHub...'), findsOneWidget);
    expect(find.bySemanticsLabel('Cart'), findsOneWidget);
    expect(find.byTooltip('Open profile'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('navbar-item-2')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FloatingBottomNavbar>(find.byType(FloatingBottomNavbar))
          .currentIndex,
      2,
    );
    await tester.drag(tabs, const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FloatingBottomNavbar>(find.byType(FloatingBottomNavbar))
          .currentIndex,
      2,
    );
    await tester.tap(find.byKey(const ValueKey('navbar-item-0')));
    await tester.pumpAndSettle();
    final search = find.byTooltip('Search');
    await tester.tap(search);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('catalog-search-input')),
      'Chocolate',
    );
    await tester.pumpAndSettle();
    expect(find.text('Test Chocolate'), findsOneWidget);
    expect(find.text('Test Notebook'), findsNothing);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(Drawer), matching: find.text('Home')),
      findsOneWidget,
    );
    for (final label in ['Marketplace', 'Facilities Booking', 'Services']) {
      expect(
        find.descendant(of: find.byType(Drawer), matching: find.text(label)),
        findsNothing,
      );
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    for (final item in {
      'Services': 2,
      'Facilities': 3,
      'Marketplace': 1,
      'Profile': 4,
      'Home': 0,
    }.entries) {
      await tester.tap(find.byKey(ValueKey('navbar-item-${item.value}')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FloatingBottomNavbar>(find.byType(FloatingBottomNavbar))
            .currentIndex,
        item.value,
      );
      if (item.value == 1) {
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Text &&
                RegExp(r'^\d+ items?$').hasMatch(widget.data ?? ''),
          ),
          findsNothing,
        );
      }
      await tester.drag(tabs, const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FloatingBottomNavbar>(find.byType(FloatingBottomNavbar))
            .currentIndex,
        item.value,
      );
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('header-profile-outline')),
        findsNothing,
      );
      expect(find.text('Search CampusHub...'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-brand-wordmark')), findsOneWidget);
      expect(find.byIcon(Iconsax.menu_1_copy), findsNothing);
      await tester.tap(find.byKey(const ValueKey('drawer-menu-button')));
      await tester.pumpAndSettle();
      expect(
        tester.state<ScaffoldState>(find.byType(Scaffold).first).isDrawerOpen,
        isTrue,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FloatingBottomNavbar>(find.byType(FloatingBottomNavbar))
            .currentIndex,
        item.value,
      );
      expect(
        find.byKey(const ValueKey('seller-header-gradient')),
        findsOneWidget,
      );
      final navyBlock = find.byKey(const ValueKey('seller-header-gradient'));
      final background =
          tester.widget<DecoratedBox>(navyBlock).decoration as BoxDecoration;
      expect(background.color, const Color(0xFF1A1851));
      expect(background.gradient, isNull);
      expect(
        tester.getRect(navyBlock).bottom,
        closeTo(
          tester
                  .getRect(find.byKey(const ValueKey('dashboard-search-bar')))
                  .bottom +
              12,
          0.1,
        ),
      );
      expect(
        tester.getRect(tabs).top,
        lessThan(tester.getRect(navyBlock).bottom),
      );
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
        Colors.white,
      );
      expect(find.bySemanticsLabel('Cart'), findsOneWidget);
      expect(
        tester
            .widget<Container>(
              find.byKey(const ValueKey('dashboard-brand-header')),
            )
            .color,
        Colors.transparent,
      );
    }
    expect(find.byTooltip('Search'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-search')), findsNothing);
    expect(find.text('Test Notebook'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('header search works before Home has been visited', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var productCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          initialTab: 2,
          serviceCatalog: HomeTestCatalog(),
          loadHomeProducts: () {
            productCalls++;
            return homeProducts();
          },
          loadHomeFacilities: homeFacilities,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(productCalls, 0);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    final input = find.byKey(const ValueKey('catalog-search-input'));
    expect(tester.widget<TextField>(input).focusNode!.hasFocus, isTrue);
    await tester.enterText(input, 'Chocolate');
    await tester.pumpAndSettle();
    expect(find.text('Test Chocolate'), findsOneWidget);
    expect(productCalls, 1);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FloatingBottomNavbar>(find.byType(FloatingBottomNavbar))
          .currentIndex,
      2,
    );
    expect(tester.takeException(), isNull);
  });
}
