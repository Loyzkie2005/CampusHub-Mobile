import 'package:campushub/module_app/models/product_item.dart';
import 'package:campushub/module_app/services/product_service.dart';
import 'package:campushub/module_app/widgets/home/home_preview_cards.dart';
import 'package:campushub/module_app/widgets/marketplace/marketplace_filter_sheet.dart';
import 'package:campushub/module_app/widgets/marketplace/marketplace_filter_state.dart';
import 'package:campushub/module_app/widgets/marketplace/marketplace_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

ProductItem item(
  int id,
  String category,
  String price, {
  int stock = 10,
  int soldCount = 0,
  String? sellerRef = 'mobile:99',
  DateTime? submittedAt,
}) => ProductItem(
  'Item $id',
  price,
  Icons.shopping_bag_outlined,
  Colors.white,
  id: id,
  category: category,
  stock: stock,
  soldCount: soldCount,
  sellerRef: sellerRef,
  submittedAt: submittedAt,
);

final categories = [
  'All',
  ...ProductService.fallbackCategories.map((c) => c.name),
];

/// Hosts a button that opens the sheet and records the applied result.
class _Host extends StatefulWidget {
  const _Host(this.initial);
  final MarketplaceFilterState initial;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late MarketplaceFilterState state = widget.initial;
  int applyCount = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: MarketplaceFilterButton(
        key: const ValueKey('open'),
        active: !state.isDefault,
        onPressed: () async {
          final result = await showMarketplaceFilterSheet(
            context,
            initial: state,
            categories: categories,
          );
          if (result != null) {
            setState(() {
              state = result;
              applyCount++;
            });
          }
        },
      ),
    ),
  );
}

Future<_HostState> _openSheet(
  WidgetTester tester, [
  MarketplaceFilterState initial = MarketplaceFilterState.defaults,
]) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: _Host(initial)));
  await tester.tap(find.byKey(const ValueKey('open')));
  await tester.pumpAndSettle();
  return tester.state<_HostState>(find.byType(_Host));
}

Finder chip(String label) => find.widgetWithText(MarketplacePill, label);

void _noop() {}

Material pillMaterial(WidgetTester tester, Finder within) =>
    tester.widget<Material>(
      find.descendant(
        of: within,
        matching: find.byWidgetPredicate(
          (w) => w is Material && w.shape is StadiumBorder,
        ),
      ),
    );

Color buttonFill(WidgetTester tester) =>
    pillMaterial(tester, find.byKey(const ValueKey('open'))).color!;

