import 'package:campushub/module_app/services/product_service.dart';
import 'package:campushub/module_app/widgets/home/home_preview_cards.dart';
import 'package:campushub/module_app/widgets/marketplace/marketplace_category_bar.dart';
import 'package:campushub/module_app/widgets/marketplace/marketplace_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final categories = [
  'All',
  ...ProductService.fallbackCategories.map((c) => c.name),
];

const filterKey = ValueKey('marketplace-category-filter');
const scrollKey = ValueKey('marketplace-category-scroll');

Future<void> pumpBar(
  WidgetTester tester, {
  Set<String> selected = const {},
  bool filterActive = false,
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
          child: MarketplaceCategoryBar(
            categories: categories,
            selected: selected,
            iconFor: (_) => Icons.category_outlined,
            onSelected: (_) {},
            filterActive: filterActive,
            onFilter: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Material pillMaterial(WidgetTester tester, Finder within) =>
    tester.widget<Material>(
      find.descendant(
        of: within,
        matching: find.byWidgetPredicate(
          (w) => w is Material && w.shape is StadiumBorder,
        ),
      ),
    );

InkWell pillInk(WidgetTester tester, Finder within) => tester.widget<InkWell>(
  find.descendant(of: within, matching: find.byType(InkWell)),
);

Finder chip(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(MarketplacePill));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/inter/InterVariable.ttf'))).load();
  });

  testWidgets('360px: chips fade before the Filter button, never overlap', (
    tester,
  ) async {
    await pumpBar(tester);
    final background = tester.widget<ColoredBox>(
      find
          .descendant(
            of: find.byType(MarketplaceCategoryBar),
            matching: find.byType(ColoredBox),
          )
          .first,
    );
    expect(background.color, HomeAppColors.white);
    final strip = tester.getRect(find.byType(MarketplaceEdgeFade));
    final button = tester.getRect(find.byKey(filterKey));
    expect(button.left - strip.right, 8);
    expect(button.right, 344);

    // Chips overflow, so the trailing visible chip sits under the right fade.
    final position = tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byKey(scrollKey),
            matching: find.byType(Scrollable),
          ),
        )
        .position;
    expect(position.maxScrollExtent, greaterThan(0));
    expect(
      tester
          .widget<MarketplaceEdgeFade>(find.byType(MarketplaceEdgeFade))
          .showStart,
      isFalse,
    );

    await tester.drag(find.byKey(scrollKey), const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<MarketplaceEdgeFade>(find.byType(MarketplaceEdgeFade))
          .showStart,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Filter button matches unselected chips; active matches '
      'selected chips', (tester) async {
    await pumpBar(tester);
    final chipMaterial = pillMaterial(tester, chip('Meals'));
    final buttonMaterial = pillMaterial(tester, find.byKey(filterKey));
    expect(buttonMaterial.color, HomeAppColors.white);
    expect(buttonMaterial.shape, chipMaterial.shape);
    expect(
      (buttonMaterial.shape! as StadiumBorder).side.color,
      const Color(0xFFE2E8F0),
    );
    expect(
      tester.getSize(find.byKey(filterKey)).height,
      tester.getSize(chip('Meals')).height,
    );
    expect(tester.getSize(chip('Meals')).height, 38);
    // Default Filter button: navy label; unselected chips: ink label.
    expect(
      tester.widget<Text>(find.text('Filter')).style!.color,
      HomeAppColors.navy,
    );
    expect(
      tester.widget<Text>(find.text('Meals')).style!.color,
      HomeAppColors.ink,
    );
    // Selected chip: navy, white bold text, gold icon.
    expect(pillMaterial(tester, chip('All')).color, HomeAppColors.navy);
    final allText = tester.widget<Text>(find.text('All')).style!;
    expect(allText.color, HomeAppColors.white);
    expect(allText.fontWeight, FontWeight.w700);
    expect(
      tester
          .widget<Icon>(
            find.descendant(of: chip('All'), matching: find.byType(Icon)),
          )
          .color,
      MarketplacePill.gold,
    );

    await pumpBar(tester, filterActive: true);
    final active = pillMaterial(tester, find.byKey(filterKey));
    final selected = pillMaterial(tester, chip('All'));
    expect(active.color, selected.color);
    expect(active.shape, selected.shape);
    expect(
      tester.widget<Text>(find.text('Filter')).style!.color,
      HomeAppColors.white,
    );
  });

  testWidgets('chips and Filter button share explicit navy tap tint', (
    tester,
  ) async {
    await pumpBar(tester);
    final chipInk = pillInk(tester, chip('Meals'));
    final buttonInk = pillInk(tester, find.byKey(filterKey));
    expect(chipInk.splashColor, HomeAppColors.navy.withValues(alpha: .10));
    expect(chipInk.highlightColor, HomeAppColors.navy.withValues(alpha: .06));
    expect(buttonInk.splashColor, chipInk.splashColor);
    expect(buttonInk.highlightColor, chipInk.highlightColor);
    final selectedInk = pillInk(tester, chip('All'));
    expect(selectedInk.splashColor, HomeAppColors.white.withValues(alpha: .16));
    // Every ripple in the row is set explicitly (never the theme's purple).
    for (final ink in tester.widgetList<InkWell>(
      find.descendant(
        of: find.byType(MarketplaceCategoryBar),
        matching: find.byType(InkWell),
      ),
    )) {
      expect(ink.splashColor, isNotNull);
      expect(ink.highlightColor, isNotNull);
    }
  });

  testWidgets('selecting an off-screen category scrolls it into view', (
    tester,
  ) async {
    await pumpBar(tester);
    final viewport = tester.getRect(find.byType(MarketplaceEdgeFade));
    expect(tester.getRect(chip('Others')).left, greaterThan(viewport.right));

    await pumpBar(tester, selected: {'others'});
    final others = tester.getRect(chip('Others'));
    expect(others.left, greaterThanOrEqualTo(viewport.left));
    expect(others.right, lessThanOrEqualTo(viewport.right));
  });
}
