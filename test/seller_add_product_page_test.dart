import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:campushub/module_app/models/product_customization.dart';

import 'package:campushub/module_app/config/api_config.dart';
import 'package:campushub/module_app/screens/products_screen.dart';
import 'package:campushub/module_app/screens/seller_add_product_page.dart';
import 'package:campushub/module_app/services/seller_application_service.dart';
import 'package:campushub/module_app/widgets/common/success_burst.dart';
import 'package:campushub/module_app/widgets/seller/product_inventory_fields.dart';
import 'package:campushub/module_app/widgets/seller/product_options_fields.dart';
import 'package:campushub/module_app/widgets/product_image.dart';
import 'package:campushub/module_app/widgets/seller/product_expiry_field.dart';
import 'package:campushub/module_app/widgets/seller/product_tag_input.dart';
import 'package:campushub/module_app/widgets/seller/product_upload_icon.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProductTestPicker extends ImagePickerPlatform {
  XFile? file;
  List<XFile>? files;
  int singleCalls = 0;
  Object? failure;
  Object? singleFailure;
  final sources = <ImageSource>[];
  final singleWidths = <double?>[];
  final limits = <int?>[];
  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    singleCalls++;
    sources.add(source);
    final error = singleFailure;
    if (error != null) throw error;
    expect(
      source == ImageSource.gallery || source == ImageSource.camera,
      isTrue,
    );
    expect(options.maxWidth == 1280 || options.maxWidth == 800, isTrue);
    if (options.maxWidth == 800) {
      expect(options.maxHeight, 800);
      expect(options.imageQuality, 80);
    }
    singleWidths.add(options.maxWidth);
    expect(options.requestFullMetadata, isFalse);
    return file;
  }

  @override
  Future<List<XFile>> getMultiImageWithOptions({
    MultiImagePickerOptions options = const MultiImagePickerOptions(),
  }) async {
    final error = failure;
    if (error != null) throw error;
    expect(options.imageOptions.maxWidth, 1280);
    expect(options.imageOptions.requestFullMetadata, isFalse);
    limits.add(options.limit);
    return files ?? (file == null ? [] : [file!]);
  }
}

class _FakeReviewSellerService extends SellerApplicationService {
  _FakeReviewSellerService(this.onProducts);

  final Future<List<Map<String, dynamic>>> Function(int call) onProducts;
  int calls = 0;

  @override
  Future<List<Map<String, dynamic>>> products() {
    calls++;
    return onProducts(calls);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final captureKey = GlobalKey();
  final reviewDir = kIsWeb
      ? null
      : Platform.environment['PRODUCT_FORM_REVIEW_DIR'];
  late ImagePickerPlatform originalPicker;
  late ProductTestPicker picker;
  final png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAAALSURBVBhXY2AAAgAABQABqtXIUQAAAABJRU5ErkJggg==',
  );
  final jpeg = base64Decode(
    '/9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAMCAgMCAgMDAwMEAwMEBQgFBQQEBQoHBwYIDAoMDAsKCwsNDhIQDQ4RDgsLEBYQERMUFRUVDA8XGBYUGBIUFRT/2wBDAQMEBAUEBQkFBQkUDQsNFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBT/wAARCAABAAEDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD9U6KKKAP/2Q==',
  );
  bool? result;
  String? confirmationDestination;

  String successResponse({int? batches, String status = 'pending'}) =>
      jsonEncode({
        'product': {
          'id': 71,
          'name': 'Confirmed server product',
          'price': '35.75',
          'category': 'Snacks',
          'approval_status': status,
          'images': ['data:image/png;base64,${base64Encode(png)}'],
        },
        'initial_batches_saved': ?batches,
      });

  setUpAll(() async {
    // Browser photo checks do not need native screenshot font registration.
    if (kIsWeb) return;
    // Layout checks must use the app's bundled font, not Flutter's square
    // placeholder glyphs, even when no screenshot directory is requested.
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/inter/InterVariable.ttf'))).load();
    if (reviewDir != null) {
      final loader = FontLoader('Poppins');
      for (final face in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        loader.addFont(
          rootBundle.load('assets/fonts/poppins/Poppins-$face.ttf'),
        );
      }
      await loader.load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      await (FontLoader('packages/lucide_icons/Lucide')..addFont(
            rootBundle.load('packages/lucide_icons/assets/lucide.ttf'),
          ))
          .load();
      final sdkRoot = Platform.environment['FLUTTER_ROOT'];
      if (sdkRoot != null) {
        final font = File(
          '$sdkRoot/bin/cache/artifacts/material_fonts/roboto-regular.ttf',
        ).readAsBytesSync();
        await (FontLoader(
          'Roboto',
        )..addFont(Future.value(ByteData.sublistView(font)))).load();
      }
    }
  });

  setUp(() {
    result = null;
    confirmationDestination = null;
    originalPicker = ImagePickerPlatform.instance;
    picker = ProductTestPicker();
    ImagePickerPlatform.instance = picker;
    SharedPreferences.setMockInitialValues({
      'campushub_chat_token': 'test-seller-token',
    });
    ApiConfig.recordWorkingBaseUrl('http://localhost:8000');
  });
  tearDown(() => ImagePickerPlatform.instance = originalPicker);

  // A saved seller default keeps the existing submit flows free of the
  // first-time pickup sheet; pass '' to test that sheet.
  http.Response status({
    bool approved = true,
    List<String> categories = const ['School Supplies', 'Snacks'],
    String defaultPickupSpot = 'CITC Building Lobby',
  }) => http.Response(
    jsonEncode({
      'is_approved_seller': approved,
      'categories': categories,
      'default_pickup_spot': defaultPickupSpot,
    }),
    200,
  );