Color iconColor(WidgetTester tester, Finder within) => tester
    .widget<Icon>(find.descendant(of: within, matching: find.byType(Icon)))
    .color!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/inter/InterVariable.ttf'))).load();
  });

  group('MarketplaceFilterState.apply', () {
    final products = [
      item(1, 'Snacks', 'â‚±30.00'),
      item(2, 'Desserts', 'â‚±15.00'),
      item(3, 'Meals', 'â‚±10.00'),
      item(4, 'Snacks', 'â‚±20.00'),
      item(5, 'Desserts', 'â‚±25.00', stock: 0),
      item(6, 'Snacks', 'â‚±5.00', sellerRef: 'mobile:7'),
    ];

    test('Snacks + Desserts, Price: Low to High', () {
      final state = MarketplaceFilterState.defaults
          .toggleCategory('Snacks')
          .toggleCategory('Desserts')
          .copyWith(sort: MarketplaceSort.priceLowToHigh);
      final result = state.apply(products, viewerRef: 'mobile:7');
      // Meals excluded, out-of-stock #5 excluded; own #6 shown by default.
      expect(result.map((p) => p.id), [6, 2, 4, 1]);
    });

    test('toggles off show stock-out and own products; price bounds apply', () {
      final state = MarketplaceFilterState(
        categories: const {'Snacks', 'Desserts'},
        sort: MarketplaceSort.priceHighToLow,
        minPrice: 5,
        maxPrice: 25,
        inStockOnly: false,
        hideOwnProducts: false,
      );
      expect(state.apply(products, viewerRef: 'mobile:7').map((p) => p.id), [
        5,
        4,
        2,
        6,
      ]);
    });

    test(
      'default Most Popular ranks paid units first, then newest, ignoring category preference',
      () {
        final state = MarketplaceFilterState.defaults;
        expect(state.sort, MarketplaceSort.popular);
        final items = [
          item(
            1,
            'Meals',
            '10',
            soldCount: 1,
            submittedAt: DateTime(2026, 12, 1),
          ),
          item(
            2,
            'Snacks',
            '10',
            soldCount: 5,
            submittedAt: DateTime(2026, 11, 1),
          ),
          item(
            3,
            'Meals',
            '10',
            soldCount: 5,
            submittedAt: DateTime(2026, 11, 2),
          ),
          item(4, 'Meals', '10', soldCount: 99, stock: 0),
        ];
        expect(
          state.apply(items, preferredCategories: ['Meals']).map((p) => p.id),
          [3, 2, 1],
        );
      },
    );

    test('newest sorts by submittedAt descending', () {
      final state = MarketplaceFilterState.defaults.copyWith(
        sort: MarketplaceSort.newest,
      );
      final dated = [
        item(1, 'Meals', 'â‚±1', submittedAt: DateTime(2026, 1, 1)),
        item(2, 'Meals', 'â‚±1', submittedAt: DateTime(2026, 3, 1)),
        item(3, 'Meals', 'â‚±1'),
      ];
      expect(state.apply(dated).map((p) => p.id), [2, 1, 3]);
    });

    test('"All" clears other categories; last removal returns to All', () {
      final picked = MarketplaceFilterState.defaults.toggleCategory('Snacks');
      expect(picked.isDefault, isFalse);
      expect(picked.toggleCategory('All').isDefault, isTrue);
      expect(picked.toggleCategory('Snacks').isDefault, isTrue);
    });

    test('chip row: tap selects one, tapping it again returns to All', () {
      const all = MarketplaceFilterState.defaults;
      final snacks = all.selectOrClearCategory('Snacks');
      expect(snacks.categories, {'Snacks'});
      expect(snacks.selectOrClearCategory('Snacks').isAllCategories, isTrue);
      expect(snacks.selectOrClearCategory('snacks').isAllCategories, isTrue);
      expect(snacks.selectOrClearCategory('All').isAllCategories, isTrue);
      expect(snacks.selectOrClearCategory('Desserts').categories, {'Desserts'});
      // Snacks + Desserts from the sheet: tapping Snacks keeps only Snacks.
      final both = all.toggleCategory('Snacks').toggleCategory('Desserts');
      expect(both.selectOrClearCategory('Snacks').categories, {'Snacks'});
      // Sort and price filters survive a chip tap.
      final sorted = snacks.copyWith(sort: MarketplaceSort.priceLowToHigh);
      expect(
        sorted.selectOrClearCategory('Snacks').sort,
        MarketplaceSort.priceLowToHigh,
      );
    });

    test(
      'preferredCategories place matching products first in newest sort while keeping price sort pure',
      () {
        final dated = [
          item(
            1,
            'School Supplies',
            '₱10.00',
            submittedAt: DateTime(2026, 11, 5),
          ),
          item(2, 'Meals', '₱80.00', submittedAt: DateTime(2026, 11, 1)),
          item(3, 'Beverages', '₱30.00', submittedAt: DateTime(2026, 11, 4)),
          item(4, 'Others', '₱50.00', submittedAt: DateTime(2026, 11, 6)),
        ];
        final newestWithPrefs = MarketplaceFilterState.defaults
            .copyWith(sort: MarketplaceSort.newest)
            .apply(dated, preferredCategories: const ['Meals', 'Beverages']);
        expect(newestWithPrefs.map((e) => e.id).toList(), [3, 2, 4, 1]);

        final priceSorted = MarketplaceFilterState.defaults
            .copyWith(sort: MarketplaceSort.priceLowToHigh)
            .apply(dated, preferredCategories: const ['Meals', 'Beverages']);
        expect(priceSorted.map((e) => e.id).toList(), [1, 3, 4, 2]);
      },
    );
  });

  testWidgets(
    '360x640: Apply Filters stays pinned while only the body scrolls',
    (tester) async {
      await _openSheet(tester);
      final applyFinder = find.byKey(
        const ValueKey('marketplace-filter-apply'),
      );
      final apply = tester.getRect(applyFinder);
      expect(apply.bottom, lessThanOrEqualTo(640));
      expect(apply.height, 52);
      expect(tester.getRect(find.text('Filters')).top, greaterThanOrEqualTo(0));
      for (final label in categories) {
        expect(chip(label), findsOneWidget);
      }
      // Apply Filters is outside the scrolling body.
      final body = find.byKey(const ValueKey('marketplace-filter-body'));
      expect(find.descendant(of: body, matching: applyFinder), findsNothing);
      // Scroll the body to its end: Apply Filters does not move.
      await tester.drag(body, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(tester.getRect(applyFinder), apply);
      expect(
        tester
            .getRect(find.byKey(const ValueKey('marketplace-filter-hide-own')))
            .bottom,
        lessThanOrEqualTo(apply.top),
      );
      final sheetTop = tester.getRect(find.byType(BottomSheet)).top;
      debugPrint('Filter sheet height at 360x640: ${640 - sheetTop}');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('sheet chips are 40px with 14px text; row chips keep defaults', (
    tester,
  ) async {
    await _openSheet(tester);
    final sheetChip = chip('Snacks');
    expect(tester.getSize(sheetChip).height, 40);
    expect(
      tester
          .widget<Text>(
            find.descendant(of: sheetChip, matching: find.text('Snacks')),
          )
          .style!
          .fontSize,
      14,
    );
    // Default pill (used by the row chips above the grid) is unchanged.
    const rowPill = MarketplacePill(label: 'x', selected: true, onTap: _noop);
    expect(rowPill.height, 38);
    expect(rowPill.fontSize, 12);
    expect(rowPill.checkSize, 14);
  });

  testWidgets('gold only on selected chip checks and switch knobs', (
    tester,
  ) async {
    await _openSheet(tester);
    await tester.tap(chip('Snacks'));
    await tester.pumpAndSettle();
    const gold = MarketplacePill.gold;
    final sheet = find.byType(BottomSheet);
    for (final text in tester.widgetList<Text>(
      find.descendant(of: sheet, matching: find.byType(Text)),
    )) {
      expect(text.style?.color, isNot(gold), reason: text.data);
      expect(text.style?.decorationColor, isNot(gold), reason: text.data);
    }
    final goldIcons = tester
        .widgetList<Icon>(
          find.descendant(of: sheet, matching: find.byType(Icon)),
        )
        .where((icon) => icon.color == gold);
    // Two selected chips: Snacks and the default "Most Popular" sort.
    expect(goldIcons.map((icon) => icon.icon), [
      Icons.check_rounded,
      Icons.check_rounded,
    ]);
    expect(goldIcons.every((icon) => icon.size == 15), isTrue);
    for (final control in tester.widgetList<Switch>(
      find.descendant(of: sheet, matching: find.byType(Switch)),
    )) {
      expect(control.activeThumbColor, gold);
      expect(control.activeTrackColor, HomeAppColors.navy);
      expect(control.inactiveTrackColor, HomeAppColors.border);
      expect(control.inactiveThumbColor, HomeAppColors.white);
    }
  });

  testWidgets('no close x; outside tap, back and drag close without applying', (
    tester,
  ) async {
    final host = await _openSheet(tester);
    expect(find.byTooltip('Close'), findsNothing);
    expect(find.byIcon(Icons.close_rounded), findsNothing);
    await tester.tap(chip('Snacks'));
    // Outside tap (the dimmed area above the sheet).
    await tester.tapAt(const Offset(180, 10));
    await tester.pumpAndSettle();
    expect(find.text('Apply Filters'), findsNothing);
    // Android back.
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Apply Filters'), findsNothing);
    // Drag down on the header.
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
    await tester.drag(find.text('Filters'), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(find.text('Apply Filters'), findsNothing);
    expect(host.applyCount, 0);
    expect(host.state.isDefault, isTrue);
  });

  testWidgets('chip taps keep the sheet open; Apply applies and closes', (
    tester,
  ) async {
    final host = await _openSheet(tester);
    await tester.tap(chip('Snacks'));
    await tester.tap(chip('Desserts'));
    await tester.ensureVisible(chip('Price: Low to High'));
    await tester.pumpAndSettle();
    await tester.tap(chip('Price: Low to High'));
    await tester.pumpAndSettle();
    expect(find.text('Apply Filters'), findsOneWidget);
    expect(host.applyCount, 0);

    await tester.tap(find.text('Apply Filters'));
    await tester.pumpAndSettle();
    expect(find.text('Apply Filters'), findsNothing);
    expect(host.state.categories, {'Snacks', 'Desserts'});
    expect(host.state.sort, MarketplaceSort.priceLowToHigh);
  });

  testWidgets('filter button is navy only when filters differ; Reset', (
    tester,
  ) async {
    final host = await _openSheet(tester);
    final reset = find.byKey(const ValueKey('marketplace-filter-reset'));
    expect(reset, findsNothing);
    await tester.ensureVisible(
      find.byKey(const ValueKey('marketplace-filter-hide-own')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('marketplace-filter-hide-own')));
    await tester.pump();
    expect(reset, findsOneWidget);
    // Top right, beside the "Filters" title, with no underline.
    expect(
      tester.getCenter(reset).dy,
      closeTo(tester.getCenter(find.text('Filters')).dy, 1),
    );
    expect(tester.getTopRight(reset).dx, greaterThan(300));
    final resetStyle = tester
        .widget<TextButton>(reset)
        .style!
        .textStyle!
        .resolve({})!;
    expect(resetStyle.decoration, isNot(TextDecoration.underline));
    expect(resetStyle.fontSize, 14);
    await tester.tap(find.text('Apply Filters'));
    await tester.pumpAndSettle();
    expect(host.state.hideOwnProducts, isTrue);
    expect(buttonFill(tester), HomeAppColors.navy);
    expect(
      iconColor(tester, find.byKey(const ValueKey('open'))),
      const Color(0xFFFCB315),
    );

    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
    await tester.tap(reset);
    await tester.pumpAndSettle();
    // Defaults restored, Reset hidden, and the sheet is still open.
    expect(reset, findsNothing);
    expect(find.text('Apply Filters'), findsOneWidget);
    expect(host.applyCount, 1);
    await tester.tap(find.text('Apply Filters'));
    await tester.pumpAndSettle();
    expect(host.state.isDefault, isTrue);
    expect(buttonFill(tester), HomeAppColors.white);
    expect(
      iconColor(tester, find.byKey(const ValueKey('open'))),
      HomeAppColors.navy,
    );
  });

  testWidgets('sheet chips: selected navy + white + gold check, '
      'unselected white + ink', (tester) async {
    await _openSheet(tester);
    await tester.tap(chip('Snacks'));
    await tester.pumpAndSettle();
    final snacks = find.ancestor(
      of: find.text('Snacks'),
      matching: find.byType(MarketplacePill),
    );
    final meals = find.ancestor(
      of: find.text('Meals'),
      matching: find.byType(MarketplacePill),
    );
    expect(pillMaterial(tester, snacks).color, HomeAppColors.navy);
    expect(
      tester.widget<Text>(find.text('Snacks')).style!.color,
      HomeAppColors.white,
    );
    expect(
      find.descendant(of: snacks, matching: find.byIcon(Icons.check_rounded)),
      findsOneWidget,
    );
    expect(iconColor(tester, snacks), const Color(0xFFFCB315));
    expect(pillMaterial(tester, meals).color, HomeAppColors.white);
    expect(
      tester.widget<Text>(find.text('Meals')).style!.color,
      HomeAppColors.ink,
    );
    // "All" was unselected by choosing a category.
    expect(
      pillMaterial(
        tester,
        find.ancestor(
          of: find.text('All'),
          matching: find.byType(MarketplacePill),
        ),
      ).color,
      HomeAppColors.white,
    );
  });
}
