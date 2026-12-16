import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:campushub/module_app/widgets/seller/product_option_group_sheet.dart';
import 'package:campushub/module_app/widgets/seller/product_options_fields.dart';
import 'package:campushub/module_app/widgets/seller/product_inventory_fields.dart';
import 'package:campushub/module_app/widgets/seller/product_upload_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final captureKey = GlobalKey();
  OptionGroupSheetResult? result;
  final renderDir = Platform.environment['OPTIONS_SHEET_REVIEW_DIR'];
  const tinyPng =
      'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAAALSURBVBhXY2AAAgAABQABqtXIUQAAAABJRU5ErkJggg==';
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/inter/InterVariable.ttf'))).load();
    if (renderDir != null) {
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      await (FontLoader('packages/lucide_icons/Lucide')..addFont(
            rootBundle.load('packages/lucide_icons/assets/lucide.ttf'),
          ))
          .load();
    }
  });

  ProductOptionGroupDraft draft({bool addon = false}) {
    final group = ProductOptionGroupDraft(
      isAddon: addon,
      basePrice: '45.00',
      threshold: 5,
    );
    group.name.text = addon ? 'Extras' : 'Size';
    group.options.single.name.text = addon ? 'Extra rice' : 'Regular';
    group.options.single.price.text = addon ? '15' : '45';
    group.options.single.stock.text = '20';
    group.addOption('45', 5);
    group.options.last.name.text = addon ? 'Egg' : 'Large';
    group.options.last.price.text = addon ? '20' : '60';
    group.options.last.stock.text = '10';
    return group;
  }

  Future<void> open(
    WidgetTester tester,
    ProductOptionGroupDraft group, {
    double width = 360,
    double height = 844,
    double scale = 1,
    bool isNew = false,
    Set<String> otherNames = const {},
    Future<String?> Function()? pickImage,
    TextSelectionThemeData? inheritedSelectionTheme,
  }) async {
    result = null;
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: captureKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            fontFamily: 'Inter',
            scaffoldBackgroundColor: Colors.white,
            textSelectionTheme: inheritedSelectionTheme,
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await showProductOptionGroupSheet(
                    context,
                    draft: group,
                    isNew: isNew,
                    basePrice: '45.00',
                    threshold: 5,
                    otherNames: otherNames,
                    pickImage: pickImage ?? () async => null,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(
      ModalRoute.of(
        tester.element(find.byKey(const ValueKey('option-sheet-save'))),
      )!.barrierColor,
      Colors.black45,
    );
  }

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      final scroll = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      tester.state<ScrollableState>(scroll).position.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(finder, 100, scrollable: scroll);
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  Future<void> expectOrder(WidgetTester tester, List<Finder> fields) async {
    var previous = double.negativeInfinity;
    for (final field in fields) {
      await reveal(tester, field);
      final scroll = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      final position =
          tester.getTopLeft(field).dy -
          tester.getTopLeft(find.byType(ListView)).dy +
          tester.state<ScrollableState>(scroll).position.pixels;
      expect(position, greaterThan(previous));
      previous = position;
    }
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    await reveal(tester, finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  void expectRequiredMeaning(WidgetTester tester, String label) {
    final semantics = tester.ensureSemantics();
    try {
      expect(
        tester
            .getSemantics(find.byKey(const ValueKey('option-sheet-required')))
            .label,
        contains(label),
      );
    } finally {
      semantics.dispose();
    }
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (renderDir == null) return;
    await tester.runAsync(() async {
      final boundary =
          captureKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await boundary.toImage();
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory(renderDir).create(recursive: true);
        await File(
          '$renderDir/$name.png',
        ).writeAsBytes(data!.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    });
  }

  for (final addon in [false, true]) {
    testWidgets(
      'option editor overrides inherited gold selection addon=$addon',
      (tester) async {
        final group = draft(addon: addon);
        addTearDown(group.dispose);
        await open(
          tester,
          group,
          inheritedSelectionTheme: const TextSelectionThemeData(
            cursorColor: Color(0xFFFFB300),
            selectionHandleColor: Color(0xFFFFB300),
            selectionColor: Color(0x33FFB300),
          ),
        );
        for (final key in [
          'option-sheet-name',
          'option-sheet-0-name',
          'option-sheet-0-price',
          if (!addon) 'option-sheet-0-stock',
        ]) {
          final field = find.byKey(ValueKey(key));
          await reveal(tester, field);
          await tester.tap(field);
          await tester.pumpAndSettle();
          final editable = find.descendant(
            of: field,
            matching: find.byType(EditableText),
          );
          final widget = tester.widget<EditableText>(editable);
          expect(widget.cursorColor, ProductFormStyle.navy);
          expect(widget.selectionColor, const Color(0x331A1851));
          expect(
            TextSelectionTheme.of(
              tester.element(editable),
            ).selectionHandleColor,
            ProductFormStyle.navy,
          );
        }
        expect(tester.takeException(), isNull);
        await tap(tester, 'option-sheet-cancel');
      },
    );
  }

  for (final addon in [false, true]) {
    testWidgets(
      'option photo works for ${addon ? "add-ons" : "variants"} at 360px',
      (tester) async {
        final group = draft(addon: addon);
        addTearDown(group.dispose);
        var picks = 0;
        await open(
          tester,
          group,
          width: 360,
          pickImage: () async {
            picks++;
            return tinyPng;
          },
        );
        final photo = find.byKey(const ValueKey('option-sheet-0-photo'));
        final name = find.byKey(const ValueKey('option-sheet-0-name'));
        final price = find.byKey(const ValueKey('option-sheet-0-price'));
        final optionRow = find.byKey(ObjectKey(group.options.first));
        await tester.ensureVisible(photo);
        await tester.pumpAndSettle();
        expect(find.text('Photo'), findsNothing);
        expect(
          find.descendant(
            of: optionRow,
            matching: find.text('Add option photo'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: optionRow,
            matching: find.text(
              'Optional · Shown when buyers pick ${addon ? "Extra rice" : "Regular"}.',
            ),
          ),
          findsOneWidget,
        );
        final button = tester.widget<OutlinedButton>(photo);
        final style = button.style!;
        expect(style.backgroundColor!.resolve({}), Colors.white);
        expect(style.side!.resolve({})!.color, ProductFormStyle.border);
        expect(
          (style.shape!.resolve({})! as RoundedRectangleBorder).borderRadius,
          BorderRadius.circular(ProductFormStyle.radius),
        );
        expect(tester.getSize(photo).width, closeTo(328, 1));
        expect(tester.getSize(photo).height, greaterThanOrEqualTo(72));
        final upload = find.descendant(
          of: photo,
          matching: find.byType(ProductUploadIcon),
        );
        expect(upload, findsOneWidget);
        final square = find
            .ancestor(of: upload, matching: find.byType(DecoratedBox))
            .first;
        expect(
          (tester.widget<DecoratedBox>(square).decoration as BoxDecoration)
              .color,
          ProductFormStyle.navy,
        );
        expect(tester.getSize(square), const Size(44, 44));
        expect(IconTheme.of(tester.element(upload)).color, Colors.white);
        final nameBottom = tester.getRect(name).bottom;
        final photoTop = tester.getRect(photo).top;
        expect(nameBottom, lessThan(photoTop));
        expect(tester.getRect(price).bottom, lessThan(photoTop));
        expect(tester.getRect(optionRow).width, closeTo(328, 1));
        expect(group.options.first.image, isEmpty);
        await tap(tester, 'option-sheet-0-photo');
        expect(picks, 1);
        expect(group.options.first.image, tinyPng);
        expect(upload, findsNothing);
        expect(find.byType(OptionImageThumb), findsOneWidget);
        expect(
          find.text('${addon ? "Extra rice" : "Regular"} photo'),
          findsOneWidget,
        );
        expect(find.text('Shown when buyers pick it.'), findsOneWidget);
        expect(find.text('Change'), findsOneWidget);
        expect(find.text('Remove'), findsOneWidget);
        final thumb = find.descendant(
          of: optionRow,
          matching: find.byType(OptionImageThumb),
        );
        expect(tester.getSize(thumb), const Size(56, 56));
        await tap(tester, 'option-sheet-0-photo-change');
        expect(picks, 2);
        expect(group.options.first.image, tinyPng);
        final removePhoto = find.byKey(
          const ValueKey('option-sheet-0-photo-remove'),
        );
        expect(removePhoto, findsOneWidget);
        await tap(tester, 'option-sheet-0-photo-remove');
        expect(group.options.first.image, isEmpty);
        expect(upload, findsOneWidget);
        expect(
          find.byKey(const ValueKey('option-sheet-0-photo-remove')),
          findsNothing,
        );
        await tap(tester, 'option-sheet-0-photo');
        await tap(tester, 'option-sheet-save');
        expect(result?.group?.options.first.image, tinyPng);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('photo opening state belongs to the option being picked', (
    tester,
  ) async {
    final group = draft(addon: true);
    addTearDown(group.dispose);
    final picker = Completer<String?>();
    await open(tester, group, width: 360, pickImage: () => picker.future);
    final photo = find.byKey(const ValueKey('option-sheet-0-photo'));
    await reveal(tester, photo);
    await tester.tap(photo);
    await tester.pump();
    expect(find.text('Opening photos…'), findsOneWidget);
    expect(find.text('Choose one photo from your gallery.'), findsOneWidget);
    final spinner = find.descendant(
      of: photo,
      matching: find.byType(CircularProgressIndicator),
    );
    expect(spinner, findsOneWidget);
    expect(
      tester.widget<CircularProgressIndicator>(spinner).color,
      Colors.white,
    );
    final other = find.byKey(const ValueKey('option-sheet-1-photo'));
    expect(tester.widget<OutlinedButton>(other).onPressed, isNull);
    picker.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('Opening photos…'), findsNothing);
    expect(group.options.first.image, isEmpty);
    expect(tester.widget<OutlinedButton>(photo).onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('photo validation errors stay under the affected card only', (
    tester,
  ) async {
    final group = draft(addon: true);
    addTearDown(group.dispose);
    const message = 'Choose an image no larger than 5 MB.';
    await open(
      tester,
      group,
      width: 360,
      pickImage: () async {
        throw const FormatException(message);
      },
    );
    await tap(tester, 'option-sheet-0-photo');
    final first = find.byKey(ObjectKey(group.options.first));
    final second = find.byKey(ObjectKey(group.options.last));
    final error = find.text(message);
    await reveal(tester, error);
    expect(find.descendant(of: first, matching: error), findsOneWidget);
    expect(find.descendant(of: second, matching: error), findsNothing);
    final photo = find.byKey(const ValueKey('option-sheet-0-photo'));
    final border = tester
        .widget<OutlinedButton>(photo)
        .style!
        .side!
        .resolve({})!;
    expect(border.color, const Color(0xFFB42318));
    await tap(tester, 'option-sheet-0-remove');
    expect(find.text(message), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'cancelled, invalid, oversized and failed photo selection stay in the sheet',
    (tester) async {
      final group = draft(addon: true);
      addTearDown(group.dispose);
      Object? failure;
      String? chosen;
      await open(
        tester,
        group,
        pickImage: () async {
          if (failure != null) throw failure;
          return chosen;
        },
      );
      await tap(tester, 'option-sheet-0-photo');
      expect(group.options.first.image, isEmpty);
      failure = const FormatException(
        'This file is not a readable image. Choose another photo.',
      );
      await tap(tester, 'option-sheet-0-photo');
      await reveal(
        tester,
        find.text('This file is not a readable image. Choose another photo.'),
      );
      expect(
        find.text('This file is not a readable image. Choose another photo.'),
        findsOneWidget,
      );
      failure = const FormatException('Choose an image no larger than 5 MB.');
      await tap(tester, 'option-sheet-0-photo');
      await reveal(tester, find.text('Choose an image no larger than 5 MB.'));
      expect(find.text('Choose an image no larger than 5 MB.'), findsOneWidget);
      failure = StateError('gallery unavailable');
      await tap(tester, 'option-sheet-0-photo');
      await reveal(
        tester,
        find.text('Could not open that photo. Choose another one.'),
      );
      expect(
        find.text('Could not open that photo. Choose another one.'),
        findsOneWidget,
      );
      expect(group.options.first.image, isEmpty);
      failure = null;
      chosen = tinyPng;
      await tap(tester, 'option-sheet-0-photo');
      expect(group.options.first.image, tinyPng);
      expect(
        find.text('Could not open that photo. Choose another one.'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'edit photo Cancel discards it while Save keeps the working copy',
    (tester) async {
      final original = draft();
      addTearDown(original.dispose);
      final edit = ProductOptionGroupDraft.copyOf(original);
      addTearDown(edit.dispose);
      await open(tester, edit, pickImage: () async => tinyPng);
      await tap(tester, 'option-sheet-0-photo');
      expect(edit.options.first.image, tinyPng);
      await tap(tester, 'option-sheet-cancel');
      expect(find.text('Discard Changes?'), findsOneWidget);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(result, isNull);
      expect(original.options.first.image, isEmpty);
      final saved = ProductOptionGroupDraft.copyOf(original);
      addTearDown(saved.dispose);
      await open(tester, saved, pickImage: () async => tinyPng);
      await tap(tester, 'option-sheet-0-photo');
      await tap(tester, 'option-sheet-save');
      expect(result?.group?.options.first.image, tinyPng);
      expect(original.options.first.image, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  for (final addon in [false, true]) {
    for (final (width, height, scale) in [
      (360.0, 844.0, 1.0),
      (280.0, 844.0, 2.0),
      (640.0, 360.0, 1.0),
    ]) {
      testWidgets(
        'sheet addon=$addon fits $width/$height/$scale and saves valid JSON',
        (tester) async {
          final group = draft(addon: addon);
          addTearDown(group.dispose);
          final before = group.toJson(45);
          await open(tester, group, width: width, height: height, scale: scale);
          expect(find.byType(DraggableScrollableSheet), findsOneWidget);
          expect(
            find.byKey(const ValueKey('option-sheet-save')),
            findsOneWidget,
          );
          await capture(tester, 'sheet-$addon-${width.toInt()}');
          if (addon) {
            await tap(tester, 'option-sheet-max-plus');
            await tap(tester, 'option-sheet-max-plus');
            expect(find.text('Add-ons · Up to 2'), findsOneWidget);
            await tap(tester, 'option-sheet-max-minus');
            await tap(tester, 'option-sheet-max-minus');
            expect(find.text('Add-ons · Choose any'), findsOneWidget);
          }
          await tap(tester, 'option-sheet-save');
          expect(result?.group?.toJson(45), before);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }

  testWidgets(
    'add-ons keep controls below options and clear hidden Max picks',
    (tester) async {
      final group = draft(addon: true)..maxChoices.text = '2';
      addTearDown(group.dispose);
      await open(tester, group, isNew: true, width: 360);
      expect(find.byKey(const ValueKey('option-sheet-delete')), findsNothing);
      expect(find.byKey(const ValueKey('option-sheet-close')), findsOneWidget);
      await expectOrder(tester, [
        find.byKey(const ValueKey('option-sheet-name')),
        find.text('Extras options'),
        find.byKey(const ValueKey('option-sheet-0-name')),
        find.byKey(const ValueKey('option-sheet-1-name')),
        find.byKey(const ValueKey('option-sheet-add-option')),
        find.byKey(const ValueKey('option-sheet-required')),
        find.text('Max picks'),
        find.text('No stock needed. Buyers can always add these extras.'),
      ]);
      expect(find.text('Stock not tracked'), findsNothing);
      expect(find.text('How many extras one buyer can add.'), findsNothing);
      expect(find.text('Buyer rules'), findsNothing);
      expect(find.text('Required'), findsOneWidget);
      expect(find.text('Buyers can skip "Extras".'), findsOneWidget);
      final required = find.byKey(const ValueKey('option-sheet-required'));
      await reveal(tester, required);
      expectRequiredMeaning(tester, 'Required. Buyers can skip "Extras".');
      await capture(tester, 'addon-buyer-rules');
      await tap(tester, 'option-sheet-required');
      expect(group.required, isTrue);
      await tap(tester, 'option-sheet-1-remove');
      expect(group.maxChoices.text, isEmpty);
      await reveal(
        tester,
        find.text('Buyers must add at least one from "Extras".'),
      );
      expectRequiredMeaning(
        tester,
        'Required. Buyers must add at least one from "Extras".',
      );
      expect(find.text('Max picks'), findsNothing);
      expect(find.byKey(const ValueKey('option-sheet-max-plus')), findsNothing);
      await capture(tester, 'addon-single-buyer-rules');
      await tap(tester, 'option-sheet-add-option');
      await reveal(tester, find.text('Max picks'));
      expect(find.text('No limit'), findsOneWidget);
      await tap(tester, 'option-sheet-1-remove');
      await tap(tester, 'option-sheet-save');
      expect(result?.group?.toJson(45).containsKey('max_select'), isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'editing shows plain header close button and bottom labelled delete button with confirmation',
    (tester) async {
      final group = draft(addon: true);
      group.name.text = List.filled(60, 'W').join();
      addTearDown(group.dispose);
      await open(tester, group, width: 360);
      final deleteButton = find.byKey(const ValueKey('option-sheet-delete'));
      final cancel = find.byKey(const ValueKey('option-sheet-cancel'));
      final save = find.byKey(const ValueKey('option-sheet-save'));
      final close = find.byKey(const ValueKey('option-sheet-close'));
      final closeStyle = tester.widget<IconButton>(close).style!;
      expect(closeStyle.fixedSize!.resolve({}), const Size(44, 44));
      expect(closeStyle.backgroundColor?.resolve({}), isNull);
      expect(closeStyle.foregroundColor!.resolve({}), const Color(0xFF1A1851));
      expect(closeStyle.side?.resolve({})?.width ?? 0, 0);
      final closeWrapper = tester.getRect(
        find
            .ancestor(
              of: close,
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is SizedBox &&
                    widget.width == 44 &&
                    widget.height == 44,
              ),
            )
            .first,
      );
      expect(closeWrapper.size, const Size(44, 44));
      expect(closeWrapper.right, closeTo(360 - 8, 1));
      final headerRow = find
          .ancestor(of: close, matching: find.byType(Row))
          .first;
      expect(
        find.descendant(of: headerRow, matching: find.byType(IconButton)),
        findsOneWidget,
      );
      final title = tester.widget<Text>(find.text('Edit ${group.name.text}'));
      expect(title.maxLines, 1);
      expect(title.overflow, TextOverflow.ellipsis);
      final scrollable = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        deleteButton,
        150,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(deleteButton, findsOneWidget);
      final deleteStyle = tester.widget<TextButton>(deleteButton).style!;
      expect(deleteStyle.foregroundColor!.resolve({}), ProductFormStyle.navy);
      final deleteLabel = tester.widget<Text>(
        find.text('Delete "${group.name.text}" Group'),
      );
      expect(deleteLabel.maxLines, 1);
      expect(deleteLabel.overflow, TextOverflow.ellipsis);
      final deleteRect = tester.getRect(deleteButton);
      final cancelRect = tester.getRect(cancel);
      final saveRect = tester.getRect(save);
      expect(deleteRect.right, lessThanOrEqualTo(360));
      expect(deleteRect.bottom, lessThanOrEqualTo(cancelRect.top));
      expect(cancelRect.right, lessThan(saveRect.left));
      expect(tester.takeException(), isNull);
      await tap(tester, 'option-sheet-delete');
      expect(find.text('Delete "${group.name.text}"?'), findsOneWidget);
      await tester.tap(find.text('Keep Editing'));
      await tester.pumpAndSettle();
      expect(deleteButton, findsOneWidget);
      expect(result, isNull);
      await tap(tester, 'option-sheet-delete');
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(result?.deleted, isTrue);
      expect(find.byKey(const ValueKey('option-sheet-save')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('variant Add Option is left-aligned without add-on help', (
    tester,
  ) async {
    final group = draft();
    addTearDown(group.dispose);
    await open(tester, group, width: 360);
    await expectOrder(tester, [
      find.byKey(const ValueKey('option-sheet-name')),
      find.text('Size options'),
      find.text('Enter the full price of each option.'),
      find.byKey(const ValueKey('option-sheet-0-name')),
      find.byKey(const ValueKey('option-sheet-1-name')),
      find.byKey(const ValueKey('option-sheet-add-option')),
      find.byKey(const ValueKey('option-sheet-required')),
    ]);
    expectRequiredMeaning(
      tester,
      'Required. Buyers must choose from "Size" first.',
    );
    expect(
      find.text('Buyer must choose one before adding to cart.'),
      findsNothing,
    );
    expect(find.text('Max picks'), findsNothing);
    await capture(tester, 'variant-buyer-rules');
    expect(find.textContaining("Add-ons don't use stock"), findsNothing);
    expect(find.text('Stock not tracked'), findsNothing);
    final add = find.byKey(const ValueKey('option-sheet-add-option'));
    await reveal(tester, add);
    final listLeft = tester.getTopLeft(find.byType(ListView)).dx;
    expect(tester.getTopLeft(add).dx, closeTo(listLeft + 16, 1));
    await reveal(tester, find.byKey(const ValueKey('option-sheet-delete')));
    expect(find.byKey(const ValueKey('option-sheet-delete')), findsOneWidget);
    await tap(tester, 'option-sheet-1-remove');
    expect(find.byKey(const ValueKey('option-sheet-0-remove')), findsNothing);
    await tap(tester, 'option-sheet-add-option');
    expect(find.byKey(const ValueKey('option-sheet-0-remove')), findsOneWidget);
    expect(find.byKey(const ValueKey('option-sheet-1-remove')), findsOneWidget);
    await tap(tester, 'option-sheet-1-remove');
    expect(find.byKey(const ValueKey('option-sheet-0-remove')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'sheet shows short variant help and accepts a cheaper full price',
    (tester) async {
      final group = draft();
      addTearDown(group.dispose);
      await open(tester, group);
      expect(find.text('Enter the full price of each option.'), findsOneWidget);
      expect(
        find.textContaining('the selling price will lower to match.'),
        findsNothing,
      );
      final price = find.byKey(const ValueKey('option-sheet-1-price'));
      await tester.ensureVisible(price);
      await tester.enterText(price, '20.00');
      await tap(tester, 'option-sheet-save');
      expect(result?.group, same(group));
      expect(group.toJson(20)['options'], [
        {
          'name': 'Regular',
          'extra_price': '25.00',
          'stock': 20,
          'low_stock_threshold': 5,
        },
        {
          'name': 'Large',
          'extra_price': '0.00',
          'stock': 10,
          'low_stock_threshold': 5,
        },
      ]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'invalid price shows once on Save and while typing; removing another option does not duplicate it',
    (tester) async {
      final group = draft();
      addTearDown(group.dispose);
      await open(tester, group);
      final price = find.byKey(const ValueKey('option-sheet-0-price'));
      const message = 'Enter a price of 0 or more with up to 2 decimal places.';
      for (final raw in ['', '-1', '0.001', 'NaN']) {
        await tester.ensureVisible(price);
        await tester.enterText(price, raw);
        await tap(tester, 'option-sheet-save');
        expect(find.text(message), findsOneWidget);
        expect(find.byKey(const ValueKey('option-sheet-save')), findsOneWidget);
      }
      await tap(tester, 'option-sheet-1-remove');
      expect(find.text(message), findsOneWidget);
      await tester.ensureVisible(price);
      await tester.enterText(price, '20');
      await tester.pumpAndSettle();
      expect(find.text(message), findsNothing);
      await tap(tester, 'option-sheet-save');
      expect(result?.group, same(group));
      expect(tester.takeException(), isNull);
    },
  );

  for (final (width, height, scale) in [
    (280.0, 844.0, 2.0),
    (320.0, 844.0, 1.3),
    (375.0, 812.0, 1.0),
    (390.0, 844.0, 1.0),
    (640.0, 900.0, 1.0),
    (844.0, 390.0, 1.0),
  ]) {
    for (final addon in [false, true]) {
      testWidgets(
        'discard confirmation fits $width/$height/$scale addon=$addon',
        (tester) async {
          final group = draft(addon: addon);
          addTearDown(group.dispose);
          await open(tester, group, width: width, height: height, scale: scale);
          await tester.enterText(
            find.byKey(const ValueKey('option-sheet-name')),
            'Changed',
          );
          await tester.pumpAndSettle();
          await tap(tester, 'option-sheet-close');
          final dialog = find.byKey(const ValueKey('option-discard-dialog'));
          final keep = find.byKey(const ValueKey('option-discard-keep'));
          final discard = find.byKey(const ValueKey('option-discard-confirm'));
          expect(dialog, findsOneWidget);
          expect(
            find.descendant(
              of: dialog,
              matching: find.byIcon(Icons.warning_amber_rounded),
            ),
            findsOneWidget,
          );
          expect(find.text('Discard Changes?'), findsOneWidget);
          expect(
            find.text(
              'Your unsaved changes to this option group will be lost.',
            ),
            findsOneWidget,
          );
          final keepStyle = tester.widget<OutlinedButton>(keep).style!;
          final discardStyle = tester.widget<FilledButton>(discard).style!;
          expect(keepStyle.foregroundColor!.resolve({}), ProductFormStyle.navy);
          expect(
            discardStyle.backgroundColor!.resolve({}),
            const Color(0xFFB42318),
          );
          expect(discardStyle.foregroundColor!.resolve({}), Colors.white);
          expect(
            tester.getSize(keep).width,
            closeTo(tester.getSize(discard).width, 1),
          );
          expect(tester.getSize(keep).height, greaterThanOrEqualTo(48));
          expect(tester.getSize(discard).height, greaterThanOrEqualTo(48));
          expect(tester.getRect(dialog).left, greaterThanOrEqualTo(0));
          expect(tester.getRect(dialog).right, lessThanOrEqualTo(width));
          await tester.ensureVisible(keep);
          await tester.pumpAndSettle();
          await tester.tap(keep);
          await tester.pumpAndSettle();
          expect(dialog, findsNothing);
          expect(group.name.text, 'Changed');
          await tap(tester, 'option-sheet-cancel');
          await tester.ensureVisible(discard);
          await tester.pumpAndSettle();
          await tester.tap(discard);
          await tester.pumpAndSettle();
          expect(result, isNull);
          expect(find.byKey(const ValueKey('option-sheet-save')), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'dirty Close, Android Back and Cancel confirm discard; outside tap keeps sheet',
    (tester) async {
      final group = draft();
      addTearDown(group.dispose);
      await open(tester, group);
      await tester.enterText(
        find.byKey(const ValueKey('option-sheet-name')),
        'Changed',
      );
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('option-sheet-save')), findsOneWidget);
      await tap(tester, 'option-sheet-close');
      expect(find.text('Discard Changes?'), findsOneWidget);
      await tester.tap(find.text('Keep Editing'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Discard Changes?'), findsOneWidget);
      await tester.tap(find.text('Keep Editing'));
      await tester.pumpAndSettle();
      await tap(tester, 'option-sheet-cancel');
      expect(find.text('Discard Changes?'), findsOneWidget);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('option-sheet-save')), findsNothing);
      expect(result, isNull);
    },
  );

  for (final (width, scale) in [(360.0, 1.0), (280.0, 2.0)]) {
    testWidgets('saved summaries without buyer preview fit $width/$scale', (
      tester,
    ) async {
      final variant = draft(),
          addon = draft(addon: true)..maxChoices.text = '2';
      addTearDown(variant.dispose);
      addTearDown(addon.dispose);
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      ProductOptionGroupDraft? edited;
      await tester.pumpWidget(
        RepaintBoundary(
          key: captureKey,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              fontFamily: 'Inter',
              scaffoldBackgroundColor: Colors.white,
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: ProductOptionsFields(
                    groups: [variant, addon],
                    basePrice: '45',
                    onAdd: (_) {},
                    onEdit: (group) => edited = group,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Variant · Choose 1'), findsOneWidget);
      expect(find.text('Add-ons · Up to 2'), findsOneWidget);
      expect(find.textContaining('Price from'), findsNothing);
      expect(find.textContaining('Buyer sees:'), findsNothing);
      await capture(tester, 'summary-${width.toInt()}');
      await tester.tap(find.text('Size'));
      expect(edited, same(variant));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'duplicate names block Save; removing option caps maximum; last cannot be removed',
    (tester) async {
      final group = draft(addon: true)..maxChoices.text = '2';
      addTearDown(group.dispose);
      await open(tester, group, otherNames: {'extras'});
      await tap(tester, 'option-sheet-save');
      expect(find.text('Another group already uses this name'), findsOneWidget);
      await tap(tester, 'option-sheet-1-remove');
      expect(group.maxChoices.text, isEmpty);
      expect(find.byKey(const ValueKey('option-sheet-0-remove')), findsNothing);
      await tap(tester, 'option-sheet-add-option');
      expect(
        find.byKey(const ValueKey('option-sheet-0-remove')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('option-sheet-1-remove')),
        findsOneWidget,
      );
      await tap(tester, 'option-sheet-1-remove');
      expect(find.byKey(const ValueKey('option-sheet-0-remove')), findsNothing);
      await tap(tester, 'option-sheet-close');
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
    },
  );

  for (final (width, height, scale) in [
    (280.0, 844.0, 2.0),
    (320.0, 844.0, 1.3),
    (375.0, 812.0, 1.0),
    (390.0, 844.0, 1.0),
    (640.0, 900.0, 1.0),
    (844.0, 390.0, 1.0),
  ]) {
    for (final addon in [false, true]) {
      testWidgets(
        'option editor keyboard footer $width/$height/$scale addon=$addon',
        (tester) async {
          final group = draft(addon: addon);
          addTearDown(group.dispose);
          await open(tester, group, width: width, height: height, scale: scale);
          final save = find.byKey(const ValueKey('option-sheet-save'));
          final cancel = find.byKey(const ValueKey('option-sheet-cancel'));
          final before = tester.getRect(save);
          final inset = height < 500 ? 100.0 : 280.0;
          tester.view.viewInsets = FakeViewPadding(bottom: inset);
          await tester.pumpAndSettle();
          expect(
            tester.getRect(save).bottom,
            lessThanOrEqualTo(height - inset),
          );
          expect(
            tester.getRect(cancel).bottom,
            lessThanOrEqualTo(height - inset),
          );
          expect(tester.getRect(save).top, greaterThanOrEqualTo(0));
          expect(tester.takeException(), isNull);
          tester.view.resetViewInsets();
          await tester.pumpAndSettle();
          expect(tester.getRect(save).bottom, closeTo(before.bottom, 1));
          await tap(tester, 'option-sheet-cancel');
        },
      );
    }
  }

  testWidgets(
    'sheet resizes without dismissal and footer remains above keyboard',
    (tester) async {
      final group = draft();
      addTearDown(group.dispose);
      await open(tester, group);
      final before = tester.getSize(find.byType(Form));
      await tester.drag(
        find.byKey(const ValueKey('option-sheet-handle')),
        const Offset(0, 120),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(Form)).height, lessThan(before.height));
      await tester.drag(find.byType(ListView), const Offset(0, -220));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('option-sheet-save')), findsOneWidget);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      final save = tester.getRect(
        find.byKey(const ValueKey('option-sheet-save')),
      );
      expect(save.bottom, lessThanOrEqualTo(844 - 300));
      expect(save.top, greaterThan(0));
      await capture(tester, 'sheet-keyboard');
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await tap(tester, 'option-sheet-cancel');
    },
  );

  testWidgets(
    'group-related labels track group name live, fall back when empty, and ellipsize long names on 360px',
    (tester) async {
      final variant = ProductOptionGroupDraft(
        isAddon: false,
        basePrice: '45.00',
        threshold: 5,
      );
      addTearDown(variant.dispose);
      await open(tester, variant, isNew: true, width: 360);
      expect(find.text('New variant'), findsOneWidget);
      expect(find.text('Options'), findsOneWidget);
      expect(find.text('Add Option'), findsOneWidget);
      expect(find.text('Required'), findsOneWidget);
      expect(find.text('Buyers must choose one first.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('option-sheet-name')),
        'Ice Level',
      );
      await tester.pumpAndSettle();
      expect(find.text('New Ice Level'), findsOneWidget);
      expect(find.text('Ice Level options'), findsOneWidget);
      expect(find.text('Add Ice Level Option'), findsOneWidget);
      expect(
        find.text('Buyers must choose from "Ice Level" first.'),
        findsOneWidget,
      );

      await tap(tester, 'option-sheet-required');
      expect(find.text('Buyers can skip "Ice Level".'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('option-sheet-name')),
        'Choice of Drink and Dessert',
      );
      await tester.pumpAndSettle();
      final longTitle = tester.widget<Text>(
        find.text('New Choice of Drink and Dessert'),
      );
      expect(longTitle.maxLines, 1);
      expect(longTitle.overflow, TextOverflow.ellipsis);
      final addText = tester.widget<Text>(
        find.text('Add Choice of Drink and Dessert Option'),
      );
      expect(addText.maxLines, 1);
      expect(addText.overflow, TextOverflow.ellipsis);
      expect(
        tester
            .getRect(find.byKey(const ValueKey('option-sheet-add-option')))
            .right,
        lessThanOrEqualTo(360),
      );
      expect(tester.takeException(), isNull);
      await tap(tester, 'option-sheet-cancel');
      expect(find.text('Discard Changes?'), findsOneWidget);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();

      final addon = ProductOptionGroupDraft(
        isAddon: true,
        basePrice: '45.00',
        threshold: 5,
      );
      addTearDown(addon.dispose);
      await open(tester, addon, isNew: true, width: 360);
      expect(find.text('New add-ons'), findsOneWidget);
      expect(find.text('Buyers can skip this.'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('option-sheet-name')),
        'Extras',
      );
      await tester.pumpAndSettle();
      expect(find.text('Buyers can skip "Extras".'), findsOneWidget);
      await tap(tester, 'option-sheet-required');
      expect(
        find.text('Buyers must add at least one from "Extras".'),
        findsOneWidget,
      );
      await tap(tester, 'option-sheet-cancel');
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();

      final existing = draft();
      addTearDown(existing.dispose);
      await open(tester, existing, isNew: false, width: 360);
      expect(find.text('Edit Size'), findsOneWidget);
      final existingClose = find.byKey(const ValueKey('option-sheet-close'));
      final existingHeaderRow = find
          .ancestor(of: existingClose, matching: find.byType(Row))
          .first;
      expect(
        find.descendant(
          of: existingHeaderRow,
          matching: find.byType(IconButton),
        ),
        findsOneWidget,
      );
      final existingScrollable = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      final existingDelete = find.byKey(const ValueKey('option-sheet-delete'));
      await tester.scrollUntilVisible(
        existingDelete,
        150,
        scrollable: existingScrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('Delete "Size" Group'), findsOneWidget);
      await tap(tester, 'option-sheet-delete');
      expect(find.text('Delete "Size"?'), findsOneWidget);
      expect(
        find.text('Buyers will no longer see this group.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Keep Editing'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('option-sheet-0-name')),
        'Small',
      );
      await tester.pumpAndSettle();
      await tap(tester, 'option-sheet-cancel');
      expect(find.text('Discard Changes?'), findsOneWidget);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'group name and option name capitalize first letter in both variants and add-ons',
    (tester) async {
      TextField innerField(String key) => tester.widget<TextField>(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(TextField),
        ),
      );

      for (final addon in [false, true]) {
        final g = ProductOptionGroupDraft(
          isAddon: addon,
          basePrice: '50.00',
          threshold: 5,
        );
        addTearDown(g.dispose);
        await open(tester, g, isNew: true, width: 360);

        expect(
          innerField('option-sheet-name').textCapitalization,
          TextCapitalization.sentences,
        );
        expect(
          innerField('option-sheet-0-name').textCapitalization,
          TextCapitalization.sentences,
        );
        expect(
          innerField('option-sheet-0-price').textCapitalization,
          TextCapitalization.none,
        );
        if (!addon) {
          expect(
            innerField('option-sheet-0-stock').textCapitalization,
            TextCapitalization.none,
          );
        }

        await tester.enterText(
          find.byKey(const ValueKey('option-sheet-name')),
          addon ? 'extras' : 'size',
        );
        await tester.enterText(
          find.byKey(const ValueKey('option-sheet-0-name')),
          addon ? 'extra rice' : 'medium',
        );
        await tester.pumpAndSettle();

        expect(g.name.text, addon ? 'Extras' : 'Size');
        expect(g.options.first.name.text, addon ? 'Extra rice' : 'Medium');
        expect(find.text(addon ? 'New Extras' : 'New Size'), findsOneWidget);
        expect(
          find.text(addon ? 'Extras options' : 'Size options'),
          findsOneWidget,
        );

        await tap(tester, 'option-sheet-cancel');
        await tester.tap(find.text('Discard'));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    },
  );
}
