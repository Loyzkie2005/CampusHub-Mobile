import 'package:campushub/module_app/models/product_customization.dart';
import 'package:campushub/module_app/widgets/marketplace/product_option_groups.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';

const _navy = Color(0xFF1A1851);
const _red = Color(0xFFB42318);

ProductCustomizationGroup _group(
  String name,
  List<Map<String, dynamic>> options, {
  bool required = false,
  bool multiple = false,
}) => ProductCustomizationGroup.fromJson({
  'name': name,
  'required': required,
  'selection': multiple ? 'multiple' : 'single',
  'options': options,
});

/// Hosts the groups with real selection state (single replaces, multiple
/// toggles), like Product Details.
Future<void> _pump(
  WidgetTester tester,
  List<ProductCustomizationGroup> groups, {
  double basePrice = 155,
  String? errorGroup,
  double width = 390,
}) async {
  final selected = <String, Set<String>>{};
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: StatefulBuilder(
                builder: (context, setState) => ProductOptionGroups(
                  groups: groups,
                  selected: selected,
                  basePrice: basePrice,
                  groupKeys: {},
                  errorGroup: errorGroup,
                  onSelected: (group, option) => setState(() {
                    final set = selected.putIfAbsent(group.name, () => {});
                    if (set.contains(option)) {
                      set.remove(option);
                    } else {
                      if (!group.isMultiple) set.clear();
                      set.add(option);
                    }
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Finder _key(String value) => find.byKey(ValueKey(value));

void main() {
  test('style is chosen per group', () {
    expect(
      optionGroupStyle(
        _group('Color', [
          {'name': 'Navy', 'color': '#1A1851'},
          {'name': 'Gold', 'color': '#fcb315'},
        ]),
      ),
      OptionGroupStyle.color,
    );
    expect(
      optionGroupStyle(
        _group('Size', [
          {'name': 'S'},
          {'name': 'XL'},
        ]),
      ),
      OptionGroupStyle.size,
    );
    // Priced, multiple, long names, or partial colors → rows.
    for (final group in [
      _group('Size', [
        {'name': 'S', 'extra_price': '10'},
      ]),
      _group('Size', [
        {'name': 'S'},
      ], multiple: true),
      _group('Flavor', [
        {'name': 'Chocolate'},
      ]),
      // Not every option has a color, and names are longer than 4.
      _group('Color', [
        {'name': 'Maroon', 'color': '#7F1D1D'},
        {'name': 'Cream'},
      ]),
    ]) {
      expect(optionGroupStyle(group), OptionGroupStyle.list);
    }
    expect(parseHexColor('#1a1851'), const Color(0xFF1A1851));
    expect(parseHexColor('navy'), isNull);
  });

  testWidgets('rice meal rows: full price + radio on the right', (
    tester,
  ) async {
    await _pump(tester, [
      _group('Variation', [
        {'name': 'Regular', 'extra_price': '0'},
        {'name': 'With Rice', 'extra_price': '20'},
      ], required: true),
    ]);
    expect(find.text('₱155.00'), findsOneWidget);
    expect(find.text('₱175.00'), findsOneWidget);
    final row = tester.getRect(_key('variant-Variation-With Rice'));
    expect(row.height, greaterThanOrEqualTo(50));
    final price = tester.getRect(_key('variant-price-Variation-With Rice'));
    expect(price.left, greaterThan(row.center.dx)); // right side
    await tester.tap(_key('variant-Variation-With Rice'));
    await tester.pump();
    expect(
      tester.getSemantics(_key('variant-Variation-With Rice')),
      isSemantics(isChecked: true, isInMutuallyExclusiveGroup: true),
    );
  });

  testWidgets('long flavor name wraps; price and radio stay aligned right', (
    tester,
  ) async {
    const long =
        'Double chocolate fudge with salted caramel drizzle and cookie bits';
    await _pump(tester, [
      _group('Flavor', [
        {'name': 'Plain', 'extra_price': '0'},
        {'name': long, 'extra_price': '10'},
      ], required: true),
    ], width: 360);
    final text = tester.widget<Text>(find.text(long));
    expect(text.maxLines, isNull); // never cut
    expect(text.overflow, isNot(TextOverflow.ellipsis));
    expect(tester.getSize(find.text(long)).height, greaterThan(30)); // wraps
    final plainPrice = tester.getRect(_key('variant-price-Flavor-Plain'));
    final longPrice = tester.getRect(_key('variant-price-Flavor-$long'));
    expect(longPrice.right, closeTo(plainPrice.right, .1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('add-ons: checkboxes with "+₱15.00", hidden when free', (
    tester,
  ) async {
    await _pump(tester, [
      _group('Add-ons', [
        {'name': 'Extra egg', 'extra_price': '15'},
        {'name': 'Free sauce', 'extra_price': '0'},
      ], multiple: true),
    ]);
    expect(find.text('+₱15.00'), findsOneWidget);
    expect(_key('variant-price-Add-ons-Free sauce'), findsNothing);
    expect(find.text('Choose any'), findsOneWidget);
    await tester.tap(_key('variant-Add-ons-Extra egg'));
    await tester.tap(_key('variant-Add-ons-Free sauce'));
    await tester.pump();
    // Both stay checked (multiple), each a navy box with a white check.
    expect(find.byIcon(LucideIcons.check), findsNWidgets(2));
  });

  testWidgets('sizes are boxes; selected navy, no check; sold-out crossed', (
    tester,
  ) async {
    await _pump(tester, [
      _group('Size', [
        {'name': 'S', 'stock': 4},
        {'name': 'M', 'stock': 4},
        {'name': 'L', 'stock': 4},
        {'name': 'XL', 'stock': 0},
      ], required: true),
    ]);
    for (final name in ['S', 'M', 'L', 'XL']) {
      final box = tester.getSize(_key('variant-box-Size-$name'));
      expect(box.height, 40);
      expect(box.width, greaterThanOrEqualTo(52));
    }
    await tester.tap(_key('variant-Size-M'));
    await tester.pump(const Duration(milliseconds: 200));
    final m =
        tester.widget<AnimatedContainer>(_key('variant-box-Size-M')).decoration!
            as BoxDecoration;
    expect(m.color, _navy);
    expect(tester.widget<Text>(find.text('M')).style!.color, Colors.white);
    expect(find.byType(Icon), findsNothing);
    // Sold out: struck through, 50% opacity, not selectable.
    expect(
      tester.widget<Text>(find.text('XL')).style!.decoration,
      TextDecoration.lineThrough,
    );
    expect(
      tester
          .widget<Opacity>(
            find.ancestor(
              of: _key('variant-Size-XL'),
              matching: find.byType(Opacity),
            ),
          )
          .opacity,
      .5,
    );
    await tester.tap(_key('variant-Size-XL'));
    await tester.pump(const Duration(milliseconds: 200));
    final xl =
        tester
                .widget<AnimatedContainer>(_key('variant-box-Size-XL'))
                .decoration!
            as BoxDecoration;
    expect(xl.color, Colors.white);
    // Selected M has 4 left → low-stock note.
    expect(find.text('Only 4 left'), findsOneWidget);
  });

  testWidgets('hex colors: circles, navy ring, title names the color', (
    tester,
  ) async {
    await _pump(tester, [
      _group('Color', [
        {'name': 'Navy', 'color': '#1A1851', 'stock': 1},
        {'name': 'White', 'color': '#FFFFFF', 'stock': 0},
      ]),
    ]);
    // 44px ring - 2px border - 3px gap on each side = 34px swatch.
    expect(tester.getSize(_key('color-swatch-Color-Navy')), const Size(34, 34));
    await tester.tap(_key('variant-Color-Navy'));
    await tester.pump();
    expect(find.text('Color: Navy'), findsOneWidget);
    final ring =
        tester.widget<Container>(_key('variant-ring-Color-Navy')).decoration!
            as BoxDecoration;
    expect(ring.border!.top.color, _navy);
    expect(ring.border!.top.width, 2);
    expect(find.text('Last one'), findsOneWidget);
    // Sold-out White: diagonal line painter.
    expect(
      find.descendant(
        of: _key('color-swatch-Color-White'),
        matching: find.byType(CustomPaint),
      ),
      findsOneWidget,
    );
  });

  testWidgets('required: red " *" only; optional unmarked; no pills', (
    tester,
  ) async {
    await _pump(tester, [
      _group('Flavor', [
        {'name': 'Plain'},
        {'name': 'Chocolate'},
      ], required: true),
      _group('Add-ons', [
        {'name': 'Egg', 'extra_price': '15'},
      ], multiple: true),
    ]);
    final flavor = tester.widget<Text>(_key('variant-group-title-Flavor'));
    expect(flavor.textSpan!.toPlainText(), 'Flavor *');
    final star = (flavor.textSpan! as TextSpan).children!.last as TextSpan;
    expect(star.style!.color, _red);
    final addOns = tester.widget<Text>(_key('variant-group-title-Add-ons'));
    expect(addOns.textSpan!.toPlainText(), 'Add-ons');
    expect(find.text('Required'), findsNothing);
    expect(find.text('Optional'), findsNothing);
    // Groups are separated by 8px #F7F8FC bands.
    expect(
      find.byWidgetPredicate(
        (w) => w is ColoredBox && w.color == const Color(0xFFF7F8FC),
      ),
      findsNWidgets(3),
    );
  });

  testWidgets('missing required group: red hint without a left bar', (
    tester,
  ) async {
    await _pump(tester, [
      _group('Flavor', [
        {'name': 'Plain'},
        {'name': 'Chocolate'},
      ], required: true),
    ], errorGroup: 'Flavor');
    final hint = tester.widget<Text>(_key('variant-group-hint-Flavor'));
    expect(hint.data, 'Choose one to continue');
    expect(hint.style!.color, _red);
    expect(hint.style!.fontSize, 12);
    expect(hint.style!.fontWeight, FontWeight.w600);
    expect(_key('variant-group-error-bar'), findsNothing);
  });

  testWidgets('mixed option photos: placeholder keeps option names aligned', (
    tester,
  ) async {
    await _pump(tester, [
      _group('Size', [
        {
          'name': 'Small',
          'extra_price': '0',
          'image_url': 'https://example.com/small.png',
        },
        {
          'name': 'Medium',
          'extra_price': '50',
          'image_url': 'https://example.com/medium.png',
        },
        {'name': 'Large', 'extra_price': '100'},
      ], required: true),
      _group('Crust', [
        {'name': 'Thin', 'extra_price': '0'},
        {'name': 'Thick', 'extra_price': '20'},
      ]),
    ]);

    // Large gets the placeholder tile; Thin and Thick (no photos in Crust) get none.
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);
    final smallLeft = tester.getTopLeft(find.text('Small')).dx;
    final mediumLeft = tester.getTopLeft(find.text('Medium')).dx;
    final largeLeft = tester.getTopLeft(find.text('Large')).dx;
    expect(largeLeft, closeTo(smallLeft, 0.1));
    expect(mediumLeft, closeTo(smallLeft, 0.1));
    // Unpictured group rows start closer to the left edge (no 40+12 tile).
    expect(tester.getTopLeft(find.text('Thin')).dx, lessThan(smallLeft - 40));
  });

  testWidgets(
    'option row stock line: single-select only, amber low stock, add-ons hidden',
    (tester) async {
      await _pump(tester, [
        _group('Size', [
          {'name': 'Small', 'extra_price': '0', 'stock': 50},
          {'name': 'Medium', 'extra_price': '50', 'stock': 30},
          {'name': 'Family', 'extra_price': '80', 'stock': 3},
          {'name': 'Party', 'extra_price': '100', 'stock': 1},
          {'name': 'Jumbo', 'extra_price': '120', 'stock': 0},
        ], required: true),
        _group('Add-ons', [
          {'name': 'Extra cheese', 'extra_price': '25', 'stock': 12},
          {'name': 'Chili flakes', 'extra_price': '5', 'stock': 2},
        ], multiple: true),
      ]);

      final fifty = tester.widget<Text>(find.text('50 left'));
      expect(fifty.style!.color, const Color(0xFF17172A));
      expect(fifty.style!.fontWeight, FontWeight.w400);

      expect(find.text('30 left'), findsOneWidget);

      final lowThree = tester.widget<Text>(find.text('Only 3 left'));
      expect(lowThree.style!.color, const Color(0xFF854F0B));
      expect(lowThree.style!.fontWeight, FontWeight.w600);

      final lastOne = tester.widget<Text>(find.text('Last one'));
      expect(lastOne.style!.color, const Color(0xFF854F0B));
      expect(lastOne.style!.fontWeight, FontWeight.w600);

      expect(find.text('Jumbo (Sold out)'), findsOneWidget);
      expect(find.text('0 left'), findsNothing);

      // Add-ons are multiple-select and must never render a stock line.
      expect(find.text('12 left'), findsNothing);
      expect(find.text('Only 2 left'), findsNothing);

      expect(
        tester.getSemantics(_key('variant-Size-Small')),
        isSemantics(label: 'Small, ₱155.00, 50 left'),
      );
    },
  );
}
