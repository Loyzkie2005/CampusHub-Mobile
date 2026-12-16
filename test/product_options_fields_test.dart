import 'package:campushub/module_app/widgets/seller/product_inventory_fields.dart';
import 'package:campushub/module_app/widgets/seller/product_options_fields.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/inter/InterVariable.ttf'))).load();
  });
  const tinyPng =
      'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAAALSURBVBhXY2AAAgAABQABqtXIUQAAAABJRU5ErkJggg==';

  for (final addon in [false, true]) {
    test(
      'option photos survive a working copy and enter the existing JSON for addon=$addon',
      () {
        final source = ProductOptionGroupDraft(
          isAddon: addon,
          basePrice: '45',
          threshold: 5,
        );
        addTearDown(source.dispose);
        source.name.text = addon ? 'Extras' : 'Size';
        source.options.single.name.text = 'Regular';
        source.options.single.price.text = '45';
        source.options.single.stock.text = '10';
        source.options.single.image = tinyPng;
        expect(source.options.single.imageBytes, isNotNull);
        expect(
          source.options.single.imageBytes,
          same(source.options.single.imageBytes),
        );
        final copy = ProductOptionGroupDraft.copyOf(source);
        addTearDown(copy.dispose);
        expect(copy.options.single.image, tinyPng);
        expect(copy.toJson(45)['options'][0]['image'], tinyPng);
        copy.options.single.image = '';
        expect(source.options.single.image, tinyPng);
        expect(copy.toJson(45)['options'][0].containsKey('image'), false);
        copy.options.single.image = 'https://example.org/existing.jpg';
        expect(copy.options.single.imageBytes, isNull);
        expect(
          copy.toJson(45)['options'][0]['image'],
          'https://example.org/existing.jpg',
        );
      },
    );
  }

  for (final groupCount in [1, 2]) {
    testWidgets(
      'saved $groupCount group(s) show equal full-width add buttons at 360px',
      (tester) async {
        final groups = [
          for (var i = 0; i < groupCount; i++)
            ProductOptionGroupDraft(
              isAddon: i.isOdd,
              basePrice: '45',
              threshold: 5,
            )..name.text = 'Group $i',
        ];
        for (final group in groups) {
          addTearDown(group.dispose);
          group.options.single.name.text = 'Option';
        }
        final added = <bool>[];
        tester.view.physicalSize = const Size(360, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: ProductOptionsFields(
                  groups: groups,
                  basePrice: '45',
                  onAdd: added.add,
                  onEdit: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final variant = find.byKey(const ValueKey('add-variant-group'));
        final addons = find.byKey(const ValueKey('add-addon-group'));
        expect(variant, findsOneWidget);
        expect(addons, findsOneWidget);
        expect(find.text('Add Variant'), findsOneWidget);
        expect(find.text('Add Add-ons'), findsOneWidget);
        final variantRect = tester.getRect(variant);
        final addonRect = tester.getRect(addons);
        final lastCardRect = tester.getRect(find.byKey(ObjectKey(groups.last)));
        expect(variantRect.left, closeTo(lastCardRect.left, 1));
        expect(addonRect.right, closeTo(lastCardRect.right, 1));
        expect(variantRect.width, closeTo(addonRect.width, 1));
        expect(addonRect.left - variantRect.right, closeTo(12, 1));
        expect(variantRect.height, closeTo(44, 1));
        expect(addonRect.height, closeTo(44, 1));
        expect(find.textContaining('Buyer sees:'), findsNothing);
        expect(variantRect.bottom, lessThan(844));
        for (final target in [variant, addons]) {
          final style = tester.widget<OutlinedButton>(target).style!;
          expect(style.foregroundColor!.resolve({}), ProductFormStyle.navy);
          expect(style.side!.resolve({})!.color, ProductFormStyle.navy);
          final shape = style.shape!.resolve({})! as RoundedRectangleBorder;
          expect(shape.borderRadius, BorderRadius.circular(12));
        }
        expect(tester.takeException(), isNull);
        await tester.tap(variant);
        await tester.pumpAndSettle();
        await tester.tap(addons);
        await tester.pumpAndSettle();
        expect(added, [false, true]);
      },
    );
  }

  testWidgets(
    'summary cards show photo-name-price-stock rows, out of stock, ellipsis, 360px fit, and tap card to edit',
    (tester) async {
      final sizeGroup = ProductOptionGroupDraft(
        isAddon: false,
        basePrice: '200',
        threshold: 5,
      );
      addTearDown(sizeGroup.dispose);
      sizeGroup.name.text = 'Size';
      sizeGroup.options.single.name.text = 'Small';
      sizeGroup.options.single.price.text = '200';
      sizeGroup.options.single.stock.text = '10';
      sizeGroup.options.single.image = tinyPng;
      sizeGroup.addOption('225', 5);
      sizeGroup.options[1].name.text = 'Medium';
      sizeGroup.options[1].stock.text = '10';
      sizeGroup.options[1].image = tinyPng;
      sizeGroup.addOption('250', 5);
      sizeGroup.options[2].name.text = 'Large';
      sizeGroup.options[2].stock.text = '5';
      sizeGroup.options[2].image = tinyPng;

      final plainGroup = ProductOptionGroupDraft(
        isAddon: false,
        basePrice: '180',
        threshold: 5,
      );
      addTearDown(plainGroup.dispose);
      plainGroup.name.text = 'Flavor';
      plainGroup.options.single.name.text =
          'Classic Very Long Option Name That Ellipsizes';
      plainGroup.options.single.price.text = '180';
      plainGroup.options.single.stock.text = '0';

      final addonsGroup = ProductOptionGroupDraft(
        isAddon: true,
        basePrice: '200',
        threshold: 5,
      );
      addTearDown(addonsGroup.dispose);
      addonsGroup.name.text = 'Extras';
      addonsGroup.options.single.name.text = 'Extra rice';
      addonsGroup.options.single.price.text = '15';

      final edited = <ProductOptionGroupDraft>[];
      tester.view.physicalSize = const Size(360, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ProductOptionsFields(
                groups: [sizeGroup, plainGroup, addonsGroup],
                basePrice: '200',
                onAdd: (_) {},
                onEdit: edited.add,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final sizeCard = find.byKey(ObjectKey(sizeGroup));
      expect(find.byType(OptionImageThumb), findsNWidgets(3));
      for (final (label, price, stock) in [
        ('Small', '\u20b1200', '10 left'),
        ('Medium', '\u20b1225', '10 left'),
        ('Large', '\u20b1250', '5 left'),
      ]) {
        final nameFinder = find.descendant(
          of: sizeCard,
          matching: find.text(label),
        );
        final priceFinder = find.descendant(
          of: sizeCard,
          matching: find.text(price),
        );
        final row = find.descendant(
          of: sizeCard,
          matching: find.byKey(ValueKey('option-summary-row-$label')),
        );
        final thumb = find.descendant(
          of: row,
          matching: find.byType(OptionImageThumb),
        );
        expect(nameFinder, findsOneWidget);
        expect(priceFinder, findsOneWidget);
        expect(
          find.descendant(of: row, matching: find.text(stock)),
          findsOneWidget,
        );
        expect(thumb, findsOneWidget);
        expect(tester.getSize(thumb), const Size(30, 30));
        expect(
          tester.getRect(thumb).right,
          lessThan(tester.getRect(nameFinder).left),
        );
        expect(tester.getRect(priceFinder).right, lessThanOrEqualTo(360));
      }
      expect(
        find.descendant(of: sizeCard, matching: find.text('10 left')),
        findsNWidgets(2),
      );
      expect(
        find.descendant(of: sizeCard, matching: find.text('5 left')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sizeCard, matching: find.text('Required')),
        findsOneWidget,
      );
      final total = find.descendant(
        of: sizeCard,
        matching: find.text('25 units in stock'),
      );
      expect(total, findsOneWidget);
      expect(tester.widget<Text>(total).textAlign, TextAlign.end);

      final plainCard = find.byKey(ObjectKey(plainGroup));
      final plainName = find.descendant(
        of: plainCard,
        matching: find.text('Classic Very Long Option Name That Ellipsizes'),
      );
      final plainText = tester.widget<Text>(plainName);
      expect(plainText.overflow, TextOverflow.ellipsis);
      expect(
        tester.getTopLeft(plainName).dx,
        closeTo(
          tester
              .getTopLeft(
                find
                    .descendant(
                      of: sizeCard,
                      matching: find.byType(OptionImageThumb),
                    )
                    .first,
              )
              .dx,
          1,
        ),
      );
      expect(
        find.descendant(of: plainCard, matching: find.text('Out of stock')),
        findsOneWidget,
      );

      final addonsCard = find.byKey(ObjectKey(addonsGroup));
      for (final card in [sizeCard, addonsCard]) {
        final badge = find.descendant(
          of: card,
          matching: find.byType(OptionGroupBadge),
        );
        final text = find.descendant(of: badge, matching: find.byType(Text));
        expect(tester.widget<Text>(text).style!.color, ProductFormStyle.navy);
        final surface = find.descendant(
          of: badge,
          matching: find.byType(Container),
        );
        expect(
          (tester.widget<Container>(surface).decoration as BoxDecoration).color,
          const Color(0xFFEEF0F8),
        );
        final edit = find.descendant(of: card, matching: find.text('Edit'));
        expect(
          tester.getCenter(badge).dy,
          closeTo(tester.getCenter(edit).dy, 1),
        );
        expect(
          tester.getRect(badge).right,
          lessThan(tester.getRect(edit).left),
        );
      }

      expect(
        find.descendant(of: addonsCard, matching: find.text('Extra rice')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: addonsCard, matching: find.text('+\u20b115')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: addonsCard, matching: find.textContaining('left')),
        findsNothing,
      );
      expect(
        find.descendant(of: addonsCard, matching: find.text('Out of stock')),
        findsNothing,
      );

      for (final card in [sizeCard, plainCard, addonsCard]) {
        expect(tester.getRect(card).right, lessThanOrEqualTo(360));
      }

      await tester.tap(find.text('Medium'));
      await tester.pumpAndSettle();
      expect(edited, [sizeGroup]);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'working copies preserve JSON and independent controllers without an extra option',
    () {
      for (final addon in [false, true]) {
        final source = ProductOptionGroupDraft(
          isAddon: addon,
          basePrice: '45',
          threshold: 3,
        );
        addTearDown(source.dispose);
        source.name.text = addon ? 'Extras' : 'Size';
        source.options.single.name.text = 'Regular';
        source.options.single.stock.text = '20';
        source.options.single.price.text = addon ? '15' : '45';
        source.options.single.threshold.text = '03';
        if (addon) source.maxChoices.text = '1';
        final copy = ProductOptionGroupDraft.copyOf(source);
        addTearDown(copy.dispose);
        expect(copy.options.length, 1);
        expect(copy.toJson(45), source.toJson(45));
        expect(copy.options.single.threshold.text, '03');
        copy.name.text = 'Changed';
        copy.options.single.name.text = 'Different';
        copy.options.single.price.text = '60';
        expect(source.name.text, addon ? 'Extras' : 'Size');
        expect(source.options.single.name.text, 'Regular');
        expect(source.options.single.price.text, addon ? '15' : '45');
      }
    },
  );

  for (final width in [280.0, 320.0, 375.0, 390.0, 640.0, 844.0]) {
    testWidgets('summary badge wraps only when needed at $width', (
      tester,
    ) async {
      final variant = ProductOptionGroupDraft(
        isAddon: false,
        basePrice: '20',
        threshold: 5,
      );
      final addon = ProductOptionGroupDraft(
        isAddon: true,
        basePrice: '20',
        threshold: 5,
      );
      addTearDown(variant.dispose);
      addTearDown(addon.dispose);
      variant.name.text = 'Flavor';
      addon.name.text = 'Extras';
      variant.options.single.name.text = 'Cheese';
      variant.options.single.stock.text = '15';
      addon.options.single.name.text = 'Rice';
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ProductOptionsFields(
                groups: [variant, addon],
                basePrice: '20',
                onAdd: (_) {},
                onEdit: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final group in [variant, addon]) {
        final card = find.byKey(ObjectKey(group));
        final name = find.descendant(
          of: card,
          matching: find.text(group.name.text),
        );
        final badge = find.descendant(
          of: card,
          matching: find.byType(OptionGroupBadge),
        );
        final edit = find.descendant(of: card, matching: find.text('Edit'));
        final nameRect = tester.getRect(name);
        final badgeRect = tester.getRect(badge);
        expect(badgeRect.right, lessThanOrEqualTo(tester.getRect(edit).left));
        if (width >= 375) {
          expect(badgeRect.center.dy, closeTo(nameRect.center.dy, 1));
          expect(badgeRect.left, greaterThan(nameRect.right));
        }
        expect(tester.takeException(), isNull);
      }
      variant.name.text = 'A particularly long variant group name for wrapping';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ProductOptionsFields(
                groups: [variant, addon],
                basePrice: '20',
                onAdd: (_) {},
                onEdit: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final card = find.byKey(ObjectKey(variant));
      final name = find.descendant(
        of: card,
        matching: find.text(variant.name.text),
      );
      final badge = find.descendant(
        of: card,
        matching: find.byType(OptionGroupBadge),
      );
      if (width <= 390) {
        expect(
          tester.getRect(badge).top,
          greaterThan(tester.getRect(name).bottom),
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  test('summary badges and prices come from saved draft values', () {
    final group = ProductOptionGroupDraft(
      isAddon: false,
      basePrice: '45',
      threshold: 5,
    );
    addTearDown(group.dispose);
    group.options.single.name.text = 'Regular';
    group.options.single.stock.text = '20';
    group.addOption('60', 5);
    group.options.last.name.text = 'Large';
    group.options.last.stock.text = '10';
    expect(group.badgeLabel, 'Variant · Choose 1');
    expect(group.pricesLine, 'Regular \u20b145 · Large \u20b160');
    expect(group.metaLine, 'Required · 30 in stock');
    final addons = ProductOptionGroupDraft(
      isAddon: true,
      basePrice: '45',
      threshold: 5,
    );
    addTearDown(addons.dispose);
    expect(addons.badgeLabel, 'Add-ons · Choose any');
    addons.maxChoices.text = '2';
    expect(addons.badgeLabel, 'Add-ons · Up to 2');
    expect(addons.metaLine, 'Optional · up to 2 · stock not tracked');
  });

  test('variant full prices become adjustments and stocks total 17', () {
    final group = ProductOptionGroupDraft(
      isAddon: false,
      basePrice: '250.00',
      threshold: 5,
    );
    addTearDown(group.dispose);
    group.name.text = 'Size';
    group.addOption('250.00', 5);
    group.addOption('250.00', 5);
    for (var i = 0; i < 3; i++) {
      group.options[i].name.text = ['S', 'M', 'L'][i];
      group.options[i].stock.text = ['5', '8', '4'][i];
    }
    group.options[2].price.text = '270.00';
    expect(group.issue(250), isNull);
    expect(group.stock, 17);
    final payload = group.toJson(250);
    expect(payload['required'], isTrue);
    expect((payload['options'] as List).map((row) => row['extra_price']), [
      '0.00',
      '0.00',
      '20.00',
    ]);
  });

  test('add-ons are untracked and keep max choices and explicit required', () {
    final group = ProductOptionGroupDraft(
      isAddon: true,
      basePrice: '250.00',
      threshold: 5,
    );
    addTearDown(group.dispose);
    group.name.text = 'Add-ons';
    group.addOption('250.00', 5);
    for (var i = 0; i < 2; i++) {
      group.options[i].name.text = ['Extra rice', 'Egg'][i];
      group.options[i].price.text = ['15.00', '12.00'][i];
    }
    group.maxChoices.text = '2';
    expect(group.required, isFalse);
    group.required = true;
    expect(group.issue(250), isNull);
    final payload = group.toJson(250);
    expect(payload['max_select'], 2);
    expect(payload['required'], isTrue);
    for (final row in payload['options'] as List) {
      expect(row['track_stock'], isFalse);
      expect(row.containsKey('stock'), isFalse);
    }
  });

  test(
    'validation rejects missing stock, duplicate names and invalid maximum',
    () {
      final group = ProductOptionGroupDraft(
        isAddon: false,
        basePrice: '250.00',
        threshold: 5,
      );
      addTearDown(group.dispose);
      expect(group.issue(250), 'Group name is required.');
      group.name.text = 'Size';
      group.options.single.name.text = 'S';
      expect(group.issue(250), 'Stock quantity is required.');
      group.options.single.stock.text = '0';
      expect(group.issue(250), isNull);
      group.addOption('250.00', 5);
      group.options.last.name.text = 's';
      expect(group.issue(250), 'Option names must be unique in this group.');
      final addons = ProductOptionGroupDraft(
        isAddon: true,
        basePrice: '250.00',
        threshold: 5,
      );
      addTearDown(addons.dispose);
      addons.maxChoices.text = '2';
      expect(addons.maxChoicesError, isNotNull);
      addons.maxChoices.clear();
      expect(addons.maxChoicesError, isNull);
      expect(
        ProductOptionGroupDraft.moneyError('200', minimum: 250),
        isNotNull,
      );
    },
  );
}