  Future<void> open(
    WidgetTester tester, {
    double width = 390,
    double height = 844,
    double scale = 1,
    ThemeData? surroundingTheme,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: captureKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme:
              surroundingTheme ??
              ThemeData(fontFamilyFallback: const ['Roboto']),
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
                  result = await ProductsScreen.showAddProductPage(
                    context,
                    onViewProducts: () => confirmationDestination = 'products',
                    onBackHome: () => confirmationDestination = 'home',
                  );
                },
                child: const Text('Open form'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open form'));
    await tester.pumpAndSettle();
  }

  Future<void> field(WidgetTester tester, String key, String value) async {
    final finder = find.byKey(ValueKey(key));
    await tester.ensureVisible(finder);
    await tester.enterText(finder, value);
    await tester.pump();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    if ((key == 'inventory-fifo' || key == 'batch-inventory-info') &&
        find
            .byKey(const ValueKey('more-stock-options'))
            .evaluate()
            .isNotEmpty) {
      await tapKey(tester, 'more-stock-options');
    }
    final finder = find.byKey(ValueKey(key));
    await tester.pumpAndSettle();
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    final target = key == 'inventory-simple' || key == 'inventory-fifo'
        ? find.descendant(of: finder, matching: find.byType(Radio<String>))
        : finder;
    if (key == 'add-product-image' ||
        key.startsWith('replace-product-image-')) {
      // First-frame decoding uses the engine outside the fake test clock.
      await tester.tap(target);
      await tester.pumpAndSettle();
      final galleryOption = find.byKey(
        const ValueKey('product-photo-source-gallery'),
      );
      if (galleryOption.evaluate().isNotEmpty) {
        await tester.runAsync(() async {
          await tester.tap(galleryOption);
          for (var i = 0; i < 250; i++) {
            await tester.pump();
            if (find.text('Opening photos…').evaluate().isEmpty) break;
            await Future<void>.delayed(const Duration(milliseconds: 20));
          }
        });
      }
      expect(find.text('Opening photos…'), findsNothing);
    } else {
      await tester.tap(target);
    }
    await tester.pumpAndSettle();
  }

  Future<void> batchDate(WidgetTester tester, int number) async {
    await tapKey(tester, 'batch-date-$number');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  Future<void> category(WidgetTester tester, String label) async {
    tester.testTextInput.hide();
    final finder = find.byKey(const ValueKey('product-category'));
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  Future<void> next(WidgetTester tester, {bool skipOptions = true}) async {
    // Other workflow checks supply the newly required image before advancing.
    // Empty-image validation is exercised directly in the cover lifecycle test.
    if (find.byKey(const ValueKey('add-product-image')).evaluate().isNotEmpty &&
        find.text('0 of 6').evaluate().isNotEmpty) {
      final previous = picker.files;
      picker.files = [XFile.fromData(png, name: 'required-photo.png')];
      await tapKey(tester, 'add-product-image');
      picker.files = previous;
    }
    await tapKey(tester, 'continue-product');
    // Legacy simple-product workflows intentionally skip the optional step.
    if (skipOptions && find.text('Options (Optional)').evaluate().isNotEmpty) {
      await tapKey(tester, 'continue-product');
    }
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    if (find.text('Options (Optional)').evaluate().isNotEmpty) {
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }
  }

  void expectStep(WidgetTester tester, int step) {
    expect(find.byType(BackButton), findsOneWidget);
    final navigation = find.byKey(const ValueKey('product-form-navigation'));
    final primary = find.descendant(
      of: navigation,
      matching: find.byType(FilledButton),
    );
    expect(primary, findsOneWidget);
    expect(
      find.descendant(of: navigation, matching: find.byType(OutlinedButton)),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('options-back')), findsNothing);
    expect(
      tester.getSize(primary).width,
      closeTo(tester.getSize(navigation).width - 32, 1),
    );
    expect(find.text('Step $step of 5'), findsNothing);
    expect(find.byKey(const ValueKey('product-step-progress')), findsNothing);
    expect(find.byKey(const ValueKey('product-step-label')), findsNothing);
    expect(find.byKey(const ValueKey('product-step-gradient')), findsNothing);
    expect(find.byKey(const ValueKey('product-step-timeline')), findsOneWidget);
    const stepLabels = [
      'Details',
      'Price & Stock',
      'Options',
      'Photos',
      'Review',
    ];
    for (var i = 0; i < stepLabels.length; i++) {
      final item = find.byKey(ValueKey('product-step-$i'));
      expect(item, findsOneWidget);
      expect(
        find.descendant(of: item, matching: find.text(stepLabels[i])),
        findsOneWidget,
      );
      expect(
        find.descendant(of: item, matching: find.text('${i + 1}')),
        findsOneWidget,
      );
      final number = tester.widget<Text>(
        find.descendant(of: item, matching: find.text('${i + 1}')),
      );
      if (i < step) expect(number.style?.color, Colors.white);
    }
    expect(
      find.text('Product Details'),
      step == 1 ? findsOneWidget : findsNothing,
    );
    expect(
      find.text('Price & Stock'),
      findsNWidgets(step == 2 || step == 5 ? 2 : 1),
    );
    expect(
      find.text('Product Photos'),
      step == 4 || step == 5 ? findsOneWidget : findsNothing,
    );
    expect(find.text('Review'), findsNWidgets(step == 5 ? 2 : 1));
    expect(find.byKey(const ValueKey('back-product-step')), findsNothing);
    if (step == 5) {
      expect(find.text('Back'), findsNothing);
      expect(find.byTooltip('Back to Upload Images'), findsNothing);
    }
    expect(
      find.byKey(const ValueKey('submit-product')),
      step == 5 ? findsOneWidget : findsNothing,
    );
    expect(
      find.byKey(const ValueKey('continue-product')),
      step == 5 ? findsNothing : findsOneWidget,
    );
  }

  Future<void> information(
    WidgetTester tester, {
    String selected = 'School Supplies',
  }) async {
    await field(tester, 'product-name', 'Test Notebook');
    await category(tester, selected);
    await field(tester, 'product-description', 'A test-only ruled notebook.');
    await field(tester, 'product-tags', 'school, local');
    await next(tester);
    expectStep(tester, 2);
  }

  Future<void> inventory(WidgetTester tester, {String quantity = '9'}) async {
    await field(tester, 'product-price', '25.50');
    await field(tester, 'product-quantity', quantity);
    await next(tester);
    expectStep(tester, 4);
  }

  Future<void> review(WidgetTester tester) async {
    await information(tester, selected: 'Snacks');
    await inventory(tester);
    await next(tester);
    expectStep(tester, 5);
  }

  Future<void> submit(
    WidgetTester tester, {
    bool waitForResponse = true,
  }) async {
    tester.testTextInput.hide();
    final agree = find.byKey(const ValueKey('review-agree-checkbox'));
    if (agree.evaluate().isNotEmpty &&
        tester.widget<Checkbox>(agree).value != true) {
      await tapKey(tester, 'review-agree-checkbox');
    }
    final button = find.byKey(const ValueKey('submit-product'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    if (!waitForResponse) {
      await tester.pump();
      return;
    }
    await tester.pumpAndSettle();
    // Existing workflow checks finish through the new explicit confirmation.
    if (find
        .byKey(const ValueKey('submitted-view-products'))
        .evaluate()
        .isNotEmpty) {
      await tapKey(tester, 'submitted-view-products');
    }
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (reviewDir == null) return;
    await tester.pumpAndSettle();
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(captureKey),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory(reviewDir).create(recursive: true);
        await File(
          '$reviewDir/$name.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    });
  }

  for (final selected in ['Gadgets', 'Desserts']) {
    testWidgets('$selected shows only the appropriate stock options', (
      tester,
    ) async {
      await http.runWithClient(
        () async {
          await open(tester);
          await information(tester, selected: selected);
          expect(
            find.byKey(const ValueKey('inventory-simple')),
            findsOneWidget,
          );
          expect(find.byKey(const ValueKey('inventory-fifo')), findsNothing);
          if (selected == 'Gadgets') {
            expect(find.text('More stock options ›'), findsNothing);
          } else {
            expect(find.text('More stock options ›'), findsOneWidget);
            await capture(tester, 'restock-options-collapsed');
            await tapKey(tester, 'more-stock-options');
            expect(find.text('Track by restock date'), findsOneWidget);
            expect(
              find.text(
                'Do you restock the same food on different days? Each batch keeps its '
                'own expiry date, and the oldest sells first.',
              ),
              findsOneWidget,
            );
            expect(find.text('More stock options ›'), findsNothing);
            expect(
              tester
                  .widget<Text>(
                    find.text(ProductInventorySelector.restockDescription),
                  )
                  .style!
                  .color,
              ProductFormStyle.ink,
            );
            await tapKey(tester, 'batch-inventory-info');
            expect(
              find.text(
                'Example: You fry 20 turon in the morning and 15 more in the afternoon. '
                'CampusHub sells the morning batch first and reminds you before each batch expires.',
              ),
              findsOneWidget,
            );
            await capture(tester, 'restock-turon-tooltip');
          }
          expect(tester.takeException(), isNull);
        },
        () => MockClient(
          (_) async => status(categories: const ['Gadgets', 'Desserts']),
        ),
      );
    });
  }

  for (final initial in ['simple', 'fifo']) {
    testWidgets('existing fifo is revealed and selected from initial $initial', (
      tester,
    ) async {
      String? changed;
      Widget selector(String value) => MaterialApp(
        home: Scaffold(
          body: ProductInventorySelector(
            value: value,
            onChanged: (value) => changed = value,
          ),
        ),
      );
      await tester.pumpWidget(selector(initial));
      if (initial == 'simple') {
        expect(find.byKey(const ValueKey('inventory-fifo')), findsNothing);
        // Simulate the parent loading an existing product without replacing State.
        await tester.pumpWidget(selector('fifo'));
      }
      expect(find.byKey(const ValueKey('inventory-simple')), findsOneWidget);
      expect(find.byKey(const ValueKey('inventory-fifo')), findsOneWidget);
      expect(find.byKey(const ValueKey('more-stock-options')), findsNothing);
      expect(
        tester
            .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
            .groupValue,
        'fifo',
      );
      expect(changed, isNull);
      await tester.tap(find.byKey(const ValueKey('inventory-simple')));
      expect(changed, 'simple');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'switching Desserts batches to Gadgets carries 20 into standard stock',
    (tester) async {
      Map<String, dynamic>? posted;
      await http.runWithClient(
        () async {
          await open(tester);
          await information(tester, selected: 'Desserts');
          await field(tester, 'product-price', '20');
          await field(tester, 'product-quantity', '99');
          await tapKey(tester, 'inventory-fifo');
          await field(tester, 'batch-quantity-1', '8');
          await tapKey(tester, 'add-product-batch');
          await field(tester, 'batch-quantity-2', '12');
          await back(tester);
          await category(tester, 'Gadgets');
          await next(tester);
          expect(find.byKey(const ValueKey('inventory-fifo')), findsNothing);
          expect(
            find.byKey(const ValueKey('more-stock-options')),
            findsNothing,
          );
          expect(
            tester
                .widget<TextFormField>(
                  find.byKey(const ValueKey('product-quantity')),
                )
                .controller!
                .text,
            '20',
          );
          expect(
            find.text('Restock-date tracking is for food items only.'),
            findsOneWidget,
          );
          expect(
            tester
                .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
                .groupValue,
            'simple',
          );
          await capture(tester, 'restock-category-converted');
          // An already-selected radio does not fire onChanged; the card does.
          await tester.ensureVisible(
            find.byKey(const ValueKey('inventory-simple')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Standard Stock'));
          await tester.pumpAndSettle();
          expect(
            find.text('Restock-date tracking is for food items only.'),
            findsNothing,
          );
          await next(tester);
          await next(tester);
          expect(find.text('Stock Method'), findsOneWidget);
          expect(find.text('Standard Stock'), findsOneWidget);
          expect(find.text('20 units'), findsOneWidget);
          await submit(tester);
          expect(posted?['inventory_method'], 'simple');
          expect(posted?['stock'], 20);
          expect(posted!.containsKey('initial_batches'), isFalse);
          expect(tester.takeException(), isNull);
        },
        () => MockClient((request) async {
          if (request.method == 'POST') {
            posted = jsonDecode(request.body);
            return http.Response(successResponse(), 201);
          }
          return status(categories: const ['Gadgets', 'Desserts']);
        }),
      );
    },
  );

  for (final (width, height, scale) in [
    (390.0, 844.0, 1.0),
    (375.0, 812.0, 1.0),
    (280.0, 844.0, 2.0),
    (320.0, 844.0, 1.3),
    (640.0, 900.0, 1.0),
    (844.0, 390.0, 1.0),
  ]) {
    testWidgets(
      'five active sections, left progress and right label fit $width/$height/$scale',
      (tester) async {
        var posts = 0;
        await http.runWithClient(
          () async {
            await open(tester, width: width, height: height, scale: scale);
            expectStep(tester, 1);
            expect(
              tester.widget<AppBar>(find.byType(AppBar)).centerTitle,
              isFalse,
            );
            final name = find.byKey(const ValueKey('product-name'));
            final nameField = tester.widget<TextField>(
              find.descendant(of: name, matching: find.byType(TextField)),
            );
            expect(nameField.maxLength, 150);
            expect(nameField.decoration!.counterText, '');
            expect(nameField.decoration!.hintText, 'Enter product name');
            expect(nameField.style!.fontFamily, 'Inter');
            final selectionTheme = Theme.of(
              tester.element(
                find.descendant(of: name, matching: find.byType(TextField)),
              ),
            ).textSelectionTheme;
            expect(selectionTheme.cursorColor, ProductFormStyle.navy);
            expect(selectionTheme.selectionHandleColor, ProductFormStyle.navy);
            expect(find.text('Continue'), findsOneWidget);
            expect(
              find.byWidgetPredicate(
                (widget) =>
                    widget is SingleChildScrollView &&
                    widget.scrollDirection == Axis.vertical,
              ),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('product-step-scroll')),
              width - 32 < 5 * 64 * scale ? findsOneWidget : findsNothing,
            );
            expect(
              find.byKey(const ValueKey('product-step-timeline')),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: find.byKey(const ValueKey('product-step-0')),
                matching: find.text('Details'),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: find.byKey(const ValueKey('product-step-0')),
                matching: find.text('1'),
              ),
              findsOneWidget,
            );
            expect(find.byKey(const ValueKey('product-price')), findsNothing);
            await capture(tester, 'step-1-${width.toInt()}');
            await information(tester);
            expectStep(tester, 2);
            expect(
              find.descendant(
                of: find.byKey(const ValueKey('product-step-0')),
                matching: find.text('1'),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: find.byKey(const ValueKey('product-step-1')),
                matching: find.text('2'),
              ),
              findsOneWidget,
            );
            await capture(tester, 'step-2-${width.toInt()}');
            await inventory(tester);
            await capture(tester, 'step-3-${width.toInt()}');
            await next(tester);
            expectStep(tester, 5);
            expect(find.text('Test Notebook'), findsOneWidget);
            expect(find.text('9 units'), findsOneWidget);
            await capture(tester, 'step-4-${width.toInt()}');
            await back(tester);
            expectStep(tester, 4);
            await back(tester);
            expect(
              tester
                  .widget<TextFormField>(
                    find.byKey(const ValueKey('product-quantity')),
                  )
                  .controller!
                  .text,
              '9',
            );
            await back(tester);
            expectStep(tester, 1);
            expect(
              tester
                  .widget<TextFormField>(
                    find.byKey(const ValueKey('product-name')),
                  )
                  .controller!
                  .text,
              'Test Notebook',
            );
            expect(
              find.byKey(const ValueKey('product-tag-school')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('product-tag-local')),
              findsOneWidget,
            );
            expect(posts, 0);
            expect(tester.takeException(), isNull);
          },
          () => MockClient((request) async {
            if (request.method == 'POST') posts++;
            return status();
          }),
        );
      },
    );
  }

  testWidgets(
    'each required step validates before Continue and never posts early',
    (tester) async {
      var posts = 0;
      await http.runWithClient(
        () async {
          await open(tester);
          await next(tester);
          expectStep(tester, 1);
          expect(find.text('Product name is required.'), findsOneWidget);
          expect(find.text('Category is required.'), findsOneWidget);
          expect(find.text('Description is required.'), findsOneWidget);
          await information(tester);
          for (final price in [
            '',
            '   ',
            '0',
            '-1',
            'NaN',
            'Infinity',
            '1.234',
          ]) {
            await field(tester, 'product-price', price);
            await next(tester);
            expectStep(tester, 2);
            expect(
              find.text(
                price.trim().isEmpty
                    ? 'Selling price is required.'
                    : 'Please enter a valid selling price.',
              ),
              findsOneWidget,
            );
          }
          await field(tester, 'product-price', '1.25');
          for (final quantity in ['', '   ', '-1', '1.5', '2147483648']) {
            await field(tester, 'product-quantity', quantity);
            await next(tester);
            expect(
              find.text(
                quantity.trim().isEmpty
                    ? 'Stock quantity is required.'
                    : 'Please enter a valid stock quantity.',
              ),
              findsOneWidget,
            );
          }
          await field(tester, 'product-quantity', '0');
          for (final threshold in ['', '   ', '-1', '1.5']) {
            await field(tester, 'product-low-stock-threshold', threshold);
            await next(tester);
            expectStep(tester, 2);
            expect(
              find.text(
                threshold.trim().isEmpty
                    ? 'Low stock threshold is required.'
                    : 'Enter a whole-number threshold of 0 or more.',
              ),
              findsOneWidget,
            );
          }
          await field(tester, 'product-low-stock-threshold', '0');
          await next(tester);
          expectStep(tester, 4);
          await next(tester);
          expect(find.text('0 units'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('review-product-image-0')),
            findsOneWidget,
          );
          expect(posts, 0);
        },
        () => MockClient((request) async {
          if (request.method == 'POST') posts++;
          return status();
        }),
      );
    },
  );

  testWidgets('keyboard, header Back and platform Back retain the same draft', (
    tester,
  ) async {
    await http.runWithClient(() async {
      await open(tester);
      await information(tester);
      await field(tester, 'product-price', '18.25');
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      await field(tester, 'product-quantity', '12');
      await capture(tester, 'inventory-keyboard');
      await back(tester);
      expectStep(tester, 1);
      tester.view.resetViewInsets();
      await next(tester);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('product-price')))
            .controller!
            .text,
        '18.25',
      );
      await next(tester);
      expectStep(tester, 4);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expectStep(tester, 3);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expectStep(tester, 2);
      expect(result, isNull);
      expect(tester.takeException(), isNull);
    }, () => MockClient((_) async => status()));
  });

  testWidgets(
    'batch drafts, dates, costs and method switches survive all five steps',
    (tester) async {
      Map<String, dynamic>? posted;
      await http.runWithClient(
        () async {
          await open(tester);
          await information(tester, selected: 'Snacks');
          await field(tester, 'product-price', '25.50');
          await field(tester, 'product-quantity', '9');
          await tapKey(tester, 'inventory-fifo');
          expect(find.byKey(const ValueKey('product-quantity')), findsNothing);
          await field(tester, 'batch-quantity-1', '3');
          await field(tester, 'batch-cost-1', '2.50');
          await batchDate(tester, 1);
          await tapKey(tester, 'add-product-batch');
          await field(tester, 'batch-quantity-2', '4');
          await batchDate(tester, 2);
          expect(find.text('Total Available Stock: 7 units'), findsOneWidget);
          await tapKey(tester, 'inventory-simple');
          expect(
            tester
                .widget<TextFormField>(
                  find.byKey(const ValueKey('product-quantity')),
                )
                .controller!
                .text,
            '9',
          );
          await tapKey(tester, 'inventory-fifo');
          await next(tester);
          await back(tester);
          expect(
            tester
                .widget<TextFormField>(
                  find.byKey(const ValueKey('batch-cost-1')),
                )
                .controller!
                .text,
            '2.50',
          );
          expect(
            tester
                .widget<TextFormField>(
                  find.byKey(const ValueKey('batch-quantity-2')),
                )
                .controller!
                .text,
            '4',
          );
          await tester.ensureVisible(
            find.byKey(const ValueKey('batch-date-1')),
          );
          await capture(tester, 'batch-step-2');
          await next(tester);
          await next(tester);
          expectStep(tester, 5);
          expect(find.text('7 units'), findsOneWidget);
          expect(find.text('Track by restock date'), findsOneWidget);
          await tapKey(tester, 'review-batches');
          expect(find.textContaining('Unit cost ₱2.50'), findsOneWidget);
          expect(posted, isNull);
          await capture(tester, 'batch-step-4');
          await submit(tester);
          await tester.pumpAndSettle();
          final today = ProductFormStyle.date(
            DateUtils.dateOnly(DateTime.now()),
          );
          expect(posted!['stock'], 7);
          expect(posted!['inventory_method'], 'fifo');
          expect(posted!['initial_batches'], [
            {'quantity': 3, 'received_date': today, 'unit_cost': '2.50'},
            {'quantity': 4, 'received_date': today},
          ]);
          expect(result, isTrue);
          expect(find.byType(SellerAddProductPage), findsNothing);
        },
        () => MockClient((request) async {
          if (request.method == 'GET' &&
              request.url.path == '/api/seller/products/submit/') {
            return http.Response(
              '{"capabilities":{"initial_batches":true}}',
              200,
            );
          }
          if (request.method == 'GET') return status();
          posted = jsonDecode(request.body);
          return http.Response(successResponse(batches: 2), 201);
        }),
      );
    },
  );

  testWidgets(
    'empty, invalid and missing-date batches block Continue and removal updates totals',
    (tester) async {
      await http.runWithClient(() async {
        await open(tester);
        await information(tester, selected: 'Snacks');
        await field(tester, 'product-price', '10');
        await tapKey(tester, 'inventory-fifo');
        for (final quantity in ['', '   ', '0', '-1', '1.5']) {
          await field(tester, 'batch-quantity-1', quantity);
          await next(tester);
          expectStep(tester, 2);
          expect(
            find.text(
              quantity.trim().isEmpty
                  ? 'Batch quantity is required.'
                  : 'Enter a whole-number batch quantity greater than 0.',
            ),
            findsOneWidget,
          );
        }
        await field(tester, 'batch-quantity-1', '3');
        await field(tester, 'batch-cost-1', '-1');
        await next(tester);
        expect(find.text('Date received is required.'), findsOneWidget);
        expect(
          find.text('Enter a unit cost of 0 or more, up to 2 decimal places.'),
          findsOneWidget,
        );
        await tapKey(tester, 'add-product-batch');
        await field(tester, 'batch-quantity-2', '5');
        await tapKey(tester, 'remove-batch-1');
        expect(find.text('Total Available Stock: 5 units'), findsOneWidget);
        expect(
          tester
              .widget<TextFormField>(
                find.byKey(const ValueKey('batch-quantity-1')),
              )
              .controller!
              .text,
          '5',
        );
        await tapKey(tester, 'remove-batch-1');
        await next(tester);
        expectStep(tester, 2);
        expect(
          find.byKey(const ValueKey('product-submit-error')),
          findsOneWidget,
        );
      }, () => MockClient((_) async => status()));
    },
  );

  for (final (width, scale) in [(280.0, 2.0), (390.0, 1.0)]) {
    testWidgets(
      'concise batch tooltip supports tap, long press, hover and outside dismissal at $width',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          await http.runWithClient(() async {
            await open(tester, width: width, scale: scale);
            await information(tester, selected: 'Snacks');
            await tapKey(tester, 'batch-inventory-info');
            expect(
              tester
                  .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
                  .groupValue,
              'simple',
            );
            expect(find.text(ProductInventoryInfo.explanation), findsOneWidget);
            expect(
              find.bySemanticsLabel(RegExp('About Track by restock date')),
              findsOneWidget,
            );
            final rect = tester.getRect(
              find.byKey(const ValueKey('batch-tooltip-content')),
            );
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(width));
            expect(rect.bottom, lessThanOrEqualTo(844));
            await capture(tester, 'batch-tooltip-${width.toInt()}');
            await tester.tapAt(const Offset(150, 28));
            await tester.pumpAndSettle();
            expect(find.text(ProductInventoryInfo.explanation), findsNothing);
            final info = find.byKey(const ValueKey('batch-inventory-info'));
            await tester.longPress(info);
            await tester.pumpAndSettle();
            expect(
              tester
                  .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
                  .groupValue,
              'simple',
            );
            expect(find.text(ProductInventoryInfo.explanation), findsOneWidget);
            await tester.pump(const Duration(seconds: 13));
            await tester.pumpAndSettle();
            expect(find.text(ProductInventoryInfo.explanation), findsNothing);
            final mouse = await tester.createGesture(
              kind: ui.PointerDeviceKind.mouse,
            );
            await mouse.addPointer(location: Offset.zero);
            await mouse.moveTo(tester.getCenter(info));
            await tester.pump(const Duration(seconds: 1));
            await tester.pumpAndSettle();
            expect(find.text(ProductInventoryInfo.explanation), findsOneWidget);
            await mouse.removePointer();
            await tester.pumpAndSettle();
            expect(
              tester
                  .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
                  .groupValue,
              'simple',
            );
            expect(tester.takeException(), isNull);
          }, () => MockClient((_) async => status()));
        } finally {
          semantics.dispose();
        }
      },
    );
  }

  for (final (width, scale, dark) in [
    (390.0, 1.0, false),
    (280.0, 2.0, false),
    (390.0, 1.0, true),
    (280.0, 2.0, true),
  ]) {
    testWidgets(
      'stock cards align content and select through the card at $width/$scale dark=$dark',
      (tester) async {
        await http.runWithClient(() async {
          await open(
            tester,
            width: width,
            scale: scale,
            surroundingTheme: dark
                ? ThemeData(
                    brightness: Brightness.dark,
                    colorSchemeSeed: const Color(0xFFFCB315),
                    fontFamilyFallback: const ['Roboto'],
                  )
                : null,
          );
          await information(tester, selected: 'Snacks');
          await tapKey(tester, 'more-stock-options');
          for (final (method, title, description) in [
            (
              'simple',
              'Standard Stock',
              'Enter the number of items available for sale.',
            ),
            (
              'fifo',
              'Track by restock date',
              ProductInventorySelector.restockDescription,
            ),
          ]) {
            final card = find.byKey(ValueKey('inventory-$method'));
            final titleRect = tester.getRect(find.text(title));
            final descriptionRect = tester.getRect(find.text(description));
            final radio = find.descendant(
              of: card,
              matching: find.byType(Radio<String>),
            );
            final radioRect = tester.getRect(radio);
            final cardRect = tester.getRect(card);
            expect(descriptionRect.left, closeTo(titleRect.left, .1));
            expect(descriptionRect.top, closeTo(titleRect.bottom, .1));
            expect(radioRect.center.dy, closeTo(cardRect.center.dy, .1));
            expect(radioRect.right, lessThan(titleRect.left));
            final infoButton = find.byKey(
              ValueKey(
                method == 'fifo'
                    ? 'batch-inventory-info'
                    : 'standard-stock-info',
              ),
            );
            final info = tester.getRect(infoButton);
            final infoContext = tester.element(infoButton);
            final scheme = Theme.of(infoContext).colorScheme;
            expect(scheme.brightness, Brightness.light);
            expect(scheme.onSurfaceVariant, ProductFormStyle.muted);
            expect(scheme.outline, ProductFormStyle.muted);
            expect(
              tester
                  .widget<RichText>(
                    find
                        .descendant(
                          of: infoButton,
                          matching: find.byType(RichText),
                        )
                        .first,
                  )
                  .text
                  .style!
                  .color,
              ProductFormStyle.muted,
            );
            final glyph = tester.getRect(
              find.descendant(
                of: infoButton,
                matching: find.byIcon(Icons.info_outline),
              ),
            );
            expect(glyph.right, closeTo(cardRect.right - 16, .1));
            expect(glyph.center.dy, closeTo(cardRect.center.dy, .1));
            expect(info.left, greaterThanOrEqualTo(titleRect.right + 4));
            expect(info.left, greaterThanOrEqualTo(descriptionRect.right + 4));
            expect(info.right, closeTo(cardRect.right - 16, .1));
            expect(info.width, greaterThanOrEqualTo(48));
            expect(info.height, greaterThanOrEqualTo(48));
            expect(info.top, greaterThanOrEqualTo(cardRect.top));
            expect(info.center.dy, closeTo(cardRect.center.dy, .1));
          }
          final fifoCard = find.byKey(const ValueKey('inventory-fifo'));
          Material cardSurface(Finder card) => tester.widget<Material>(
            find.ancestor(of: card, matching: find.byType(Material)).first,
          );
          expect(cardSurface(fifoCard).color, Colors.white);
          await capture(
            tester,
            'stock-method-simple-${width.toInt()}-dark-$dark',
          );
          final description = find.text(
            ProductInventorySelector.restockDescription,
          );
          await tester.ensureVisible(description);
          await tester.tap(description);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('batch-quantity-1')),
            findsOneWidget,
          );
          expect(find.byKey(const ValueKey('product-quantity')), findsNothing);
          expect(cardSurface(fifoCard).color, Colors.white);
          expect(
            (cardSurface(fifoCard).shape! as RoundedRectangleBorder).side.color,
            ProductFormStyle.navy,
          );
          await tester.ensureVisible(fifoCard);
          await capture(
            tester,
            'stock-method-selected-${width.toInt()}-dark-$dark',
          );
          for (final (id, message) in [
            ('standard-stock-info', ProductInventoryInfo.standardExplanation),
            ('batch-inventory-info', ProductInventoryInfo.explanation),
          ]) {
            await tapKey(tester, id);
            expect(find.text(message), findsOneWidget);
            expect(
              tester
                  .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
                  .groupValue,
              'fifo',
            );
            await tester.tapAt(const Offset(150, 28));
            await tester.pumpAndSettle();
          }
          final simpleDescription = find.text(
            'Enter the number of items available for sale.',
          );
          await tester.ensureVisible(simpleDescription);
          await tester.tap(simpleDescription);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('product-quantity')),
            findsOneWidget,
          );
          expect(find.byKey(const ValueKey('batch-quantity-1')), findsNothing);
          expect(cardSurface(fifoCard).color, Colors.white);
          expect(tester.takeException(), isNull);
        }, () => MockClient((_) async => status()));
      },
    );
  }

  for (final (width, height, scale) in [
    (280.0, 844.0, 2.0),
    (320.0, 844.0, 1.3),
    (375.0, 812.0, 1.0),
    (390.0, 844.0, 1.0),
    (640.0, 900.0, 1.0),
    (844.0, 390.0, 1.0),
  ]) {
    testWidgets(
      'photo source sheet responsive and cancel $width/$height/$scale',
      (tester) async {
        await http.runWithClient(() async {
          await open(tester, width: width, height: height, scale: scale);
          await information(tester);
          await inventory(tester);
          final upload = find.byKey(const ValueKey('add-product-image'));
          await tester.ensureVisible(upload);
          await tester.pumpAndSettle();
          await tester.tap(upload);
          await tester.pumpAndSettle();
          final sheet = find.byKey(
            const ValueKey('product-photo-source-sheet'),
          );
          final title = find.byKey(
            const ValueKey('product-photo-source-title'),
          );
          final close = find.byKey(
            const ValueKey('product-photo-source-close'),
          );
          expect(sheet, findsOneWidget);
          expect(
            ModalRoute.of(tester.element(sheet))!.barrierColor,
            Colors.black45,
          );
          expect(title, findsOneWidget);
          expect(find.text('Use your device camera'), findsOneWidget);
          expect(find.text('Select existing photos'), findsOneWidget);
          expect(tester.getRect(sheet).left, greaterThanOrEqualTo(0));
          expect(tester.getRect(sheet).right, lessThanOrEqualTo(width));
          for (final key in [
            'product-photo-source-camera',
            'product-photo-source-gallery',
          ]) {
            final tile = find.byKey(ValueKey(key));
            expect(tester.getSize(tile).height, greaterThanOrEqualTo(48));
            await tester.ensureVisible(tile);
            await tester.pumpAndSettle();
          }
          await tester.ensureVisible(close);
          await tester.pumpAndSettle();
          await tester.tap(close);
          await tester.pumpAndSettle();
          expect(sheet, findsNothing);
          expect(find.text('0 of 6'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }, () => MockClient((_) async => status()));
      },
    );
  }

  for (final (width, scale) in [(390.0, 1.0), (280.0, 2.0)]) {
    testWidgets(
      'photo upload area opens gallery from its edges without empty placeholders at $width/$scale',
      (tester) async {
        await http.runWithClient(() async {
          await open(tester, width: width, scale: scale);
          await information(tester);
          await inventory(tester);
          final upload = find.byKey(const ValueKey('add-product-image'));
          expect(
            find.descendant(
              of: upload,
              matching: find.byType(ProductUploadIcon),
            ),
            findsOneWidget,
          );
          final arrow = find.byKey(const ValueKey('product-upload-arrow'));
          expect(tester.getSize(arrow), const Size.square(58));
          expect(
            tester
                .widget<ColoredBox>(
                  find.descendant(of: arrow, matching: find.byType(ColoredBox)),
                )
                .color,
            ProductFormStyle.navy,
          );
          final counter = find.byKey(const ValueKey('product-image-counter'));
          expect(
            find.text('The first photo is the cover on your product card.'),
            findsOneWidget,
          );
          expect(
            find.text('Take a photo or choose from your gallery.'),
            findsOneWidget,
          );
          expect(find.text('Add Product Photos'), findsOneWidget);
          expect(
            find.text(
              'JPEG, PNG, WebP, GIF \u2022 Max 6 photos \u2022 5 MB each',
            ),
            findsOneWidget,
          );
          final uploadButton = tester.widget<OutlinedButton>(upload);
          for (final states in <Set<WidgetState>>[
            {},
            {WidgetState.hovered},
            {WidgetState.pressed},
            {WidgetState.disabled},
          ]) {
            expect(
              uploadButton.style?.backgroundColor?.resolve(states),
              Colors.white,
            );
          }
          for (final state in [WidgetState.hovered, WidgetState.pressed]) {
            final resolved = uploadButton.style?.overlayColor?.resolve({state});
            expect(resolved, isNotNull);
            expect(
              resolved!.toARGB32() & 0x00FFFFFF,
              ProductFormStyle.navy.toARGB32() & 0x00FFFFFF,
            );
            expect(resolved.a, greaterThan(0));
            expect(resolved.a, lessThan(0.15));
          }
          expect(
            find.byKey(const ValueKey('product-image-grid')),
            findsNothing,
          );
          expect(find.text('Your photos'), findsNothing);
          expect(
            find.byKey(const ValueKey('uploaded-photos-card')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('product-image-error')),
            findsNothing,
          );
          for (var i = 0; i < 6; i++) {
            expect(find.byKey(ValueKey('product-image-slot-$i')), findsNothing);
          }
          final heading = tester.getRect(find.text('Product Photos'));
          final count = tester.getRect(counter);
          expect(count.center.dy, closeTo(heading.center.dy, .1));
          expect(count.right, closeTo(width - 16, .1));
          expect(find.text('0 of 6'), findsOneWidget);
          await capture(tester, 'product-images-empty-${width.toInt()}');
          for (final trailing in [false, true]) {
            await tester.ensureVisible(upload);
            final area = tester.getRect(upload);
            final previous = picker.limits.length;
            await tester.tapAt(
              trailing
                  ? Offset(area.right - 20, area.bottom - 20)
                  : Offset(area.left + 20, area.top + 20),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const ValueKey('product-photo-source-gallery')),
            );
            await tester.pumpAndSettle();
            expect(picker.limits.length, previous + 1);
            expect(picker.limits.last, 6);
            expect(
              find.byKey(const ValueKey('product-image-error')),
              findsNothing,
            );
          }
          picker.files = List.generate(
            3,
            (i) => XFile.fromData(png, name: 'photo-$i.png'),
          );
          await tapKey(tester, 'add-product-image');
          expect(find.text('3 of 6'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('uploaded-photos-card')),
            findsNothing,
          );
          expect(find.text('Your photos'), findsNothing);
          expect(
            find.text('Tap a photo to set it as cover or replace it.'),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('product-upload-arrow')),
            findsNothing,
          );
          expect(find.text('Add Photos'), findsOneWidget);
          expect(find.text('Remove'), findsNothing);
          for (var i = 0; i < 3; i++) {
            final remove = find.byKey(ValueKey('remove-product-image-$i'));
            expect(tester.widget<IconButton>(remove).onPressed, isNotNull);
            expect(
              find.descendant(of: remove, matching: find.byIcon(LucideIcons.x)),
              findsOneWidget,
            );
          }
          final slots = [
            for (var i = 0; i < 3; i++)
              tester.getRect(find.byKey(ValueKey('product-image-slot-$i'))),
          ];
          expect(slots[1].top, closeTo(slots[0].top, .1));
          expect(slots[2].top, closeTo(slots[0].top, .1));
          expect(slots[1].left - slots[0].right, closeTo(8, .1));
          expect(slots[2].left - slots[1].right, closeTo(8, .1));
          for (var i = 3; i < 6; i++) {
            expect(find.byKey(ValueKey('product-image-slot-$i')), findsNothing);
          }
          final cover = find.byKey(const ValueKey('product-cover-0'));
          expect(cover, findsOneWidget);
          expect(
            tester
                .widget<IgnorePointer>(
                  find
                      .ancestor(of: cover, matching: find.byType(IgnorePointer))
                      .first,
                )
                .ignoring,
            isTrue,
          );
          await tester.ensureVisible(
            find.byKey(const ValueKey('product-image-grid')),
          );
          await tester.pumpAndSettle();
          await capture(tester, 'product-images-three-${width.toInt()}');
          await tapKey(tester, 'product-image-preview-0');
          expect(find.text('Photo 1 of 3 · Cover'), findsOneWidget);
          expect(
            find.text('This is the first photo buyers see.'),
            findsOneWidget,
          );
          expect(find.text('Set as Cover'), findsNothing);
          expect(find.text('Replace Photo'), findsOneWidget);
          expect(find.text('Remove Photo'), findsOneWidget);
          expect(find.text('Cancel'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('photo-sheet-thumb-0')),
            findsOneWidget,
          );
          expect(find.byKey(const ValueKey('product-cover-0')), findsOneWidget);
          await tapKey(tester, 'cancel-product-image-0');
          expect(find.text('Photo 1 of 3 · Cover'), findsNothing);
          expect(tester.takeException(), isNull);
        }, () => MockClient((_) async => status()));
      },
    );
  }

  testWidgets(
    'six-photo gallery, primary order and review retain actual images',
    (tester) async {
      Map<String, dynamic>? posted;
      final images = [
        for (var i = 0; i < 6; i++) Uint8List.fromList([...png, i]),
      ];
      await http.runWithClient(
        () async {
          await open(tester);
          await information(tester);
          await inventory(tester);
          picker.files = [
            for (var i = 0; i < images.length; i++)
              XFile.fromData(images[i], name: '$i.png'),
          ];
          await tapKey(tester, 'add-product-image');
          expect(find.text('6 of 6'), findsOneWidget);
          expect(find.text('Add Product Photos'), findsNothing);
          expect(find.byKey(const ValueKey('add-product-image')), findsNothing);
          await tapKey(tester, 'product-image-preview-2');
          await tapKey(tester, 'primary-product-image-2');
          await capture(tester, 'six-photo-step-3');
          await next(tester);
          for (var i = 0; i < 6; i++) {
            expect(
              find.byKey(ValueKey('review-product-image-$i')),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: find.byKey(ValueKey('review-photo-card-$i')),
                matching: find.text('Cover'),
              ),
              i == 0 ? findsOneWidget : findsNothing,
            );
          }
          expect(find.text('Cover'), findsOneWidget);
          await tester.ensureVisible(
            find.byKey(const ValueKey('review-photo-card-3')),
          );
          await capture(tester, 'six-photo-review');
          await back(tester);
          await tapKey(tester, 'remove-product-image-2');
          expect(find.text('5 of 6'), findsOneWidget);
          expect(find.text('Cover'), findsOneWidget);
          await next(tester);
          await submit(tester);
          await tester.pumpAndSettle();
          expect(posted!['images'], [
            for (final i in [0, 1, 3, 4, 5])
              'data:image/png;base64,${base64Encode(images[i])}',
          ]);
          expect(posted!.containsKey('initial_batches'), isFalse);
          expect(result, isTrue);
          expect(picker.limits.first, 6);
        },
        () => MockClient((request) async {
          if (request.method == 'GET') return status();
          posted = jsonDecode(request.body);
          return http.Response(successResponse(), 201);
        }),
      );
    },
  );

  for (final (width, scale) in [(390.0, 1.0), (280.0, 2.0)]) {
    testWidgets(
      'required cover photo lifecycle and ordered submission at $width/$scale',
      (tester) async {
        Map<String, dynamic>? posted;
        final bytes = [
          for (var i = 0; i < 3; i++) Uint8List.fromList([...png, i]),
        ];
        String url(int i) => 'data:image/png;base64,${base64Encode(bytes[i])}';
        XFile photo(int i) => XFile.fromData(bytes[i], name: 'cover-$i.png');
        await http.runWithClient(
          () async {
            await open(tester, width: width, scale: scale);
            await information(tester);
            final price = tester.widget<TextField>(
              find.descendant(
                of: find.byKey(const ValueKey('product-price')),
                matching: find.byType(TextField),
              ),
            );
            expect(price.decoration!.prefixText, '₱ ');
            expect(price.decoration!.prefixStyle!.fontWeight, FontWeight.w400);
            await inventory(tester);
            final nextButton = find.byKey(const ValueKey('continue-product'));
            expect(
              tester.widget<FilledButton>(nextButton).onPressed,
              isNotNull,
            );
            expect(
              find.byKey(const ValueKey('product-image-error')),
              findsNothing,
            );
            await tapKey(tester, 'continue-product');
            expectStep(tester, 4);
            final imageError = find.byKey(
              const ValueKey('product-image-error'),
            );
            expect(
              find.text('Add at least one product photo to continue.'),
              findsOneWidget,
            );
            expect(
              tester.widget<Text>(imageError).style?.color,
              ProductFormStyle.error,
            );
            expect(
              tester.getTopLeft(imageError).dy,
              greaterThanOrEqualTo(
                tester
                    .getBottomLeft(
                      find.text(
                        'JPEG, PNG, WebP, GIF \u2022 Max 6 photos \u2022 5 MB each',
                      ),
                    )
                    .dy,
              ),
            );
            await capture(tester, 'required-photos-empty-${width.toInt()}');
            picker.files = [photo(0)];
            await tapKey(tester, 'add-product-image');
            expect(
              find.byKey(const ValueKey('product-image-error')),
              findsNothing,
            );
            expect(find.text('Your photos'), findsNothing);
            expect(
              find.byKey(const ValueKey('product-cover-0')),
              findsOneWidget,
            );
            expect(find.text('1 of 6'), findsOneWidget);
            expect(
              tester.widget<FilledButton>(nextButton).onPressed,
              isNotNull,
            );
            await tapKey(tester, 'product-image-preview-0');
            expect(find.text('Photo 1 of 1 · Cover'), findsOneWidget);
            expect(
              find.text('This is the first photo buyers see.'),
              findsOneWidget,
            );
            expect(find.text('Set as Cover'), findsNothing);
            expect(find.text('Replace Photo'), findsOneWidget);
            expect(find.text('Remove Photo'), findsOneWidget);
            await tapKey(tester, 'cancel-product-image-0');
            picker.files = [photo(1), photo(2)];
            await tapKey(tester, 'add-product-image');
            await tapKey(tester, 'product-image-preview-1');
            expect(find.text('Photo 2 of 3'), findsOneWidget);
            expect(
              find.text('Choose what to do with this photo.'),
              findsOneWidget,
            );
            expect(find.text('Set as Cover'), findsOneWidget);
            expect(
              find.text('Shows first on your product card.'),
              findsOneWidget,
            );
            expect(find.text('Replace Photo'), findsOneWidget);
            expect(find.text('Remove Photo'), findsOneWidget);
            expect(find.text('Cancel'), findsOneWidget);
            expect(
              tester
                  .widget<ProductImage>(
                    find.byKey(const ValueKey('photo-sheet-thumb-1')),
                  )
                  .imageUrl,
              url(1),
            );
            await tapKey(tester, 'cancel-product-image-1');
            expect(find.text('Photo 2 of 3'), findsNothing);

            await tapKey(tester, 'product-image-preview-1');
            picker.file = photo(2);
            final singleBefore = picker.singleCalls;
            await tapKey(tester, 'replace-product-image-1');
            expect(picker.singleCalls, singleBefore + 1);
            expect(
              tester
                  .widget<ProductImage>(
                    find.byKey(const ValueKey('product-image-preview-1')),
                  )
                  .imageUrl,
              url(2),
            );
            picker.file = null;

            await tapKey(tester, 'product-image-preview-2');
            await tapKey(tester, 'primary-product-image-2');
            expect(
              find.byKey(const ValueKey('product-cover-2')),
              findsOneWidget,
            );
            expect(find.text('Cover'), findsOneWidget);
            await tapKey(tester, 'product-image-preview-1');
            await tapKey(tester, 'remove-product-image-sheet-1');
            expect(find.text('2 of 6'), findsOneWidget);
            expect(
              find.byKey(const ValueKey('product-cover-1')),
              findsOneWidget,
            );
            expect(
              tester
                  .widget<ProductImage>(
                    find.byKey(const ValueKey('product-image-preview-1')),
                  )
                  .imageUrl,
              url(2),
            );
            await capture(tester, 'selected-cover-${width.toInt()}');
            await next(tester);
            expectStep(tester, 5);
            expect(
              tester
                  .widget<ProductImage>(
                    find.byKey(const ValueKey('review-product-image-0')),
                  )
                  .imageUrl,
              url(2),
            );
            await back(tester);
            expect(
              find.byKey(const ValueKey('product-cover-1')),
              findsOneWidget,
            );
            await tapKey(tester, 'remove-product-image-1');
            expect(
              find.byKey(const ValueKey('product-cover-0')),
              findsOneWidget,
            );
            await tapKey(tester, 'remove-product-image-0');
            expect(find.text('Cover'), findsNothing);
            expect(find.text('0 of 6'), findsOneWidget);
            expect(
              find.text('Add at least one product photo to continue.'),
              findsNothing,
            );
            expect(
              find.byKey(const ValueKey('product-image-error')),
              findsNothing,
            );
            expect(
              tester.widget<FilledButton>(nextButton).onPressed,
              isNotNull,
            );
            await tapKey(tester, 'continue-product');
            expectStep(tester, 4);
            expect(
              find.text('Add at least one product photo to continue.'),
              findsOneWidget,
            );
            picker.files = [photo(0), photo(1)];
            await tapKey(tester, 'add-product-image');
            expect(
              find.byKey(const ValueKey('product-image-error')),
              findsNothing,
            );
            await tapKey(tester, 'product-image-preview-1');
            await tapKey(tester, 'primary-product-image-1');
            await next(tester);
            expect(find.text('2 of 6 photos'), findsOneWidget);
            await submit(tester);
            await tester.pumpAndSettle();
            expect(posted!['images'], [url(1), url(0)]);
            expect(result, isTrue);
            expect(tester.takeException(), isNull);
          },
          () => MockClient((request) async {
            if (request.method == 'POST') {
              posted = jsonDecode(request.body);
              return http.Response(successResponse(), 201);
            }
            return status();
          }),
        );
      },
    );
  }

  testWidgets(
    'one JPEG then three photos preserve four slots after invalid files or picker failure',
    (tester) async {
      await http.runWithClient(() async {
        await open(tester);
        await information(tester);
        await inventory(tester);
        picker.files = [XFile.fromData(jpeg, name: 'first.jpg')];
        await tapKey(tester, 'add-product-image');
        expect(find.text('1 of 6'), findsOneWidget);
        expect(find.byKey(const ValueKey('product-cover-0')), findsOneWidget);
        picker.files = [
          for (var i = 0; i < 3; i++)
            XFile.fromData(jpeg, name: 'extra-$i.jpg'),
        ];
        await tapKey(tester, 'add-product-image');
        expect(find.text('4 of 6'), findsOneWidget);
        expect(picker.limits, [6, 5]);
        for (var i = 0; i < 4; i++) {
          final photo = tester.widget<ProductImage>(
            find.byKey(ValueKey('product-image-preview-$i')),
          );
          expect(
            photo.imageUrl,
            'data:image/jpeg;base64,${base64Encode(jpeg)}',
          );
        }
        picker.files = [
          XFile.fromData(Uint8List(6 * 1024 * 1024), name: 'large.jpg'),
        ];
        await tapKey(tester, 'add-product-image');
        expect(
          find.text('Choose an image no larger than 5 MB.'),
          findsOneWidget,
        );
        expect(find.text('4 of 6'), findsOneWidget);
        picker.files = [
          XFile.fromData(utf8.encode('renamed text file'), name: 'renamed.jpg'),
        ];
        await tapKey(tester, 'add-product-image');
        expect(
          find.text('This file is not a readable image. Choose another photo.'),
          findsOneWidget,
        );
        expect(find.text('4 of 6'), findsOneWidget);
        picker.failure = PlatformException(code: 'test-picker-failure');
        await tapKey(tester, 'add-product-image');
        expect(
          find.text('Unable to open this image. Try another photo.'),
          findsOneWidget,
        );
        expect(find.text('4 of 6'), findsOneWidget);
        expect(find.byKey(const ValueKey('product-cover-0')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, () => MockClient((_) async => status()));
    },
  );
  testWidgets(
    'gallery cancel, invalid type and excess selection preserve the draft',
    (tester) async {
      await http.runWithClient(() async {
        await open(tester);
        await information(tester);
        await inventory(tester);
        await tapKey(tester, 'add-product-image');
        expect(find.text('0 of 6'), findsOneWidget);
        picker.file = XFile.fromData(
          utf8.encode('not an image'),
          name: 'bad.png',
        );
        await tapKey(tester, 'add-product-image');
        expect(
          find.text('This file is not a readable image. Choose another photo.'),
          findsOneWidget,
        );
        expect(find.text('0 of 6'), findsOneWidget);
        // A valid PNG signature still needs a decodable first frame.
        picker.files = [
          XFile.fromData(png, name: 'valid.png'),
          XFile.fromData(png.sublist(0, 8), name: 'truncated.png'),
        ];
        await tapKey(tester, 'add-product-image');
        expect(
          find.text('This file is not a readable image. Choose another photo.'),
          findsOneWidget,
        );
        expect(find.text('0 of 6'), findsOneWidget);
        expect(find.byKey(const ValueKey('product-image-grid')), findsNothing);
        picker.files = [
          XFile.fromData(png, name: 'valid.png'),
          XFile.fromData(Uint8List(6 * 1024 * 1024), name: 'oversize.png'),
        ];
        await tapKey(tester, 'add-product-image');
        expect(
          find.text('Choose an image no larger than 5 MB.'),
          findsOneWidget,
        );
        expect(find.text('0 of 6'), findsOneWidget);
        expect(find.byKey(const ValueKey('product-image-grid')), findsNothing);
        picker.files = List.generate(
          7,
          (i) => XFile.fromData(png, name: '$i.png'),
        );
        await tapKey(tester, 'add-product-image');
        expect(
          find.text('You can upload up to 6 images. Select fewer images.'),
          findsOneWidget,
        );
        expect(find.text('0 of 6'), findsOneWidget);
        await back(tester);
        expect(
          tester
              .widget<TextFormField>(
                find.byKey(const ValueKey('product-price')),
              )
              .controller!
              .text,
          '25.50',
        );
        expect(tester.takeException(), isNull);
      }, () => MockClient((_) async => status()));
    },
  );

  testWidgets(
    'submission is authenticated, guarded while pending and retains review on error',
    (tester) async {
      var posts = 0;
      final pending = Completer<http.Response>();
      await http.runWithClient(
        () async {
          await open(tester);
          await review(tester);
          await submit(tester, waitForResponse: false);
          expect(posts, 1);
          expect(
            tester
                .widget<FilledButton>(
                  find.byKey(const ValueKey('submit-product')),
                )
                .onPressed,
            isNull,
          );
          expect(
            tester.widget<BackButton>(find.byType(BackButton)).onPressed,
            isNull,
          );
          await tester.binding.handlePopRoute();
          await tester.pump();
          expect(find.byType(SellerAddProductPage), findsOneWidget);
          pending.complete(
            http.Response('{"error":"Seller access suspended."}', 403),
          );
          await tester.pumpAndSettle();
          expectStep(tester, 5);
          expect(find.text('Seller access suspended.'), findsOneWidget);
          expect(find.text('Test Notebook'), findsOneWidget);
          await submit(tester);
          await tester.pumpAndSettle();
          expect(posts, 2);
          expect(result, isTrue);
          expect(confirmationDestination, 'products');
        },
        () => MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer test-seller-token');
          if (request.method == 'GET') return status();
          expect(request.url.path, '/api/seller/products/submit/');
          final body = jsonDecode(request.body);
          expect(body['price'], '25.50');
          expect(body['stock'], 9);
          expect(body['description'], 'A test-only ruled notebook.');
          expect(body.containsKey('seller_id'), isFalse);
          expect(body.containsKey('approval_status'), isFalse);
          posts++;
          return posts == 1
              ? pending.future
              : http.Response(successResponse(), 201);
        }),
      );
    },
  );

  for (final action in ['products', 'home', 'android-back']) {
    testWidgets(
      'confirmed product shows server summary and exits through $action',
      (tester) async {
        var posts = 0;
        await http.runWithClient(
          () async {
            await open(
              tester,
              width: action == 'home' ? 280 : 390,
              scale: action == 'home' ? 2 : 1,
            );
            await review(tester);
            await tapKey(tester, 'review-agree-checkbox');
            await tapKey(tester, 'submit-product');
            expect(posts, 1);
            expect(find.text('Product Submitted!'), findsOneWidget);
            expect(find.text('Confirmed server product'), findsOneWidget);
            expect(find.text('₱35.75'), findsOneWidget);
            expect(find.text('Snacks'), findsOneWidget);
            expect(find.text('Pending Approval'), findsOneWidget);
            expect(
              find.byKey(const ValueKey('product-step-timeline')),
              findsNothing,
            );
            expect(find.byKey(const ValueKey('submit-product')), findsNothing);
            expect(result, isNull);
            expect(
              tester
                  .widget<ProductImage>(
                    find.byKey(const ValueKey('submitted-product-cover')),
                  )
                  .imageUrl,
              'data:image/png;base64,${base64Encode(png)}',
            );
            await tester.pump(const Duration(seconds: 3));
            expect(find.text('Product Submitted!'), findsOneWidget);
            final viewport = tester.getRect(
              find.byKey(const ValueKey('submitted-content-viewport')),
            );
            final content = tester.getRect(
              find.byKey(const ValueKey('submitted-confirmation-content')),
            );
            expect(content.center.dx, closeTo(viewport.center.dx, .1));
            expect(content.top, closeTo(viewport.top + 32, .1));
            if (content.height > viewport.height - 48) {
              await tester.ensureVisible(
                find.byKey(const ValueKey('submitted-product-summary')),
              );
              await tester.pumpAndSettle();
              expect(
                tester
                    .getRect(
                      find.byKey(const ValueKey('submitted-product-summary')),
                    )
                    .bottom,
                lessThanOrEqualTo(viewport.bottom),
              );
            }
            await capture(tester, 'submission-confirmation-$action');
            if (action == 'android-back') {
              await tester.binding.handlePopRoute();
              await tester.pumpAndSettle();
            } else {
              await tapKey(
                tester,
                action == 'home'
                    ? 'submitted-back-home'
                    : 'submitted-view-products',
              );
            }
            expect(result, isTrue);
            expect(
              confirmationDestination,
              action == 'products' ? 'products' : 'home',
            );
            expect(find.text('Review'), findsNothing);
            expect(find.text('Open form'), findsOneWidget);
            expect(posts, 1);
            expect(tester.takeException(), isNull);
          },
          () => MockClient((request) async {
            if (request.method == 'POST') {
              posts++;
              return http.Response(successResponse(), 201);
            }
            return status();
          }),
        );
      },
    );
  }

  testWidgets(
    'returned approval status is displayed without assuming pending',
    (tester) async {
      await http.runWithClient(
        () async {
          await open(tester);
          await review(tester);
          await tapKey(tester, 'review-agree-checkbox');
          await tapKey(tester, 'submit-product');
          expect(find.text('Archived'), findsOneWidget);
          expect(find.text('Pending Approval'), findsNothing);
          expect(find.textContaining('once it'), findsNothing);
          await tapKey(tester, 'submitted-back-home');
        },
        () => MockClient(
          (request) async => request.method == 'POST'
              ? http.Response(
                  successResponse().replaceAll('"pending"', '"archived"'),
                  201,
                )
              : status(),
        ),
      );
    },
  );

  testWidgets('incomplete product confirmation keeps review and draft', (
    tester,
  ) async {
    await http.runWithClient(
      () async {
        await open(tester);
        await review(tester);
        await tapKey(tester, 'review-agree-checkbox');
        await tapKey(tester, 'submit-product');
        expectStep(tester, 5);
        expect(find.text('Product Submitted!'), findsNothing);
        expect(find.text('Test Notebook'), findsOneWidget);
        expect(
          find.textContaining('Check My Products before trying again.'),
          findsOneWidget,
        );
        expect(result, isNull);
      },
      () => MockClient(
        (request) async => request.method == 'POST'
            ? http.Response('{"product":{"id":71}}', 201)
            : status(),
      ),
    );
  });

  testWidgets('malformed success stays on review without a false success', (
    tester,
  ) async {
    await http.runWithClient(
      () async {
        await open(tester);
        await review(tester);
        await submit(tester);
        await tester.pumpAndSettle();
        expectStep(tester, 5);
        expect(result, isNull);
        expect(
          find.byKey(const ValueKey('product-submit-error')),
          findsOneWidget,
        );
      },
      () => MockClient(
        (request) async =>
            request.method == 'GET' ? status() : http.Response('{}', 201),
      ),
    );
  });

  testWidgets(
    'older batch server preserves review and backward-navigation drafts without posting',
    (tester) async {
      var posts = 0;
      await http.runWithClient(
        () async {
          await open(tester);
          await information(tester, selected: 'Snacks');
          await field(tester, 'product-price', '10');
          await tapKey(tester, 'inventory-fifo');
          await field(tester, 'batch-quantity-1', '2');
          await batchDate(tester, 1);
          await next(tester);
          await next(tester);
          await submit(tester);
          await tester.pumpAndSettle();
          expect(
            find.text(
              'This server does not yet support initial batches. Your draft is preserved. Contact your administrator.',
            ),
            findsOneWidget,
          );
          await back(tester);
          await back(tester);
          expect(
            tester
                .widget<TextFormField>(
                  find.byKey(const ValueKey('batch-quantity-1')),
                )
                .controller!
                .text,
            '2',
          );
          expect(posts, 0);
        },
        () => MockClient((request) async {
          if (request.method == 'POST') posts++;
          return status();
        }),
      );
    },
  );

  testWidgets(
    'optional perishable expiry survives steps and clears for a different category',
    (tester) async {
      await http.runWithClient(() async {
        await open(tester);
        await information(tester, selected: 'Snacks');
        final expiry = find.text('Select expiry date');
        await tester.ensureVisible(expiry);
        await tester.tap(expiry);
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Clear expiry date'), findsOneWidget);
        await inventory(tester);
        await back(tester);
        expect(find.byTooltip('Clear expiry date'), findsOneWidget);
        await back(tester);
        await category(tester, 'School Supplies');
        await next(tester);
        expect(find.text('Expiry Date (Optional)'), findsNothing);
      }, () => MockClient((_) async => status()));
    },
  );

  testWidgets(
    'seller access and empty category guards keep their existing behavior',
    (tester) async {
      await http.runWithClient(() async {
        await open(tester);
        expect(find.byType(SellerAddProductPage), findsNothing);
        expect(
          find.text('Approved active seller access is required.'),
          findsOneWidget,
        );
      }, () => MockClient((_) async => status(approved: false)));
      await http.runWithClient(() async {
        await tester.tap(find.text('Open form'));
        await tester.pumpAndSettle();
        expectStep(tester, 1);
        expect(
          find.text(
            'No categories are available. Go back and reopen Add Product to retry.',
          ),
          findsOneWidget,
        );
        expect(
          tester
              .widget<FilledButton>(
                find.byKey(const ValueKey('continue-product')),
              )
              .onPressed,
          isNull,
        );
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.byType(SellerAddProductPage), findsNothing);
      }, () => MockClient((_) async => status(categories: [])));
    },
  );

  testWidgets(
    'bottom actions stay visible when content scrolls and keyboard opens',
    (tester) async {
      await http.runWithClient(() async {
        await open(tester);
        final action = find.byKey(const ValueKey('continue-product'));
        final initial = tester.getRect(action);
        expect(initial.bottom, closeTo(828, 1));
        await tester.drag(
          find.byKey(const ValueKey('add-product-scroll')),
          const Offset(0, -300),
        );
        await tester.pumpAndSettle();
        expect(tester.getRect(action), initial);
        await field(tester, 'product-name', 'Keyboard fixture');
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        await tester.pumpAndSettle();
        expect(tester.getRect(action).bottom, closeTo(548, 1));
        await capture(tester, 'bottom-actions-keyboard');
        tester.view.resetViewInsets();
        expect(tester.takeException(), isNull);
      }, () => MockClient((_) async => status()));
    },
  );

  testWidgets(
    'required markers, validation text and focused error borders use red',
    (tester) async {
      await http.runWithClient(() async {
        await open(tester);
        await next(tester);
        final fieldFinder = find.byKey(const ValueKey('product-name'));
        final input = tester.widget<TextFormField>(fieldFinder);
        expect(
          Theme.of(tester.element(fieldFinder)).colorScheme.error,
          ProductFormStyle.error,
        );
        final decorator = tester.widget<InputDecorator>(
          find.descendant(
            of: fieldFinder,
            matching: find.byType(InputDecorator),
          ),
        );
        expect(decorator.decoration.errorStyle!.color, ProductFormStyle.error);
        expect(
          (decorator.decoration.focusedErrorBorder! as OutlineInputBorder)
              .borderSide
              .color,
          ProductFormStyle.error,
        );
        expect(input.controller!.text, isEmpty);
        final label = tester.widget<Text>(
          find.descendant(
            of: find.byWidgetPredicate(
              (widget) =>
                  widget is ProductFieldLabel &&
                  widget.label == 'Product Name *',
            ),
            matching: find.byType(Text),
          ),
        );
        final spans = (label.textSpan! as TextSpan).children!
            .whereType<TextSpan>();
        expect(
          spans.any(
            (span) =>
                span.text == '*' && span.style!.color == ProductFormStyle.error,
          ),
          isTrue,
        );
        await capture(tester, 'required-errors-red');
      }, () => MockClient((_) async => status()));
    },
  );

  testWidgets(
    'tags become removable chips, ignore duplicates and submit unfinished text safely',
    (tester) async {
      Map<String, dynamic>? posted;
      await http.runWithClient(
        () async {
          await open(tester);
          await field(tester, 'product-name', 'Tagged fixture');
          expect(
            tester
                .getSize(find.byKey(const ValueKey('product-tags-container')))
                .height,
            lessThanOrEqualTo(56),
          );
          final tagHeight = tester
              .getSize(find.byKey(const ValueKey('product-tags-container')))
              .height;
          final tagsWrap = find
              .descendant(
                of: find.byKey(const ValueKey('product-tags-container')),
                matching: find.byType(Wrap),
              )
              .first;
          final tagBorderHeight = InputDecorator.containerOf(
            tester.element(tagsWrap),
          )!.size.height;
          final nameEditable = find.descendant(
            of: find.byKey(const ValueKey('product-name')),
            matching: find.byType(EditableText),
          );
          final nameHeight = InputDecorator.containerOf(
            tester.element(nameEditable),
          )!.size.height;
          expect(tagHeight, closeTo(nameHeight, 1));
          expect(tagBorderHeight, closeTo(nameHeight, 1));
          await category(tester, 'School Supplies');
          await field(tester, 'product-description', 'A tag entry test.');
          await field(tester, 'product-tags', 'homemade');
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('product-tag-homemade')),
            findsOneWidget,
          );
          expect(
            tester
                .getSize(find.byKey(const ValueKey('product-tags-container')))
                .height,
            lessThanOrEqualTo(56),
          );
          await field(tester, 'product-tags', 'local, homemade,');
          expect(find.byType(InputChip), findsNWidgets(2));
          final firstChip = find.byKey(const ValueKey('product-tag-homemade'));
          final tagEditor = find.byKey(const ValueKey('product-tags'));
          expect(
            tester.getCenter(firstChip).dy,
            closeTo(tester.getCenter(tagEditor).dy, 2),
          );
          final bounds = tester.getRect(
            find.byKey(const ValueKey('product-tags-container')),
          );
          for (final chip in find.byType(InputChip).evaluate()) {
            final widget = chip.widget as InputChip;
            expect(widget.backgroundColor, const Color(0xFFEEF0F8));
            expect(
              widget.side,
              const BorderSide(color: ProductFormStyle.navy, width: 1),
            );
            expect(widget.shape, isA<RoundedRectangleBorder>());
            expect(
              (widget.shape! as RoundedRectangleBorder).borderRadius,
              BorderRadius.circular(999),
            );
            expect(widget.labelStyle?.color, ProductFormStyle.navy);
            expect(widget.labelStyle?.fontWeight, FontWeight.w600);
            expect(widget.deleteIconColor, ProductFormStyle.navy);
            final rect = tester.getRect(find.byWidget(chip.widget));
            expect(bounds.contains(rect.topLeft), isTrue);
            expect(bounds.contains(rect.bottomRight), isTrue);
          }
          final remove = find.byTooltip('Remove tag homemade');
          await tester.ensureVisible(remove);
          await tester.tap(remove);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('product-tag-homemade')),
            findsNothing,
          );
          await field(tester, 'product-tags', 'fresh');
          await capture(tester, 'tag-chips');
          await next(tester);
          await back(tester);
          expect(
            find.byKey(const ValueKey('product-tag-local')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('product-tag-fresh')),
            findsOneWidget,
          );
          await next(tester);
          await inventory(tester);
          await next(tester);
          expect(
            find.byKey(const ValueKey('review-tag-local')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('review-tag-fresh')),
            findsOneWidget,
          );
          expect(posted, isNull);
          await submit(tester);
          await tester.pumpAndSettle();
          expect(posted!['tags'], 'local, fresh');
          expect(result, isTrue);
        },
        () => MockClient((request) async {
          if (request.method == 'GET') return status();
          posted = jsonDecode(request.body);
          return http.Response(successResponse(), 201);
        }),
      );
    },
  );

  testWidgets(
    'long tag chips fit a narrow large-text form and keep their remove action',
    (tester) async {
      await http.runWithClient(() async {
        await open(tester, width: 280, scale: 2);
        await field(
          tester,
          'product-tags',
          'a-very-long-tag-for-homemade-campus-products,',
        );
        final chip = find.byType(InputChip);
        await tester.ensureVisible(chip);
        final rect = tester.getRect(chip);
        expect(rect.left, greaterThanOrEqualTo(16));
        expect(rect.right, lessThanOrEqualTo(264));
        await capture(tester, 'tag-chips-280');
        await tester.tap(
          find.byTooltip(
            'Remove tag a-very-long-tag-for-homemade-campus-products',
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(InputChip), findsNothing);
        expect(tester.takeException(), isNull);
      }, () => MockClient((_) async => status()));
    },
  );

  testWidgets(
    'Step 1 uses updated copy, colors, helper text without ProductTagsHelp, and step timeline tap navigation',
    (tester) async {
      await http.runWithClient(() async {
        await open(tester);
        expect(find.byType(ProductTagsHelp), findsNothing);
        expect(find.byKey(const ValueKey('product-tags-info')), findsNothing);
        expect(
          find.text(
            'Press Enter or comma to add tags. Tags help buyers find your product.',
          ),
          findsOneWidget,
        );
        expect(find.text('Enter product name'), findsOneWidget);
        expect(
          find.text('Describe your product, including relevant details'),
          findsOneWidget,
        );
        final helper = tester.widget<Text>(
          find.text(
            'Press Enter or comma to add tags. Tags help buyers find your product.',
          ),
        );
        expect(helper.style?.color, const Color(0xFF515568));
        final nameField = tester.widget<TextField>(
          find.descendant(
            of: find.byKey(const ValueKey('product-name')),
            matching: find.byType(TextField),
          ),
        );
        expect(nameField.decoration?.hintStyle?.color, const Color(0xFF515568));
        expect(ProductFormStyle.navy, const Color(0xFF1A1851));

        await information(tester);
        expectStep(tester, 2);
        await tapKey(tester, 'product-step-4');
        expectStep(tester, 2);

        await inventory(tester);
        expectStep(tester, 4);
        await tapKey(tester, 'product-step-0');
        expectStep(tester, 1);
      }, () => MockClient((_) async => status()));
    },
  );

  for (final (width, scale) in [(390.0, 1.0), (280.0, 2.0)]) {
    testWidgets('standalone ProductTagsHelp tooltip fits at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: const Scaffold(
            body: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ProductFieldLabel('Tags (Optional)'),
                  SizedBox(width: 4),
                  ProductTagsHelp(),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text(ProductTagInput.instructions), findsNothing);
      final info = find.byKey(const ValueKey('product-tags-info'));
      await tapKey(tester, 'product-tags-info');
      expect(find.text(ProductTagInput.instructions), findsOneWidget);
      final rect = tester.getRect(find.text(ProductTagInput.instructions));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(width));
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text(ProductTagInput.instructions), findsNothing);
      await tester.longPress(info);
      await tester.pumpAndSettle();
      expect(find.text(ProductTagInput.instructions), findsOneWidget);
      await tester.pump(const Duration(seconds: 13));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  Future<void> expiryDate(
    WidgetTester tester,
    String id, {
    DateTime? date,
    bool cancel = false,
  }) async {
    await tapKey(tester, '$id-calendar');
    if (id == 'product-expiry') await capture(tester, 'expiry-calendar');
    final calendar = tester.widget<CalendarDatePicker>(
      find.byType(CalendarDatePicker),
    );
    expect(calendar.firstDate, DateUtils.dateOnly(DateTime.now()));
    if (date != null) calendar.onDateChanged(date);
    await tester.tap(find.text(cancel ? 'Cancel' : 'OK'));
    await tester.pumpAndSettle();
    expectStep(tester, 2);
  }

  for (final selected in [false, true]) {
    testWidgets(
      'optional simple expiry submits selected=$selected and supports cancel/clear',
      (tester) async {
        Map<String, dynamic>? posted;
        await http.runWithClient(
          () async {
            await open(tester);
            await information(tester, selected: 'Snacks');
            expect(
              find.text('Does this product have an expiry date?'),
              findsNothing,
            );
            await expiryDate(tester, 'product-expiry', cancel: true);
            expect(find.byTooltip('Clear expiry date'), findsNothing);
            final today = DateUtils.dateOnly(DateTime.now());
            await expiryDate(tester, 'product-expiry', date: today);
            expect(find.text(ProductExpiryField.format(today)), findsOneWidget);
            await capture(tester, 'simple-expiry-selected');
            if (!selected) {
              await tapKey(tester, 'product-expiry-clear');
              expect(find.text('Select expiry date'), findsOneWidget);
            }
            await inventory(tester);
            await next(tester);
            await submit(tester);
            expect(
              posted?['expiry_date'],
              selected ? ProductFormStyle.date(today) : isNull,
            );
            expect(tester.takeException(), isNull);
          },
          () => MockClient((request) async {
            if (request.method == 'POST') {
              posted = jsonDecode(request.body);
              return http.Response(successResponse(), 201);
            }
            return status();
          }),
        );
      },
    );
  }

  for (final supported in [true, false]) {
    testWidgets(
      'batch expiry retains independent dates and requires server support=$supported',
      (tester) async {
        Map<String, dynamic>? posted;
        await http.runWithClient(
          () async {
            await open(tester);
            await information(tester, selected: 'Snacks');
            final today = DateUtils.dateOnly(DateTime.now());
            await expiryDate(
              tester,
              'product-expiry',
              date: today.add(const Duration(days: 3)),
            );
            await field(tester, 'product-price', '20');
            await tapKey(tester, 'inventory-fifo');
            expect(find.byKey(const ValueKey('product-expiry')), findsNothing);
            await field(tester, 'batch-quantity-1', '2');
            await batchDate(tester, 1);
            await expiryDate(tester, 'batch-expiry-1', date: today);
            await tapKey(tester, 'add-product-batch');
            await field(tester, 'batch-quantity-2', '4');
            await batchDate(tester, 2);
            await expiryDate(
              tester,
              'batch-expiry-2',
              date: today.add(const Duration(days: 2)),
            );
            await tapKey(tester, 'inventory-simple');
            expect(
              find.text(
                ProductExpiryField.format(today.add(const Duration(days: 3))),
              ),
              findsOneWidget,
            );
            await tapKey(tester, 'inventory-fifo');
            expect(find.text(ProductExpiryField.format(today)), findsOneWidget);
            expect(
              find.text(
                ProductExpiryField.format(today.add(const Duration(days: 2))),
              ),
              findsOneWidget,
            );
            await tester.ensureVisible(
              find.byKey(const ValueKey('batch-expiry-2')),
            );
            await capture(tester, 'batch-expiry');
            await next(tester);
            await back(tester);
            expect(find.text(ProductExpiryField.format(today)), findsOneWidget);
            await next(tester);
            await next(tester);
            await tapKey(tester, 'review-batches');
            expect(
              find.textContaining('Expiry ${ProductExpiryField.format(today)}'),
              findsOneWidget,
            );
            await submit(tester);
            await tester.pumpAndSettle();
            if (supported) {
              final batches = posted!['initial_batches'] as List;
              expect(batches[0]['expiry_date'], ProductFormStyle.date(today));
              expect(
                batches[1]['expiry_date'],
                ProductFormStyle.date(today.add(const Duration(days: 2))),
              );
              expect(posted!['expiry_date'], isNull);
            } else {
              expect(posted, isNull);
              expect(
                find.textContaining('does not yet support batch expiry dates'),
                findsOneWidget,
              );
              await back(tester);
              await back(tester);
              expect(
                find.text(ProductExpiryField.format(today)),
                findsOneWidget,
              );
            }
            expect(tester.takeException(), isNull);
          },
          () => MockClient((request) async {
            if (request.method == 'POST') {
              posted = jsonDecode(request.body);
              return http.Response(successResponse(batches: 2), 201);
            }
            if (request.url.path.endsWith('/products/submit/')) {
              return http.Response(
                jsonEncode({
                  'capabilities': {
                    'initial_batches': true,
                    'initial_batch_expiry': supported,
                  },
                }),
                200,
              );
            }
            return status();
          }),
        );
      },
    );
  }

  for (final width in [390.0, 280.0]) {
    testWidgets(
      'expiry help supports tap long press hover and outside dismissal at $width',
      (tester) async {
        await http.runWithClient(() async {
          await open(tester, width: width, scale: width == 280 ? 2 : 1);
          await information(tester, selected: 'Snacks');
          await tapKey(tester, 'product-expiry-info');
          expect(find.text(ProductExpiryField.explanation), findsOneWidget);
          final rect = tester.getRect(
            find.text(ProductExpiryField.explanation),
          );
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(width));
          expect(rect.top, greaterThanOrEqualTo(0));
          expect(rect.bottom, lessThanOrEqualTo(844));
          await capture(tester, 'expiry-help-${width.toInt()}');
          await tester.tapAt(const Offset(10, 60));
          await tester.pumpAndSettle();
          expect(find.text(ProductExpiryField.explanation), findsNothing);
          final info = find.byKey(const ValueKey('product-expiry-info'));
          await tester.longPress(info);
          await tester.pumpAndSettle();
          expect(find.text(ProductExpiryField.explanation), findsOneWidget);
          Tooltip.dismissAllToolTips();
          await tester.pumpAndSettle();
          final mouse = await tester.createGesture(
            kind: ui.PointerDeviceKind.mouse,
          );
          await mouse.addPointer(location: Offset.zero);
          await mouse.moveTo(tester.getCenter(info));
          await tester.pump(const Duration(seconds: 1));
          await tester.pumpAndSettle();
          expect(find.text(ProductExpiryField.explanation), findsOneWidget);
          await mouse.removePointer();
          expect(tester.takeException(), isNull);
        }, () => MockClient((_) async => status()));
      },
    );
  }

  for (final (width, scale) in [
    (280.0, 2.0),
    (320.0, 1.3),
    (375.0, 1.0),
    (390.0, 1.0),
    (640.0, 1.0),
    (844.0, 1.0),
  ]) {
    testWidgets(
      'review sections edit existing steps and preserve all drafts at $width/$scale',
      (tester) async {
        await http.runWithClient(() async {
          await open(
            tester,
            width: width,
            height: width == 844 ? 390 : 844,
            scale: scale,
          );
          await information(tester, selected: 'Snacks');
          await field(tester, 'product-price', '30');
          await field(tester, 'product-quantity', '5');
          await field(tester, 'product-low-stock-threshold', '5');
          await expiryDate(tester, 'product-expiry');
          await next(tester);
          picker.files = [
            XFile.fromData(png, name: 'first.png'),
            XFile.fromData(Uint8List.fromList([...png, 2]), name: 'cover.png'),
          ];
          await tapKey(tester, 'add-product-image');
          await tapKey(tester, 'product-image-preview-1');
          await tapKey(tester, 'primary-product-image-1');
          await next(tester);
          expectStep(tester, 5);
          expect(find.byType(TextFormField), findsNothing);
          for (var step = 0; step < 4; step++) {
            final edit = find.byKey(ValueKey('review-edit-$step'));
            expect(
              find.descendant(
                of: edit,
                matching: find.byIcon(LucideIcons.chevronRight),
              ),
              findsOneWidget,
            );
            expect(tester.getSize(edit).height, greaterThanOrEqualTo(48));
          }
          final agreement = tester.widget<Checkbox>(
            find.byKey(const ValueKey('review-agree-checkbox')),
          );
          expect(agreement.shape, const CircleBorder());

          expect(find.text('₱30.00'), findsOneWidget);
          expect(find.text('5 units'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('review-low-stock-notice')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('review-tag-school')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('remove-product-image-0')),
            findsNothing,
          );
          final cover = tester
              .widget<ProductImage>(
                find.byKey(const ValueKey('review-product-image-0')),
              )
              .imageUrl;
          expect(cover, 'data:image/png;base64,${base64Encode([...png, 2])}');
          final coverCard = find.byKey(const ValueKey('review-photo-card-0'));
          final coverLabel = find.descendant(
            of: coverCard,
            matching: find.text('Cover'),
          );
          final imageRect = tester.getRect(
            find.byKey(const ValueKey('review-product-image-0')),
          );
          final labelRect = tester.getRect(coverLabel);
          expect(labelRect.top, greaterThanOrEqualTo(imageRect.top));
          expect(labelRect.bottom, lessThanOrEqualTo(imageRect.bottom));
          expect(find.text('Photo 2'), findsNothing);
          expect(
            find.descendant(of: coverCard, matching: find.byIcon(Icons.check)),
            findsNothing,
          );
          expect(
            find.descendant(
              of: coverCard,
              matching: find.byIcon(LucideIcons.check),
            ),
            findsNothing,
          );
          const approvalMessage =
              "Your product will be published after successful validation. Marketplace rules still apply.";
          expect(find.text(approvalMessage), findsOneWidget);
          expect(find.textContaining('Marketplace Admin'), findsNothing);
          final approval = find.byKey(
            const ValueKey('review-product-approval'),
          );
          final approvalText = tester.getRect(find.text(approvalMessage));
          expect(
            approvalText.left,
            closeTo(tester.getRect(approval).left + 12, .1),
          );
          expect(
            approvalText.top,
            greaterThan(tester.getRect(find.text('Product Publishing')).bottom),
          );
          await capture(tester, 'review-top-${width.toInt()}');
          await tester.ensureVisible(
            find.byKey(const ValueKey('review-low-stock-notice')),
          );
          await capture(tester, 'review-inventory-${width.toInt()}');
          await tester.ensureVisible(coverCard);
          await capture(tester, 'review-images-${width.toInt()}');
          await tester.ensureVisible(approval);
          await tester.pumpAndSettle();
          await capture(tester, 'review-approval-${width.toInt()}');
          await tapKey(tester, 'review-edit-0');
          expectStep(tester, 1);
          expect(
            tester
                .widget<TextFormField>(
                  find.byKey(const ValueKey('product-name')),
                )
                .controller!
                .text,
            'Test Notebook',
          );
          expect(
            find.byKey(const ValueKey('product-tag-school')),
            findsOneWidget,
          );
          await field(tester, 'product-name', 'Updated snack');
          await next(tester);
          await next(tester);
          await next(tester);
          expect(find.text('Updated snack'), findsOneWidget);
          await tapKey(tester, 'review-edit-1');
          expectStep(tester, 2);
          expect(
            tester
                .widget<TextFormField>(
                  find.byKey(const ValueKey('product-quantity')),
                )
                .controller!
                .text,
            '5',
          );
          expect(find.byTooltip('Clear expiry date'), findsOneWidget);
          await field(tester, 'product-quantity', '6');
          await next(tester);
          await next(tester);
          expect(find.text('6 units'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('review-low-stock-notice')),
            findsNothing,
          );
          await tapKey(tester, 'review-edit-3');
          expectStep(tester, 4);
          expect(find.byKey(const ValueKey('product-cover-1')), findsOneWidget);
          expect(find.text('2 of 6'), findsOneWidget);
          await next(tester);
          expect(
            tester
                .widget<ProductImage>(
                  find.byKey(const ValueKey('review-product-image-0')),
                )
                .imageUrl,
            cover,
          );
          await back(tester);
          expectStep(tester, 4);
          expect(find.byKey(const ValueKey('product-cover-1')), findsOneWidget);
          expect(tester.takeException(), isNull);
        }, () => MockClient((_) async => status()));
      },
    );
  }

  for (final batch in [false, true]) {
    for (final invalidQuantity in ['', '-1']) {
      testWidgets(
        'final submission rechecks retained ${batch ? 'batch' : 'standard'} inputs with ${invalidQuantity.isEmpty ? 'missing' : 'invalid'} quantity',
        (tester) async {
          var posts = 0;
          await http.runWithClient(
            () async {
              await open(tester);
              await information(tester, selected: 'Snacks');
              await field(tester, 'product-price', '30');
              if (batch) await tapKey(tester, 'inventory-fifo');
              final key = batch ? 'batch-quantity-1' : 'product-quantity';
              await field(tester, key, '5');
              final quantity = tester
                  .widget<TextFormField>(find.byKey(ValueKey(key)))
                  .controller!;
              if (batch) await batchDate(tester, 1);
              await next(tester);
              await next(tester);
              expectStep(tester, 5);
              quantity.text = invalidQuantity;
              await tapKey(tester, 'review-agree-checkbox');
              await tapKey(tester, 'submit-product');
              expectStep(tester, 2);
              expect(quantity.text, invalidQuantity);
              expect(
                find.byKey(const ValueKey('product-submit-error')),
                findsOneWidget,
              );
              final expectedError = batch
                  ? 'Batch 1: ${invalidQuantity.isEmpty ? 'Batch quantity is required.' : 'Enter a whole-number batch quantity greater than 0.'}'
                  : invalidQuantity.isEmpty
                  ? 'Stock quantity is required.'
                  : 'Please enter a valid stock quantity.';
              expect(
                tester
                    .widget<Text>(
                      find.byKey(const ValueKey('product-submit-error')),
                    )
                    .data,
                expectedError,
              );
              expect(posts, 0);
              expect(find.text('Product Submitted!'), findsNothing);
            },
            () => MockClient((request) async {
              if (request.method == 'POST') posts++;
              return status();
            }),
          );
        },
      );
    }
  }

  testWidgets(
    'zero stock review notice is informational and does not disable submit',
    (tester) async {
      await http.runWithClient(() async {
        await open(tester);
        await information(tester);
        await field(tester, 'product-low-stock-threshold', '0');
        await inventory(tester, quantity: '0');
        await next(tester);
        expect(
          find.byKey(const ValueKey('review-low-stock-notice')),
          findsOneWidget,
        );
        expect(
          tester
              .widget<FilledButton>(
                find.byKey(const ValueKey('submit-product')),
              )
              .onPressed,
          isNotNull,
        );
      }, () => MockClient((_) async => status()));
    },
  );

  testWidgets('category popup stays aligned after keyboard inset changes', (
    tester,
  ) async {
    await http.runWithClient(() async {
      await open(tester);
      await field(tester, 'product-name', 'Menu alignment fixture');
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      final anchor = find.byKey(const ValueKey('product-category'));
      await tester.ensureVisible(anchor);
      await tester.tap(anchor);
      await tester.pumpAndSettle();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      final fieldRect = tester.getRect(anchor);
      final menu = find
          .ancestor(
            of: find.byType(MenuItemButton).first,
            matching: find.byType(Material),
          )
          .first;
      final menuRect = tester.getRect(menu);
      expect(menuRect.left, closeTo(fieldRect.left, 1));
      expect(menuRect.right, closeTo(fieldRect.right, 1));
      expect(menuRect.top, closeTo(fieldRect.bottom + 4, 1));
      await capture(tester, 'category-keyboard-alignment');
      await tester.tap(find.text('Snacks').last);
      await tester.pumpAndSettle();
      expect(find.text('Snacks'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, () => MockClient((_) async => status()));
  });

  for (final width in [280.0, 390.0, 640.0]) {
    testWidgets('category menu edges match the input at $width', (
      tester,
    ) async {
      await http.runWithClient(() async {
        await open(tester, width: width);
        await category(tester, 'School Supplies');
        final anchor = find.byKey(const ValueKey('product-category'));
        await tester.ensureVisible(anchor);
        final before = tester.getRect(anchor);
        await tester.tap(anchor);
        await tester.pumpAndSettle();
        final menu = find
            .ancestor(
              of: find.byType(MenuItemButton).first,
              matching: find.byType(Material),
            )
            .first;
        final rect = tester.getRect(menu);
        expect(rect.left, closeTo(before.left, 1));
        expect(rect.right, closeTo(before.right, 1));
        expect(rect.top, closeTo(before.bottom + 4, 1));
        expect(rect.width, closeTo(before.width, 1));
        await capture(tester, 'category-aligned-${width.toInt()}');
        await tester.tapAt(const Offset(150, 60));
        await tester.pumpAndSettle();
        expect(find.byType(MenuItemButton), findsNothing);
        expect(find.text('School Supplies'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, () => MockClient((_) async => status()));
    });
  }

  group('pickup spot in Details', () {
    testWidgets(
      'prefills seller default, submits blank override, and keeps five steps',
      (tester) async {
        final bodies = <Map<String, dynamic>>[];
        await http.runWithClient(
          () async {
            await open(tester);
            final input = tester.widget<TextFormField>(
              find.byKey(const ValueKey('product-pickup-spot')),
            );
            expect(input.controller!.text, 'CITC Building Lobby');
            final inner = tester.widget<TextField>(
              find.descendant(
                of: find.byKey(const ValueKey('product-pickup-spot')),
                matching: find.byType(TextField),
              ),
            );
            expect(inner.maxLength, 180);
            expect(inner.decoration!.hintText, 'Enter pickup location');
            expect(find.text('Pickup Spot *'), findsOneWidget);
            expect(
              find.text(
                'Your default pickup location is filled in. You can change it for this product.',
              ),
              findsOneWidget,
            );
            await review(tester);
            expect(find.text('Pickup Spot'), findsOneWidget);
            expect(find.text('CITC Building Lobby'), findsOneWidget);
            expect(find.text('Pickup'), findsNothing);
            expect(
              find.byKey(const ValueKey('review-pickup-change')),
              findsNothing,
            );
            expect(
              find.byKey(const ValueKey('pickup-spot-field')),
              findsNothing,
            );
            await submit(tester);
            expect(bodies.single['pickup_spot'], '');
          },
          () => MockClient((request) async {
            if (request.method == 'GET') return status();
            expect(request.url.path, '/api/seller/products/submit/');
            bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
            return http.Response(successResponse(), 201);
          }),
        );
      },
    );

    testWidgets(
      'changing the Details spot overrides without altering seller default',
      (tester) async {
        final posts = <String>[];
        Map<String, dynamic>? product;
        await http.runWithClient(
          () async {
            await open(tester);
            await field(tester, 'product-pickup-spot', 'Main Canteen');
            await review(tester);
            expect(find.text('Pickup Spot'), findsOneWidget);
            expect(find.text('Main Canteen'), findsOneWidget);
            await submit(tester);
            expect(posts, ['/api/seller/products/submit/']);
            expect(product!['pickup_spot'], 'Main Canteen');
          },
          () => MockClient((request) async {
            if (request.method == 'GET') return status();
            posts.add(request.url.path);
            product = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(successResponse(), 201);
          }),
        );
      },
    );

    testWidgets(
      'first seller listing requires Details spot then saves default before product',
      (tester) async {
        final posts = <String>[];
        Map<String, dynamic>? savedDefault, product;
        await http.runWithClient(
          () async {
            await open(tester);
            final input = tester.widget<TextFormField>(
              find.byKey(const ValueKey('product-pickup-spot')),
            );
            expect(input.controller!.text, isEmpty);
            expect(
              find.text(
                'Buyers will collect orders here. This location will be saved as your default.',
              ),
              findsOneWidget,
            );
            await field(tester, 'product-name', 'Test Notebook');
            await category(tester, 'Snacks');
            await field(
              tester,
              'product-description',
              'A test-only ruled notebook.',
            );
            await next(tester);
            expectStep(tester, 1);
            expect(find.text('Enter a pickup spot'), findsWidgets);
            expect(posts, isEmpty);
            await field(tester, 'product-pickup-spot', 'CITC Lobby');
            await next(tester);
            expectStep(tester, 2);
            await inventory(tester);
            await next(tester);
            expectStep(tester, 5);
            expect(find.text('Pickup Spot'), findsOneWidget);
            expect(find.text('CITC Lobby'), findsOneWidget);
            await submit(tester);
            expect(
              find.text('Where do buyers pick up your items?'),
              findsNothing,
            );
            expect(
              find.byKey(const ValueKey('pickup-spot-field')),
              findsNothing,
            );
            expect(posts, [
              '/api/mobile/seller/pickup-spot/',
              '/api/seller/products/submit/',
            ]);
            expect(savedDefault, {'default_pickup_spot': 'CITC Lobby'});
            expect(product!['pickup_spot'], '');
          },
          () => MockClient((request) async {
            if (request.method == 'GET') return status(defaultPickupSpot: '');
            posts.add(request.url.path);
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            if (request.url.path == '/api/mobile/seller/pickup-spot/') {
              savedDefault = body;
              return http.Response(
                jsonEncode({
                  'default_pickup_spot': body['default_pickup_spot'],
                }),
                200,
              );
            }
            product = body;
            return http.Response(successResponse(), 201);
          }),
        );
      },
    );

    testWidgets(
      'Details Edit from Review returns to prefilled spot and retains edits',
      (tester) async {
        await http.runWithClient(() async {
          await open(tester);
          await review(tester);
          await tapKey(tester, 'review-edit-0');
          expectStep(tester, 1);
          expect(
            tester
                .widget<TextFormField>(
                  find.byKey(const ValueKey('product-pickup-spot')),
                )
                .controller!
                .text,
            'CITC Building Lobby',
          );
          await field(tester, 'product-pickup-spot', 'Main Canteen');
          await next(tester);
          await next(tester);
          await next(tester);
          expectStep(tester, 5);
          expect(find.text('Main Canteen'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('review-pickup-change')),
            findsNothing,
          );
        }, () => MockClient((_) async => status()));
      },
    );
  });

  for (final otherGroups in [false, true]) {
    testWidgets(
      'cheaper variant saves starting price 235 with other groups=$otherGroups',
      (tester) async {
        Map<String, dynamic>? payload;
        await http.runWithClient(
          () async {
            await open(tester);
            await information(tester);
            await field(tester, 'product-price', '250.00');
            await field(tester, 'product-quantity', '9');
            await next(tester, skipOptions: false);
            await tapKey(tester, 'add-variant-group');
            await field(tester, 'option-sheet-name', 'Size');
            await field(tester, 'option-sheet-0-name', 'Regular');
            await field(tester, 'option-sheet-0-stock', '20');
            if (otherGroups) {
              await tapKey(tester, 'option-sheet-save');
              expect(find.byType(SnackBar), findsNothing);
              await tapKey(tester, 'add-variant-group');
              await field(tester, 'option-sheet-name', 'Sweetness');
              for (var i = 0; i < 3; i++) {
                if (i > 0) await tapKey(tester, 'option-sheet-add-option');
                await field(
                  tester,
                  'option-sheet-$i-name',
                  ['Normal', 'Less', 'Extra'][i],
                );
                await field(
                  tester,
                  'option-sheet-$i-stock',
                  ['5', '6', '7'][i],
                );
              }
              await field(tester, 'option-sheet-2-price', '275.00');
              await tapKey(tester, 'option-sheet-save');
              await tapKey(tester, 'add-addon-group');
              await field(tester, 'option-sheet-name', 'Extras');
              await field(tester, 'option-sheet-0-name', 'Rice');
              await field(tester, 'option-sheet-0-price', '15.00');
              await tapKey(tester, 'option-sheet-save');
              expect(find.byType(SnackBar), findsNothing);
              await tester.ensureVisible(find.text('Size'));
              await tester.tap(find.text('Size'));
              await tester.pumpAndSettle();
              await field(tester, 'option-sheet-0-price', '230.00');
              await tapKey(tester, 'option-sheet-cancel');
              await tester.tap(find.text('Discard'));
              await tester.pumpAndSettle();
              expect(find.text('Regular'), findsOneWidget);
              expect(find.text('\u20b1250'), findsNWidgets(3));
              expect(find.text('Normal'), findsOneWidget);
              expect(find.text('Less'), findsOneWidget);
              expect(find.text('Extra'), findsOneWidget);
              expect(find.text('\u20b1275'), findsOneWidget);
              expect(find.byType(SnackBar), findsNothing);
              await tester.tap(find.text('Size'));
              await tester.pumpAndSettle();
            }
            await tapKey(tester, 'option-sheet-add-option');
            await field(tester, 'option-sheet-1-name', 'Half');
            await field(tester, 'option-sheet-1-stock', '10');
            await field(tester, 'option-sheet-1-price', '235.00');
            await tapKey(tester, 'option-sheet-save');
            expect(
              find.text(
                'Selling price changed to \u20b1235.00, the cheapest option.',
              ),
              findsOneWidget,
            );
            expect(find.text('Regular'), findsOneWidget);
            expect(find.text('\u20b1250'), findsOneWidget);
            expect(find.text('Half'), findsOneWidget);
            expect(find.text('\u20b1235'), findsNWidgets(otherGroups ? 3 : 1));
            expect(find.textContaining('Price from'), findsNothing);
            if (otherGroups) {
              expect(find.text('Normal'), findsOneWidget);
              expect(find.text('Less'), findsOneWidget);
              expect(find.text('Extra'), findsOneWidget);
              expect(find.text('\u20b1260'), findsOneWidget);
              expect(find.text('Rice'), findsOneWidget);
              expect(find.text('+\u20b115'), findsOneWidget);
            }
            await capture(tester, 'cheaper-variant-$otherGroups');
            // Let the requested floating notice finish before tapping the footer.
            await tester.pump(const Duration(seconds: 5));
            await tester.pumpAndSettle();
            await tapKey(tester, 'product-step-1');
            expect(
              tester
                  .widget<TextFormField>(
                    find.byKey(const ValueKey('product-price')),
                  )
                  .controller!
                  .text,
              '235.00',
            );
            await next(tester, skipOptions: false);
            await next(tester, skipOptions: false);
            await next(tester);
            expectStep(tester, 5);
            expect(find.text('Starting Price'), findsOneWidget);
            expect(find.text('Buyers See'), findsNothing);
            expect(find.text('from ₱235.00'), findsNothing);
            await submit(tester);
            expect(payload!['price'], '235.00');
            expect(payload!['stock'], otherGroups ? 48 : 30);
            final groups = (payload!['customization_options'] as List)
                .cast<Map<String, dynamic>>();
            final size = groups.firstWhere((group) => group['name'] == 'Size');
            expect(
              (size['options'] as List).map((option) => option['extra_price']),
              ['15.00', '0.00'],
            );
            final buyerGroup = ProductCustomizationGroup.fromJson(size);
            expect(
              buyerGroup.options.map(
                (option) => option.priceLabelFor(buyerGroup, 235),
              ),
              ['\u20b1250.00', '\u20b1235.00'],
            );
            if (otherGroups) {
              final sweetness = groups.firstWhere(
                (group) => group['name'] == 'Sweetness',
              );
              expect(
                (sweetness['options'] as List).map(
                  (option) => option['extra_price'],
                ),
                ['0.00', '0.00', '25.00'],
              );
              final addon = groups.firstWhere(
                (group) => group['name'] == 'Extras',
              );
              expect(addon['options'], [
                {'name': 'Rice', 'extra_price': '15.00', 'track_stock': false},
              ]);
            }
            expect(tester.takeException(), isNull);
          },
          () => MockClient((request) async {
            if (request.method == 'GET') return status();
            payload = jsonDecode(request.body) as Map<String, dynamic>;
            final response =
                jsonDecode(successResponse()) as Map<String, dynamic>;
            response['product']['price'] = payload!['price'];
            return http.Response(jsonEncode(response), 201);
          }),
        );
      },
    );
  }

  for (final scenario in [
    'Options cheaper',
    'Options valid',
    'Review cheaper',
  ]) {
    testWidgets('price sync before validation: $scenario', (tester) async {
      Map<String, dynamic>? payload;
      await http.runWithClient(
        () async {
          await open(tester);
          await information(tester);
          await field(tester, 'product-price', '250.00');
          final price = tester
              .widget<TextFormField>(
                find.byKey(const ValueKey('product-price')),
              )
              .controller!;
          await field(tester, 'product-quantity', '9');
          await next(tester, skipOptions: false);
          await tapKey(tester, 'add-variant-group');
          await field(tester, 'option-sheet-name', 'Size');
          await field(tester, 'option-sheet-0-name', 'Regular');
          await field(tester, 'option-sheet-0-stock', '20');
          await tapKey(tester, 'option-sheet-add-option');
          await field(tester, 'option-sheet-1-name', 'Half');
          await field(tester, 'option-sheet-1-price', '235.00');
          await field(tester, 'option-sheet-1-stock', '10');
          await tapKey(tester, 'option-sheet-save');
          expect(price.text, '235.00');
          await tester.pump(const Duration(seconds: 5));
          await tester.pumpAndSettle();
          expect(find.byType(SnackBar), findsNothing);

          if (scenario == 'Options cheaper') {
            await tapKey(tester, 'product-step-1');
            await field(tester, 'product-price', '250.00');
            await next(tester, skipOptions: false);
            expectStep(tester, 3);
            expect(price.text, '250.00');
          }
          await next(tester, skipOptions: false);
          expectStep(tester, 4);
          expect(price.text, '235.00');
          expect(
            find.text('Variant price must be at least the selling price.'),
            findsNothing,
          );
          if (scenario == 'Options cheaper') {
            expect(
              find.text(
                'Selling price changed to \u20b1235.00, the cheapest option.',
              ),
              findsOneWidget,
            );
            await tester.pump(const Duration(seconds: 5));
            await tester.pumpAndSettle();
          } else {
            expect(find.byType(SnackBar), findsNothing);
          }
          await next(tester);
          expectStep(tester, 5);
          if (scenario == 'Review cheaper') {
            // Isolate Submit's guard without crossing Options again. The UI
            // currently only lets the timeline jump to earlier steps.
            price.text = '250.00';
            await tester.pump();
          }
          await submit(tester);
          expect(result, isTrue);
          expect(find.byType(SnackBar), findsNothing);
          expect(payload!['price'], '235.00');
          expect(payload!['stock'], 30);
          final groups = payload!['customization_options'] as List;
          expect(
            (groups.single['options'] as List).map(
              (option) => option['extra_price'],
            ),
            ['15.00', '0.00'],
          );
          expect(tester.takeException(), isNull);
        },
        () => MockClient((request) async {
          if (request.method == 'GET') return status();
          expect(request.url.path, '/api/seller/products/submit/');
          payload = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(successResponse(), 201);
        }),
      );
    });
  }

  testWidgets(
    'option variant and add-on photos survive saved cards, cancelled edits, and submit JSON',
    (tester) async {
      Map<String, dynamic>? payload;
      Future<void> choosePhoto(String key) async {
        final target = find.byKey(ValueKey(key));
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(target);
          await Future<void>.delayed(const Duration(milliseconds: 120));
        });
        await tester.pumpAndSettle();
      }

      await http.runWithClient(
        () async {
          await open(tester, width: 360);
          await information(tester);
          await field(tester, 'product-price', '45.00');
          await field(tester, 'product-quantity', '9');
          await next(tester, skipOptions: false);
          await tapKey(tester, 'add-variant-group');
          await field(tester, 'option-sheet-name', 'Size');
          await field(tester, 'option-sheet-0-name', 'Regular');
          await field(tester, 'option-sheet-0-stock', '3');
          picker.file = XFile.fromData(png, name: 'variant.png');
          await choosePhoto('option-sheet-0-photo');
          expect(
            find.byKey(const ValueKey('option-sheet-0-photo-remove')),
            findsOneWidget,
          );
          await tapKey(tester, 'option-sheet-save');
          expect(find.byType(OptionImageThumb), findsOneWidget);
          expect(picker.singleWidths, contains(800));

          await tester.tap(find.text('Size'));
          await tester.pumpAndSettle();
          await tapKey(tester, 'option-sheet-0-photo-remove');
          await tapKey(tester, 'option-sheet-cancel');
          expect(find.text('Discard Changes?'), findsOneWidget);
          await tester.tap(find.text('Discard'));
          await tester.pumpAndSettle();
          expect(find.byType(OptionImageThumb), findsOneWidget);

          await tapKey(tester, 'add-addon-group');
          await field(tester, 'option-sheet-name', 'Extras');
          await field(tester, 'option-sheet-0-name', 'Rice');
          await field(tester, 'option-sheet-0-price', '15.00');
          picker.file = XFile.fromData(jpeg, name: 'addon.jpg');
          await choosePhoto('option-sheet-0-photo');
          await tapKey(tester, 'option-sheet-add-option');
          await field(tester, 'option-sheet-1-name', 'No photo');
          await field(tester, 'option-sheet-1-price', '5.00');
          await tapKey(tester, 'option-sheet-save');
          expect(find.byType(OptionImageThumb), findsNWidgets(2));
          await next(tester, skipOptions: false);
          expectStep(tester, 4);
          final note = find.byKey(const ValueKey('option-photos-note'));
          await tester.ensureVisible(note);
          await tester.pumpAndSettle();
          expect(note, findsOneWidget);
          expect(
            find.descendant(of: note, matching: find.text('Option Photos (2)')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: note, matching: find.text('Regular')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: note, matching: find.text('Rice')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: note, matching: find.textContaining('+')),
            findsNothing,
          );
          expect(
            find.descendant(of: note, matching: find.byType(OptionImageThumb)),
            findsNWidgets(2),
          );
          expect(
            find.text('Option photos are separate from your product gallery.'),
            findsOneWidget,
          );
          expect(find.text('0 of 6'), findsOneWidget);
          expect(
            tester
                .widget<FilledButton>(
                  find.byKey(const ValueKey('continue-product')),
                )
                .onPressed,
            isNotNull,
          );
          picker.file = null;
          picker.files = [XFile.fromData(png, name: 'product-cover.png')];
          await tapKey(tester, 'add-product-image');
          expect(find.text('1 of 6'), findsOneWidget);
          expect(note, findsOneWidget);
          expect(
            find.descendant(of: note, matching: find.byType(OptionImageThumb)),
            findsNWidgets(2),
          );
          await next(tester);
          await submit(tester);
          final groups = payload!['customization_options'] as List;
          final variant = groups.singleWhere((g) => g['name'] == 'Size');
          final addon = groups.singleWhere((g) => g['name'] == 'Extras');
          final variantPhoto = variant['options'][0]['image'] as String;
          final addonPhoto = addon['options'][0]['image'] as String;
          expect(variantPhoto, 'data:image/png;base64,${base64Encode(png)}');
          expect(addonPhoto, 'data:image/jpeg;base64,${base64Encode(jpeg)}');
          expect((addon['options'][1] as Map).containsKey('image'), isFalse);
          expect(variant['options'][0]['stock'], 3);
          expect(addon['options'][0]['track_stock'], isFalse);
          expect(tester.takeException(), isNull);
        },
        () => MockClient((request) async {
          if (request.method == 'GET') return status();
          payload = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(successResponse(), 201);
        }),
      );
    },
  );

  testWidgets('option photo uses existing non-image and 5 MB validation', (
    tester,
  ) async {
    await http.runWithClient(() async {
      await open(tester, width: 360);
      await information(tester);
      await field(tester, 'product-price', '45');
      await field(tester, 'product-quantity', '9');
      await next(tester, skipOptions: false);
      await tapKey(tester, 'add-addon-group');
      await field(tester, 'option-sheet-name', 'Extras');
      await field(tester, 'option-sheet-0-name', 'Rice');

      Future<void> choose() async {
        final photo = find.byKey(const ValueKey('option-sheet-0-photo'));
        await tester.ensureVisible(photo);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(photo);
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pumpAndSettle();
      }

      picker.file = null;
      await choose();
      expect(
        find.byKey(const ValueKey('option-sheet-0-photo-remove')),
        findsNothing,
      );
      picker.file = XFile.fromData(
        Uint8List.fromList([0, 1, 2, 3]),
        name: 'not-image.bin',
      );
      await choose();
      final list = find.byType(ListView);
      await tester.drag(list, const Offset(0, -650));
      await tester.pumpAndSettle();
      expect(
        find.text('This file is not a readable image. Choose another photo.'),
        findsOneWidget,
      );
      picker.file = XFile.fromData(
        Uint8List(5 * 1024 * 1024 + 1),
        name: 'oversized.png',
      );
      await choose();
      await tester.drag(list, const Offset(0, -650));
      await tester.pumpAndSettle();
      expect(find.text('Choose an image no larger than 5 MB.'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('option-sheet-0-photo-remove')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    }, () => MockClient((request) async => status()));
  });

  testWidgets(
    'Options validates variants, reviews sizes and submits stock 17',
    (tester) async {
      Map<String, dynamic>? payload;
      await http.runWithClient(
        () async {
          await open(tester);
          await information(tester);
          await field(tester, 'product-price', '250.00');
          await field(tester, 'product-quantity', '9');
          await next(tester, skipOptions: false);
          expectStep(tester, 3);
          expect(find.text('Options (Optional)'), findsOneWidget);
          await tapKey(tester, 'add-variant-group');
          await tapKey(tester, 'option-sheet-save');
          expect(find.text('Enter a group name'), findsOneWidget);
          expect(find.text('Stock quantity is required.'), findsOneWidget);
          await field(tester, 'option-sheet-name', 'Size');
          for (var i = 0; i < 3; i++) {
            if (i > 0) await tapKey(tester, 'option-sheet-add-option');
            await field(tester, 'option-sheet-$i-name', ['S', 'M', 'L'][i]);
            await field(tester, 'option-sheet-$i-stock', ['5', '8', '4'][i]);
          }
          await field(tester, 'option-sheet-2-price', '270.00');
          await capture(tester, 'options-variants');
          await tapKey(tester, 'option-sheet-save');
          expect(find.text('Variant · Choose 1'), findsOneWidget);
          expect(find.byType(SnackBar), findsNothing);
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('continue-product')),
              matching: find.text('Continue'),
            ),
            findsOneWidget,
          );
          await capture(tester, 'options-saved-variants');
          await tester.tap(find.byType(BackButton));
          await tester.pumpAndSettle();
          expectStep(tester, 2);
          expect(
            find.text('Stock is managed individually for each variant.'),
            findsOneWidget,
          );
          expect(find.byKey(const ValueKey('product-quantity')), findsNothing);
          expect(
            find.byKey(const ValueKey('product-inventory-method')),
            findsNothing,
          );
          await next(tester, skipOptions: false);
          await next(tester, skipOptions: false);
          expectStep(tester, 4);
          await next(tester);
          expectStep(tester, 5);
          expect(find.text('Starting Price'), findsOneWidget);
          expect(find.text('Buyers See'), findsNothing);
          expect(find.byType(OptionListRows), findsOneWidget);
          expect(find.text('Size'), findsOneWidget);
          expect(find.text('S'), findsOneWidget);
          expect(find.text('M'), findsOneWidget);
          expect(find.text('L'), findsOneWidget);
          expect(find.text('\u20b1250'), findsNWidgets(2));
          expect(find.text('\u20b1270'), findsOneWidget);
          expect(find.text('5 left'), findsOneWidget);
          expect(find.text('8 left'), findsOneWidget);
          expect(find.text('4 left'), findsOneWidget);
          expect(find.text('Required'), findsOneWidget);
          expect(find.text('17 units in stock'), findsOneWidget);
          expect(find.text('Variant · Choose 1'), findsOneWidget);
          expect(find.text('Variant Stock'), findsOneWidget);
          expect(find.text('Total Variant Stock'), findsOneWidget);
          expect(find.text('17 units'), findsOneWidget);
          await tapKey(tester, 'review-edit-2');
          expectStep(tester, 3);
          await tester.tap(find.text('Size'));
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<TextFormField>(
                  find.byKey(const ValueKey('option-sheet-name')),
                )
                .controller!
                .text,
            'Size',
          );
          await field(tester, 'option-sheet-0-price', '260.00');
          await tapKey(tester, 'option-sheet-cancel');
          expect(find.text('Discard Changes?'), findsOneWidget);
          await tester.tap(find.text('Discard'));
          await tester.pumpAndSettle();
          expect(find.text('S'), findsOneWidget);
          expect(find.text('M'), findsOneWidget);
          expect(find.text('L'), findsOneWidget);
          expect(find.text('\u20b1250'), findsNWidgets(2));
          expect(find.text('\u20b1270'), findsOneWidget);
          await next(tester, skipOptions: false);
          await next(tester);
          await submit(tester);
          expect(payload!['stock'], 17);
          expect(payload!['customization_enabled'], isTrue);
          expect(payload!['inventory_method'], 'simple');
          expect(payload!.containsKey('initial_batches'), isFalse);
          final groups = payload!['customization_options'] as List;
          expect(groups.single['options'][2]['extra_price'], '20.00');
          expect(groups.single['options'][0]['low_stock_threshold'], 5);
        },
        () => MockClient((request) async {
          if (request.method == 'GET') return status();
          payload = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(successResponse(), 201);
        }),
      );
    },
  );

  testWidgets('Options submits untracked add-ons and validates max choices', (
    tester,
  ) async {
    Map<String, dynamic>? payload;
    await http.runWithClient(
      () async {
        await open(tester);
        await information(tester, selected: 'Snacks');
        await field(tester, 'product-price', '25.50');
        await field(tester, 'product-quantity', '9');
        await next(tester, skipOptions: false);
        await tapKey(tester, 'add-addon-group');
        await field(tester, 'option-sheet-name', 'Add-ons');
        await field(tester, 'option-sheet-0-name', 'Extra rice');
        await field(tester, 'option-sheet-0-price', '15.00');
        await tapKey(tester, 'option-sheet-add-option');
        await field(tester, 'option-sheet-1-name', 'Egg');
        await field(tester, 'option-sheet-1-price', '12.00');
        await tapKey(tester, 'option-sheet-max-plus');
        await tapKey(tester, 'option-sheet-max-plus');
        expect(find.text('Add-ons · Up to 2'), findsOneWidget);
        expect(
          tester
              .widget<IconButton>(
                find.byKey(const ValueKey('option-sheet-max-plus')),
              )
              .onPressed,
          isNull,
        );
        await capture(tester, 'options-addons');
        await tapKey(tester, 'option-sheet-save');
        await capture(tester, 'options-saved-addons');
        await tapKey(tester, 'product-step-1');
        expect(find.byKey(const ValueKey('product-quantity')), findsOneWidget);
        await next(tester, skipOptions: false);
        await next(tester, skipOptions: false);
        await next(tester);
        expectStep(tester, 5);
        expect(find.text('Selling Price'), findsOneWidget);
        expect(find.text('Buyers See'), findsNothing);
        expect(find.byType(OptionListRows), findsOneWidget);
        expect(find.text('Add-ons'), findsOneWidget);
        expect(find.text('Extra rice'), findsOneWidget);
        expect(find.text('+\u20b115'), findsOneWidget);
        expect(find.text('Egg'), findsOneWidget);
        expect(find.text('+\u20b112'), findsOneWidget);
        expect(find.text('Optional'), findsOneWidget);
        expect(find.text('Stock not tracked'), findsOneWidget);
        expect(find.text('Add-ons · Up to 2'), findsOneWidget);
        expect(find.text('Standard Stock'), findsOneWidget);
        expect(find.text('Available Stock'), findsOneWidget);
        await submit(tester);
        expect(payload!['stock'], 9);
        final group = (payload!['customization_options'] as List).single;
        expect(group['selection'], 'multiple');
        expect(group['required'], isFalse);
        expect(group['max_select'], 2);
        for (final option in group['options']) {
          expect(option['track_stock'], isFalse);
          expect(option.containsKey('stock'), isFalse);
        }
      },
      () => MockClient((request) async {
        if (request.method == 'GET') return status();
        payload = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(successResponse(), 201);
      }),
    );
  });

  for (final (width, height, scale) in [
    (280.0, 844.0, 2.0),
    (320.0, 844.0, 1.3),
    (375.0, 812.0, 1.0),
    (390.0, 844.0, 1.0),
    (640.0, 900.0, 1.0),
    (844.0, 390.0, 1.0),
  ]) {
    testWidgets('stock summary and restoration $width/$height/$scale', (
      tester,
    ) async {
      await http.runWithClient(() async {
        await open(tester, width: width, height: height, scale: scale);
        await information(tester);
        await field(tester, 'product-price', '25.50');
        await field(tester, 'product-quantity', '9');
        await next(tester, skipOptions: false);
        await tapKey(tester, 'add-addon-group');
        await field(tester, 'option-sheet-name', 'Extras');
        await field(tester, 'option-sheet-0-name', 'Gift wrap');
        await field(tester, 'option-sheet-0-price', '5');
        await tapKey(tester, 'option-sheet-save');
        await back(tester);
        expect(find.byKey(const ValueKey('product-quantity')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('variant-stock-summary')),
          findsNothing,
        );
        await next(tester, skipOptions: false);
        await tapKey(tester, 'add-variant-group');
        await field(tester, 'option-sheet-name', 'Size');
        await field(tester, 'option-sheet-0-name', 'Regular');
        await field(tester, 'option-sheet-0-stock', '7');
        await tapKey(tester, 'option-sheet-save');
        await back(tester);
        expect(find.byKey(const ValueKey('product-quantity')), findsNothing);
        expect(
          find.byKey(const ValueKey('product-inventory-method')),
          findsNothing,
        );
        final summary = find.byKey(const ValueKey('variant-stock-summary'));
        expect(
          find.descendant(of: summary, matching: find.text('7 units')),
          findsOneWidget,
        );
        final total = find.descendant(
          of: summary,
          matching: find.text('7 units'),
        );
        final title = find.descendant(
          of: summary,
          matching: find.text('Total Variant Stock'),
        );
        final edit = find.byKey(const ValueKey('edit-variant-stock'));
        final editLabel = find.descendant(
          of: edit,
          matching: find.text('Edit Options'),
        );
        expect(
          tester.getRect(total).right,
          closeTo(tester.getRect(summary).right - 12, 1),
        );
        expect(
          tester.getRect(editLabel).left,
          closeTo(tester.getRect(title).left, 1),
        );
        expect(tester.getSize(edit).height, greaterThanOrEqualTo(48));
        expect(
          find.descendant(
            of: edit,
            matching: find.byIcon(LucideIcons.chevronRight),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: summary,
            matching: find.text(
              'Stock is managed individually for each variant.',
            ),
          ),
          findsOneWidget,
        );
        await tapKey(tester, 'edit-variant-stock');
        expectStep(tester, 3);
        final size = find.text('Size');
        await tester.ensureVisible(size);
        await tester.tap(size);
        await tester.pumpAndSettle();
        final delete = find.byKey(const ValueKey('option-sheet-delete'));
        if (delete.evaluate().isEmpty) {
          final scroll = find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first;
          await tester.scrollUntilVisible(delete, 100, scrollable: scroll);
        }
        await tapKey(tester, 'option-sheet-delete');
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        await back(tester);
        expect(
          find.byKey(const ValueKey('variant-stock-summary')),
          findsNothing,
        );
        final quantity = tester.widget<TextFormField>(
          find.byKey(const ValueKey('product-quantity')),
        );
        expect(quantity.controller!.text, '9');
        expect(tester.takeException(), isNull);
      }, () => MockClient((_) async => status()));
    });
  }

  testWidgets(
    'adding variants disables restock tracking without discarding batches',
    (tester) async {
      await http.runWithClient(() async {
        await open(tester);
        await information(tester, selected: 'Snacks');
        await field(tester, 'product-price', '25.50');
        await tapKey(tester, 'inventory-fifo');
        await field(tester, 'batch-quantity-1', '7');
        await batchDate(tester, 1);
        await next(tester, skipOptions: false);
        await tapKey(tester, 'add-variant-group');
        await field(tester, 'option-sheet-name', 'Size');
        await field(tester, 'option-sheet-0-name', 'Regular');
        await field(tester, 'option-sheet-0-stock', '7');
        await tapKey(tester, 'option-sheet-save');
        await tapKey(tester, 'product-step-1');
        expect(
          find.text('Stock is managed individually for each variant.'),
          findsOneWidget,
        );
        expect(
          find.text('Restock-date tracking is off for products with variants.'),
          findsOneWidget,
        );
        expect(find.byType(ProductExpiryField), findsOneWidget);
        await next(tester, skipOptions: false);
        await tester.tap(find.text('Size'));
        await tester.pumpAndSettle();
        await tapKey(tester, 'option-sheet-delete');
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        await tapKey(tester, 'product-step-1');
        await tapKey(tester, 'inventory-fifo');
        expect(
          tester
              .widget<TextFormField>(
                find.byKey(const ValueKey('batch-quantity-1')),
              )
              .controller!
              .text,
          '7',
        );
        expect(tester.takeException(), isNull);
      }, () => MockClient((_) async => status()));
    },
  );

  testWidgets(
    'empty Options skips to Photos and Android back retains all five steps',
    (tester) async {
      await http.runWithClient(() async {
        await open(tester);
        await information(tester);
        await field(tester, 'product-price', '25.50');
        await field(tester, 'product-quantity', '9');
        await next(tester, skipOptions: false);
        expectStep(tester, 3);
        expect(
          find.text(
            'Does your product come in choices, or can buyers add extras? Skip if not.',
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('continue-product')),
            matching: find.text('Skip'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('add-variant-group')), findsOneWidget);
        expect(find.byKey(const ValueKey('add-addon-group')), findsOneWidget);
        await capture(tester, 'options-empty');
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expectStep(tester, 2);
        expect(
          tester
              .widget<TextFormField>(
                find.byKey(const ValueKey('product-price')),
              )
              .controller!
              .text,
          '25.50',
        );
        expect(
          tester
              .widget<TextFormField>(
                find.byKey(const ValueKey('product-quantity')),
              )
              .controller!
              .text,
          '9',
        );
        await next(tester, skipOptions: false);
        expectStep(tester, 3);
        await next(tester, skipOptions: false);
        expectStep(tester, 4);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expectStep(tester, 3);
        await next(tester, skipOptions: false);
        await next(tester);
        expectStep(tester, 5);
        expect(find.byKey(const ValueKey('review-edit-2')), findsOneWidget);
        expect(find.text('No variants or add-ons'), findsOneWidget);
        await tapKey(tester, 'product-step-0');
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.byType(SellerAddProductPage), findsNothing);
      }, () => MockClient((_) async => status()));
    },
  );

  testWidgets(
    'Step 4 option-photos-note shows Option Photos (3), 68px thumbnails and reuses distinct images',
    (tester) async {
      await http.runWithClient(() async {
        await open(tester, width: 390);
        await information(tester);
        await field(tester, 'product-price', '100.00');
        await field(tester, 'product-quantity', '10');
        await next(tester, skipOptions: false);

        await tapKey(tester, 'add-variant-group');
        await field(tester, 'option-sheet-name', 'Size');
        Future<void> chooseOptionPhoto(String key, String name) async {
          picker.file = XFile.fromData(png, name: name);
          final target = find.byKey(ValueKey(key));
          if (target.evaluate().isEmpty) {
            await tester.scrollUntilVisible(
              target,
              120,
              scrollable: find.byType(Scrollable).last,
            );
          }
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.runAsync(() async {
            await tester.tap(target);
            await Future<void>.delayed(const Duration(milliseconds: 120));
          });
          await tester.pumpAndSettle();
          picker.file = null;
        }

        for (var i = 0; i < 3; i++) {
          if (i > 0) await tapKey(tester, 'option-sheet-add-option');
          await field(
            tester,
            'option-sheet-$i-name',
            ['Small', 'Medium', 'Large'][i],
          );
          await field(tester, 'option-sheet-$i-stock', '5');
          await chooseOptionPhoto('option-sheet-$i-photo', 'size-$i.png');
        }
        await tapKey(tester, 'option-sheet-save');

        await next(tester, skipOptions: false);
        expectStep(tester, 4);

        final note = find.byKey(const ValueKey('option-photos-note'));
        await tester.ensureVisible(note);
        await tester.pumpAndSettle();
        expect(note, findsOneWidget);
        expect(
          find.descendant(of: note, matching: find.text('Option Photos (3)')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: note, matching: find.textContaining('+')),
          findsNothing,
        );
        expect(
          find.descendant(
            of: note,
            matching: find.text(
              'Option photos are separate from your product gallery.',
            ),
          ),
          findsOneWidget,
        );
        final thumbs = find.descendant(
          of: note,
          matching: find.byType(OptionImageThumb),
        );
        expect(thumbs, findsNWidgets(3));
        for (var i = 0; i < 3; i++) {
          expect(tester.getSize(thumbs.at(i)), const Size(68, 68));
        }
        for (final label in ['Small', 'Medium', 'Large']) {
          expect(
            find.descendant(of: note, matching: find.text(label)),
            findsOneWidget,
          );
        }
        final edit = find.byKey(const ValueKey('edit-option-photos'));
        expect(
          find.descendant(
            of: edit,
            matching: find.byIcon(LucideIcons.chevronRight),
          ),
          findsOneWidget,
        );
        expect(tester.getSize(edit).height, greaterThanOrEqualTo(48));
        expect(
          tester.getRect(edit).top,
          closeTo(tester.getRect(note).top + 1, 0.1),
          reason: 'Only the card border sits above the Option Photos row.',
        );
        final heading = find.descendant(
          of: note,
          matching: find.text('Option Photos (3)'),
        );
        final chevron = find.descendant(
          of: edit,
          matching: find.byIcon(LucideIcons.chevronRight),
        );
        final label = find.descendant(
          of: edit,
          matching: find.text('Edit Options'),
        );
        final labelStyle = DefaultTextStyle.of(tester.element(label)).style;
        expect(labelStyle.fontSize, 14);
        expect(labelStyle.fontWeight, FontWeight.w500);
        expect(labelStyle.fontFamily, 'Inter');
        expect(
          tester.getRect(chevron).right,
          closeTo(tester.getRect(note).right - 13, 1),
        );
        expect(
          tester.getRect(thumbs.first).left,
          closeTo(tester.getRect(heading).left, 2),
        );
        expect(
          tester.getCenter(heading).dy,
          closeTo(tester.getCenter(label).dy, 2),
        );
        await tapKey(tester, 'use-option-photos');
        // The three sample option photos have identical image bytes.
        expect(
          find.byKey(const ValueKey('reuse-option-photo-0')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('reuse-option-photo-1')),
          findsNothing,
        );
        await tapKey(tester, 'reuse-option-photo-0');
        await tapKey(tester, 'reuse-option-photos-confirm');
        expect(find.text('1 of 6'), findsOneWidget);
        expect(find.byKey(const ValueKey('product-cover-0')), findsOneWidget);
        expect(find.byKey(const ValueKey('use-option-photos')), findsNothing);
        expect(
          find.byKey(const ValueKey('product-upload-arrow')),
          findsNothing,
        );
        expect(thumbs, findsNWidgets(3));
        await tapKey(tester, 'remove-product-image-0');
        expect(find.text('0 of 6'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('product-upload-arrow')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('use-option-photos')), findsOneWidget);
        await tapKey(tester, 'edit-option-photos');
        expectStep(tester, 3);
        expect(find.text('Size'), findsOneWidget);
        await next(tester, skipOptions: false);
        expectStep(tester, 4);
        expect(find.text('0 of 6'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, () => MockClient((_) async => status()));
    },
  );

  testWidgets(
    'Step 5 Review uses Title Case labels, shows Expiry Date and Options cards, hides matching Buyers See, shows required add-on Buyers See, and supports camera photo source',
    (tester) async {
      await http.runWithClient(() async {
        // Case A: simple product without expiry or options + camera photo source
        await open(tester, width: 390);
        await information(tester, selected: 'Snacks');
        await field(tester, 'product-price', '100.00');
        await field(tester, 'product-quantity', '12');
        await next(tester);
        expectStep(tester, 4);

        picker.file = XFile.fromData(png, name: 'camera-photo.png');
        await tester.tap(find.byKey(const ValueKey('add-product-image')));
        await tester.pumpAndSettle();
        expect(find.text('Take Photo'), findsOneWidget);
        expect(find.text('Choose from Gallery'), findsOneWidget);
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey('product-photo-source-camera')),
          );
          for (var i = 0; i < 250; i++) {
            await tester.pump();
            if (find.text('Opening photos…').evaluate().isEmpty) break;
            await Future<void>.delayed(const Duration(milliseconds: 20));
          }
        });
        await tester.pumpAndSettle();
        expect(picker.sources, contains(ImageSource.camera));
        picker.file = null;

        await next(tester);
        expectStep(tester, 5);

        expect(
          find.text('Check your product before publishing.'),
          findsOneWidget,
        );
        expect(
          find.text(
            "Your product will be published after successful validation. Marketplace rules still apply.",
          ),
          findsOneWidget,
        );
        expect(find.text('Details'), findsNWidgets(2));
        for (final label in [
          'Product Name',
          'Category',
          'Pickup Spot',
          'Description',
          'Selling Price',
          'Stock Method',
          'Standard Stock',
          'Available Stock',
          'Low Stock Threshold',
          'Expiry Date',
          'None',
          'No variants or add-ons',
          '1 of 6 photos',
        ]) {
          expect(find.text(label), findsOneWidget);
        }
        expect(find.text('Price & Stock'), findsNWidgets(2));
        expect(find.text('Product Photos'), findsOneWidget);
        expect(find.text('Options'), findsNWidgets(2));
        expect(find.byKey(const ValueKey('review-edit-2')), findsOneWidget);

        // Category and Pickup Spot sit side by side in 2 columns.
        expect(
          tester.getTopLeft(find.text('Category')).dy,
          closeTo(tester.getTopLeft(find.text('Pickup Spot')).dy, 1),
        );
        expect(
          tester.getTopLeft(find.text('Pickup Spot')).dx,
          greaterThan(tester.getTopLeft(find.text('Category')).dx),
        );
        // Navy 'Cover' pill on the cover photo tile.
        final coverText = find.text('Cover');
        expect(coverText, findsOneWidget);
        expect(
          tester.widget<Text>(coverText).style?.color,
          ProductFormStyle.navy,
        );
        final coverPill = tester.widget<Container>(
          find.ancestor(of: coverText, matching: find.byType(Container)).first,
        );
        final pillDeco = coverPill.decoration! as BoxDecoration;
        expect(pillDeco.color, Colors.white);
        expect(pillDeco.borderRadius, BorderRadius.circular(4));

        for (final oldLabel in [
          'Product name',
          'Pickup spot',
          'Selling price',
          'Starting price',
          'Buyers see',
          'Buyers See',
          'Total Available Stock',
          'Low Stock Alert',
          'Simple stock',
          'Standard',
        ]) {
          expect(find.text(oldLabel), findsNothing);
        }
        expect(find.byType(OptionPhotosStrip), findsNothing);
        expect(find.textContaining('Option Photos'), findsNothing);

        // Case B: go back to Options and add a required add-on + variant with photos
        await tapKey(tester, 'review-edit-2');
        expectStep(tester, 3);
        await tapKey(tester, 'add-addon-group');
        await field(tester, 'option-sheet-name', 'Sides');
        await field(tester, 'option-sheet-0-name', 'Rice');
        await field(tester, 'option-sheet-0-price', '15.00');
        await tapKey(tester, 'option-sheet-required');
        await tapKey(tester, 'option-sheet-save');

        await tapKey(tester, 'add-variant-group');
        await field(tester, 'option-sheet-name', 'Size');
        Future<void> choosePhoto(String key, String name) async {
          picker.file = XFile.fromData(png, name: name);
          final target = find.byKey(ValueKey(key));
          if (target.evaluate().isEmpty) {
            await tester.scrollUntilVisible(
              target,
              120,
              scrollable: find.byType(Scrollable).last,
            );
          }
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.runAsync(() async {
            await tester.tap(target);
            await Future<void>.delayed(const Duration(milliseconds: 120));
          });
          await tester.pumpAndSettle();
          picker.file = null;
        }

        await field(tester, 'option-sheet-0-name', 'Small');
        await field(tester, 'option-sheet-0-stock', '6');
        await choosePhoto('option-sheet-0-photo', 'small.png');
        await tapKey(tester, 'option-sheet-add-option');
        await field(tester, 'option-sheet-1-name', 'Large');
        await field(tester, 'option-sheet-1-price', '120.00');
        await field(tester, 'option-sheet-1-stock', '4');
        await choosePhoto('option-sheet-1-photo', 'large.png');
        await tapKey(tester, 'option-sheet-save');

        await next(tester, skipOptions: false);
        await next(tester);
        expectStep(tester, 5);

        expect(find.text('Starting Price'), findsOneWidget);
        expect(find.text('Selling Price'), findsNothing);
        expect(find.text('Variant Stock'), findsOneWidget);
        expect(find.text('Total Variant Stock'), findsOneWidget);
        expect(find.text('Standard Stock'), findsNothing);
        expect(find.text('Available Stock'), findsNothing);

        expect(find.text('Buyers See'), findsOneWidget);
        expect(find.text('from \u20b1115.00'), findsOneWidget);
        expect(find.byType(OptionListRows), findsNWidgets(2));
        expect(find.text('Options'), findsNWidgets(2));
        expect(find.text('No variants or add-ons'), findsNothing);
        expect(find.text('Sides'), findsOneWidget);
        expect(find.text('Rice'), findsOneWidget);
        expect(find.text('+\u20b115'), findsOneWidget);
        expect(find.text('Size'), findsOneWidget);
        expect(find.byType(OptionPhotosStrip), findsOneWidget);
        expect(find.text('Option Photos (2)'), findsOneWidget);
        expect(
          find.byType(OptionImageThumb),
          findsNWidgets(4), // 2 in OptionListRows + 2 in Option photos strip
        );
        expect(tester.takeException(), isNull);
      }, () => MockClient((_) async => status()));
    },
  );

  testWidgets(
    'Step 5 Review requires agreement checkbox, opens Seller Guidelines without toggling, preserves checked state across steps, and submits',
    (tester) async {
      var posts = 0;
      await http.runWithClient(
        () async {
          await open(tester, width: 390);
          await review(tester);

          // Unticked by default.
          final checkbox = find.byKey(const ValueKey('review-agree-checkbox'));
          expect(tester.widget<Checkbox>(checkbox).value, isFalse);

          // Scroll to top of Review so submit has to scroll down to agreement.
          await tester.drag(
            find.byType(SingleChildScrollView),
            const Offset(0, 600),
          );
          await tester.pumpAndSettle();

          // Submit without ticking: blocks submit, shows red border + error, scrolls to checkbox.
          await tapKey(tester, 'submit-product');
          expect(posts, 0);
          expect(
            find.text('Please confirm before submitting.'),
            findsOneWidget,
          );
          final agreeBox = tester.widget<Container>(
            find.byKey(const ValueKey('review-agree')),
          );
          final agreeBorder =
              (agreeBox.decoration! as BoxDecoration).border! as Border;
          expect(agreeBorder.top.color, const Color(0xFFB42318));
          expect(
            tester.getBottomLeft(find.byKey(const ValueKey('review-agree'))).dy,
            lessThanOrEqualTo(
              tester
                  .getTopLeft(find.byKey(const ValueKey('submit-product')))
                  .dy,
            ),
          );

          // Tap 'Seller Guidelines' link: opens sheet without toggling checkbox.
          final richFinder = find.descendant(
            of: find.byKey(const ValueKey('review-agree')),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is RichText &&
                  w.text.toPlainText().contains('Seller Guidelines'),
            ),
          );
          final paragraph = tester.renderObject<RenderParagraph>(richFinder);
          final fullText = paragraph.text.toPlainText();
          final linkStart = fullText.indexOf('Seller Guidelines');
          final linkBoxes = paragraph.getBoxesForSelection(
            TextSelection(
              baseOffset: linkStart,
              extentOffset: linkStart + 'Seller Guidelines'.length,
            ),
          );
          await tester.tapAt(
            paragraph.localToGlobal(linkBoxes.first.toRect().center),
          );
          await tester.pumpAndSettle();

          expect(find.text('Seller Guidelines'), findsOneWidget);
          expect(
            find.text(
              'Sell only items allowed on campus. No prohibited, illegal, or unsafe items.',
            ),
            findsOneWidget,
          );
          expect(
            find.text('Payment is cash on pickup or campus meet-up only.'),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('seller-guidelines-got-it')),
            findsOneWidget,
          );
          await tapKey(tester, 'seller-guidelines-got-it');
          expect(
            find.byKey(const ValueKey('seller-guidelines-got-it')),
            findsNothing,
          );
          expect(tester.widget<Checkbox>(checkbox).value, isFalse);

          // Tap non-link label text: ticks checkbox and clears error + red border.
          final confirmBoxes = paragraph.getBoxesForSelection(
            const TextSelection(baseOffset: 0, extentOffset: 9),
          );
          await tester.tapAt(
            paragraph.localToGlobal(confirmBoxes.first.toRect().center),
          );
          await tester.pumpAndSettle();
          expect(tester.widget<Checkbox>(checkbox).value, isTrue);
          expect(find.text('Please confirm before submitting.'), findsNothing);
          final clearedBox = tester.widget<Container>(
            find.byKey(const ValueKey('review-agree')),
          );
          final clearedBorder =
              (clearedBox.decoration! as BoxDecoration).border! as Border;
          expect(clearedBorder.top.color, Colors.transparent);

          // Go back to Details and return to Review: stays ticked.
          await tapKey(tester, 'product-step-0');
          expectStep(tester, 1);
          await next(tester);
          await next(tester);
          await next(tester);
          expectStep(tester, 5);
          expect(tester.widget<Checkbox>(checkbox).value, isTrue);

          // Submit succeeds now.
          await tapKey(tester, 'submit-product');
          expect(posts, 1);
          expect(find.text('Product Submitted!'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
        () => MockClient((request) async {
          if (request.method == 'POST') {
            posts++;
            return http.Response(successResponse(), 201);
          }
          return status();
        }),
      );
    },
  );

  testWidgets(
    'Product Submitted timeline shows Submitted, Pending review (In progress), Approved, and feedback note',
    (tester) async {
      await http.runWithClient(
        () async {
          await open(tester, width: 390);
          await review(tester);
          await tapKey(tester, 'review-agree-checkbox');
          await tapKey(tester, 'submit-product');

          expect(find.text('Product Submitted!'), findsOneWidget);
          expect(find.byType(SuccessBurst), findsOneWidget);
          expect(
            tester.getSize(find.byType(SuccessBurst)),
            const Size(112, 112),
          );
          expect(find.bySemanticsLabel('Product submitted'), findsOneWidget);
          final timeline = find.byKey(
            const ValueKey('submitted-approval-timeline'),
          );
          expect(timeline, findsOneWidget);
          await tester.ensureVisible(timeline);
          await tester.pumpAndSettle();

          expect(
            find.descendant(
              of: timeline,
              matching: find.text('What happens next'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(of: timeline, matching: find.text('Submitted')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: timeline, matching: find.byIcon(Icons.check)),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: timeline,
              matching: find.textContaining('Today, '),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: timeline,
              matching: find.text('Pending review'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: timeline,
              matching: find.text('An administrator is checking your product.'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(of: timeline, matching: find.text('In progress')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: timeline, matching: find.text('Approved')),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: timeline,
              matching: find.text('Your product goes live in the marketplace.'),
            ),
            findsOneWidget,
          );
          final note = find.descendant(
            of: timeline,
            matching: find.text(
              "If changes are needed, you'll see the reason in My Products.",
            ),
          );
          expect(note, findsOneWidget);

          expect(
            tester.getTopLeft(find.text('Pending review')).dy,
            greaterThan(tester.getTopLeft(find.text('Submitted')).dy),
          );
          expect(
            tester.getTopLeft(find.text('Approved')).dy,
            greaterThan(tester.getTopLeft(find.text('Pending review')).dy),
          );
          expect(
            tester.getTopLeft(note).dy,
            greaterThan(tester.getTopLeft(find.text('Approved')).dy),
          );

          // Top status pill and timeline recoloring checks.
          final topStatusPill = tester.widget<Container>(
            find
                .ancestor(
                  of: find.text('Pending Approval').first,
                  matching: find.byType(Container),
                )
                .first,
          );
          final topPillDeco = topStatusPill.decoration! as BoxDecoration;
          expect(topPillDeco.color, const Color(0xFFEEF0F8));
          expect(topPillDeco.borderRadius, BorderRadius.circular(999));

          final checkIconFinder = find.descendant(
            of: timeline,
            matching: find.byIcon(Icons.check),
          );
          expect(
            tester.widget<Icon>(checkIconFinder).color,
            ProductFormStyle.navy,
          );
          final checkCircle = tester.widget<Container>(
            find
                .ancestor(of: checkIconFinder, matching: find.byType(Container))
                .first,
          );
          expect(
            (checkCircle.decoration! as BoxDecoration).color,
            ProductFormStyle.gold,
          );

          final inProgressBadge = tester.widget<Container>(
            find
                .ancestor(
                  of: find.text('In progress'),
                  matching: find.byType(Container),
                )
                .first,
          );
          final badgeDeco = inProgressBadge.decoration! as BoxDecoration;
          expect(badgeDeco.color, const Color(0xFFEEF0F8));
          expect(badgeDeco.borderRadius, BorderRadius.circular(999));

          expect(tester.takeException(), isNull);
        },
        () => MockClient((request) async {
          if (request.method == 'POST') {
            return http.Response(successResponse(), 201);
          }
          return status();
        }),
      );
    },
  );

  Future<void> submitForLiveReview(
    WidgetTester tester,
    SellerApplicationService service, {
    Size size = const Size(390, 844),
    String responseStatus = 'pending',
    double scale = 1,
    bool reduceMotion = false,
    List<Map<String, dynamic>>? confirmedOptions,
  }) async {
    await http.runWithClient(
      () async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                disableAnimations: reduceMotion,
              ),
              child: child!,
            ),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<ProductSubmissionDestination>(
                        builder: (_) => SellerAddProductPage(
                          categories: const ['School Supplies', 'Snacks'],
                          defaultPickupSpot: 'CITC Building Lobby',
                          service: service,
                        ),
                      ),
                    );
                  },
                  child: const Text('Open live form'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open live form'));
        await tester.pumpAndSettle();
        await information(tester, selected: 'Snacks');
        await inventory(tester);
        await next(tester);
        expectStep(tester, 5);
        await tapKey(tester, 'review-agree-checkbox');
        await tapKey(tester, 'submit-product');
      },
      () => MockClient(
        (_) async => http.Response(
          jsonEncode({
            'product': {
              ...(jsonDecode(successResponse(status: responseStatus))['product']
                  as Map<String, dynamic>),
              'customization_options': ?confirmedOptions,
            },
          }),
          201,
        ),
      ),
    );
  }

  for (final (width, height, scale) in [
    (280.0, 844.0, 2.0),
    (320.0, 844.0, 1.3),
    (375.0, 812.0, 1.0),
    (390.0, 844.0, 1.0),
    (640.0, 900.0, 1.0),
    (844.0, 390.0, 1.0),
  ]) {
    testWidgets('published confirmation layout $width/$height/$scale', (
      tester,
    ) async {
      final variant = width != 320 && width != 375;
      await submitForLiveReview(
        tester,
        _FakeReviewSellerService((_) async => []),
        size: Size(width, height),
        scale: scale,
        reduceMotion: width == 280,
        responseStatus: 'approved',
        confirmedOptions: width == 320
            ? null
            : [
                {
                  'selection': variant ? 'single' : 'multiple',
                  'options': [
                    {'name': 'Sample'},
                  ],
                },
              ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Product Published!'), findsOneWidget);
      expect(find.text('What happens next?'), findsOneWidget);
      expect(
        find.text('Starting Price'),
        variant ? findsOneWidget : findsNothing,
      );
      expect(find.text('\u20b135.75'), findsOneWidget);
      final burst = tester.widget<SuccessBurst>(
        find.byKey(const ValueKey('approved-burst')),
      );
      expect(burst.assetPath, SuccessBurst.asset);
      expect(burst.size, 112);
      final view = find.byKey(const ValueKey('submitted-view-products'));
      final home = find.byKey(const ValueKey('submitted-back-home'));
      expect(
        tester.widget<OutlinedButton>(home).style!.foregroundColor!.resolve({}),
        ProductFormStyle.navy,
      );
      expect(
        tester.getSize(view).height,
        closeTo(tester.getSize(home).height, 1),
      );
      expect(
        tester.getSize(view).width,
        closeTo(tester.getSize(home).width, 1),
      );
      expect(tester.getSize(view).height, greaterThanOrEqualTo(52));
      expect(tester.getRect(home).bottom, lessThanOrEqualTo(height));
      final before = tester.getRect(view);
      await tester.ensureVisible(
        find.text('Track and fulfill incoming orders.'),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(view), before);
      expect(tester.takeException(), isNull);
      await tapKey(tester, 'submitted-back-home');
    });
  }

  testWidgets(
    'direct product publishing confirms immediately without admin polling',
    (tester) async {
      final service = _FakeReviewSellerService((_) async => []);
      await submitForLiveReview(tester, service, responseStatus: 'approved');
      await tester.pumpAndSettle();
      expect(find.text('Product Published!'), findsOneWidget);
      expect(find.text('Published'), findsOneWidget);
      expect(find.text('Pending Approval'), findsNothing);
      expect(
        find.byKey(const ValueKey('submitted-approval-timeline')),
        findsNothing,
      );
      await tester.pump(const Duration(seconds: 10));
      expect(service.calls, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Product Submitted updates live to Approved when admin approves product',
    (tester) async {
      final service = _FakeReviewSellerService(
        (_) async => [
          {'id': 71, 'approval_status': 'approved', 'rejection_reason': ''},
        ],
      );
      await submitForLiveReview(tester, service);

      expect(find.text('Product Submitted!'), findsOneWidget);
      expect(find.text('Pending Approval'), findsOneWidget);
      final initialTimeText = tester
          .widget<Text>(find.textContaining('Today, '))
          .data!;

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(service.calls, 1);
      expect(find.text('Product Published!'), findsOneWidget);
      expect(find.text('Product Submitted!'), findsNothing);
      expect(
        find.text('Your product has been published to the marketplace.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('approved-burst')), findsOneWidget);
      expect(find.text('Published'), findsOneWidget);
      expect(find.text('Pending Approval'), findsNothing);
      expect(find.text('Reviewed'), findsNothing);
      expect(find.text('Checked by an administrator.'), findsNothing);
      expect(find.text('Live'), findsNothing);
      expect(
        find.text(
          "If changes are needed, you'll see the reason in My Products.",
        ),
        findsNothing,
      );
      expect(find.text(initialTimeText), findsNothing);

      final pill = tester.widget<Container>(
        find
            .ancestor(
              of: find.text('Published').first,
              matching: find.byType(Container),
            )
            .first,
      );
      expect(
        (pill.decoration! as BoxDecoration).color,
        const Color(0xFFE1F5EE),
      );
      expect(
        tester.widget<Text>(find.text('Published').first).style?.color,
        const Color(0xFF085041),
      );

      // Polling stays stopped after reaching a terminal decision.
      await tester.pump(const Duration(seconds: 10));
      expect(service.calls, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Product Submitted updates live to Changes Needed when admin rejects product',
    (tester) async {
      final service = _FakeReviewSellerService(
        (_) async => [
          {
            'id': 71,
            'approval_status': 'rejected',
            'rejection_reason': 'Blurred photo',
          },
        ],
      );
      await submitForLiveReview(tester, service);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(service.calls, 1);
      expect(find.text('Changes Needed'), findsOneWidget);
      expect(
        find.text(
          "Your product wasn't approved yet. Open My Products to see why.",
        ),
        findsOneWidget,
      );
      expect(find.byType(SuccessBurst), findsNothing);
      expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
      final headerCircle = tester.widget<Container>(
        find
            .ancestor(
              of: find.byIcon(Icons.edit_outlined),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(
        (headerCircle.decoration! as BoxDecoration).color,
        const Color(0xFF993C1D),
      );

      expect(find.text('Not approved'), findsOneWidget);
      expect(find.text('Restricted'), findsOneWidget);
      final pill = tester.widget<Container>(
        find
            .ancestor(
              of: find.text('Restricted').first,
              matching: find.byType(Container),
            )
            .first,
      );
      expect(
        (pill.decoration! as BoxDecoration).color,
        const Color(0xFFFAECE7),
      );
      expect(
        tester.widget<Text>(find.text('Restricted').first).style?.color,
        const Color(0xFF712B13),
      );

      expect(find.text('Reviewed'), findsOneWidget);
      expect(
        find.text('Open My Products to see why, then edit and resubmit.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.priority_high), findsOneWidget);
      final rejectedDot = tester.widget<Container>(
        find
            .ancestor(
              of: find.byIcon(Icons.priority_high),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(
        (rejectedDot.decoration! as BoxDecoration).color,
        const Color(0xFF993C1D),
      );
      expect(
        find.text(
          "If changes are needed, you'll see the reason in My Products.",
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Product Submitted ignores polling errors quietly and cancels timer on leave',
    (tester) async {
      final service = _FakeReviewSellerService(
        (_) async => throw Exception('offline'),
      );
      await submitForLiveReview(tester, service);

      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));
      expect(service.calls, 2);
      expect(find.text('Product Submitted!'), findsOneWidget);
      expect(find.text('Pending Approval'), findsOneWidget);
      expect(find.textContaining('offline'), findsNothing);

      await tapKey(tester, 'submitted-view-products');
      await tester.pumpAndSettle();
      expect(find.text('Open live form'), findsOneWidget);

      await tester.pump(const Duration(seconds: 15));
      expect(service.calls, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Product Submitted top-aligns 32px from viewport on tall phone and scrolls on small phone',
    (tester) async {
      // Tall phone (412x915): icon starts 32px below viewport top, no large gap.
      await submitForLiveReview(
        tester,
        _FakeReviewSellerService((_) async => []),
        size: const Size(412, 915),
      );
      final tallViewport = tester.getRect(
        find.byKey(const ValueKey('submitted-content-viewport')),
      );
      final tallContent = tester.getRect(
        find.byKey(const ValueKey('submitted-confirmation-content')),
      );
      expect(tallContent.top, closeTo(tallViewport.top + 32, .1));
      expect(tester.getSize(find.byType(SuccessBurst)), const Size(112, 112));
      await tapKey(tester, 'submitted-view-products');
      await tester.pumpAndSettle();

      // Small phone (360x640): content scrolls while bottom buttons stay pinned.
      await submitForLiveReview(
        tester,
        _FakeReviewSellerService((_) async => []),
        size: const Size(360, 640),
      );
      final smallViewport = tester.getRect(
        find.byKey(const ValueKey('submitted-content-viewport')),
      );
      final viewButtonRect = tester.getRect(
        find.byKey(const ValueKey('submitted-view-products')),
      );
      final homeButtonRect = tester.getRect(
        find.byKey(const ValueKey('submitted-back-home')),
      );
      expect(viewButtonRect.top, greaterThanOrEqualTo(smallViewport.bottom));
      expect(homeButtonRect.bottom, lessThanOrEqualTo(640));

      final timeline = find.byKey(
        const ValueKey('submitted-approval-timeline'),
      );
      await tester.ensureVisible(timeline);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.textContaining('If changes are needed')).bottom,
        lessThanOrEqualTo(smallViewport.bottom),
      );
      expect(
        tester.getRect(find.byKey(const ValueKey('submitted-view-products'))),
        viewButtonRect,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
