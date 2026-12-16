import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:campushub/module_app/models/product_customization.dart';
import 'package:campushub/module_app/models/product_item.dart';
import 'package:campushub/module_app/services/product_ownership.dart';
import 'package:campushub/module_app/theme/app_typography.dart';
import 'package:campushub/module_app/screens/checkout_screen.dart';
import 'package:campushub/module_app/screens/product_details_screen.dart';
import 'package:campushub/module_app/services/cart_service.dart';
import 'package:campushub/module_app/services/favorite_service.dart';
import 'package:campushub/module_app/widgets/product_image.dart';
import 'package:campushub/module_app/widgets/marketplace/product_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lottie/lottie.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> productRow() => {
  'id': 42,
  'seller_id': 99,
  'seller_ref': 'admin:99',
  'name': 'Campus Shirt',
  'price': '250',
  'category': 'Clothing',
  'seller': 'Test Campus Seller',
  'description': 'A comfortable campus shirt with a relaxed fit.',
  'stock': 27,
  'submitted_at': DateTime.now()
      .toUtc()
      .subtract(const Duration(days: 1))
      .toIso8601String(),
  'customization_enabled': true,
  'customization_options': [
    {
      'name': 'Size',
      'selection': 'single',
      'required': true,
      'options': [
        {'name': 'S', 'stock': 7, 'extra_price': '0'},
        {'name': 'M', 'stock': 9, 'extra_price': '10'},
        {'name': 'L', 'stock': 11, 'extra_price': '20'},
      ],
    },
    {
      'name': 'Print',
      'selection': 'multiple',
      'required': false,
      'options': [
        {'name': 'Front', 'extra_price': '5'},
        {'name': 'Back', 'extra_price': '8'},
      ],
    },
  ],
};

// Requested demonstration only: never sent to a live backend/catalog.
Map<String, dynamic> variantSampleRow() => productRow()
  ..['name'] = 'Sample Campus Shirt'
  ..['customization_options'] = [
    {
      'name': 'Color',
      'required': true,
      // Seller-chosen hex colors make this a color-circle group.
      'options': [
        {'name': 'Navy', 'color': '#1A1851'},
        {'name': 'White', 'color': '#FFFFFF'},
        {'name': 'Gold', 'color': '#FCB315'},
      ],
    },
    {
      'name': 'Size',
      'required': true,
      'options': [
        {'name': 'L'},
      ],
    },
  ];

Future<void> withCatalog(Future<void> Function() body) => http.runWithClient(
  body,
  () => MockClient((request) async {
    if (request.url.path.contains('/conversations')) {
      throw http.ClientException('Presence unavailable in isolated UI test');
    }
    if (request.method == 'POST' &&
        request.url.path.endsWith('/products/interaction/')) {
      final data = jsonDecode(request.body);
      return http.Response(
        jsonEncode({'allowed': true, 'product_id': data['product_id']}),
        200,
      );
    }
    expect(request.method, 'GET');
    return http.Response(jsonEncode({'products': []}), 200);
  }),
);

Future<void> showProduct(
  WidgetTester tester, {
  Map<String, dynamic>? row,
  Size size = const Size(375, 812),
  double scale = 1,
  bool reduceMotion = true,
  Brightness brightness = Brightness.light,
  bool highContrast = false,
  double bottomInset = 0,
  bool owner = false,
  bool settle = true,
  GlobalKey? capture,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  final p = ProductItem.fromJson(row ?? productRow());
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: reduceMotion,
          highContrast: highContrast,
          padding: EdgeInsets.only(bottom: bottomInset),
        ),
        child: child!,
      ),
      home: RepaintBoundary(
        key: capture,
        child: ProductDetailsScreen(
          id: p.id,
          userId:
              99999, // Route data must not override the authenticated viewer.
          sellerId: p.sellerId,
          sellerRef: owner ? 'mobile:7' : p.sellerRef,
          name: p.name,
          priceLabel: p.price,
          imageUrl: p.imageUrl,
          images: p.images,
          category: p.category,
          seller: p.seller,
          sellerPhotoUrl: p.sellerPhotoUrl,
          sellerProgram: p.program,
          description: p.description,
          stock: p.stock,
          expiryDate: p.expiryDate,
          soldCount: p.soldCount,
          rating: p.rating,
          reviewsCount: p.reviewsCount,
          submittedAt: p.submittedAt,
          inventoryStatus: p.inventoryStatus,
          isPurchasable: p.isPurchasable,
          customization: p.customization,
          approvalStatus: owner ? 'pending' : '',
        ),
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

Future<void> choose(WidgetTester tester, String group, String name) async {
  final chip = find.byKey(ValueKey('variant-$group-$name'));
  await tester.scrollUntilVisible(
    chip,
    180,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'campushub_logged_user': jsonEncode({'id': 7, 'role': 'User'}),
      'campushub_chat_token': 'isolated-product-test-token',
    });
    await CartService.instance.clear();
  });

  test('ownership retains mobile/admin namespaces and unknown identities', () {
    expect(ownsProduct(7, sellerRef: 'mobile:7'), isTrue);
    expect(ownsProduct(7, sellerRef: 'mobile:8'), isFalse);
    expect(ownsProduct(7, sellerRef: 'admin:7'), isFalse);
    expect(ownsProduct(7, sellerId: 7), isFalse);
    expect(ownsProduct(null, sellerRef: 'mobile:7'), isNull);
    expect(ownsProduct(7), isNull);
    expect(ownsProduct(7, sellerRef: 'mobile:bad', sellerId: 7), isNull);
  });

  for (final (reference, expectedBuyer) in [
    ('mobile:7', false),
    ('mobile:8', true),
    ('admin:7', true),
    ('', false),
  ]) {
    testWidgets(
      'actual owner $reference automatically controls actions without seller-role gating',
      (tester) async => withCatalog(() async {
        SharedPreferences.setMockInitialValues({
          'campushub_logged_user': jsonEncode({'id': 7, 'role': 'Seller'}),
          'campushub_chat_token': 'isolated-product-token',
        });
        final row = productRow()
          ..['seller_ref'] = reference
          ..['seller_id'] = null;
        await showProduct(tester, row: row, settle: false);
        expect(
          tester
              .widget<Scaffold>(find.byType(Scaffold).first)
              .bottomNavigationBar,
          isNull,
        );
        expect(find.byTooltip('Add to favorites'), findsNothing);
        await tester.pumpAndSettle();
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        // Owners get the "This is your product" + Edit Product bar instead.
        final owner = reference == 'mobile:7';
        expect(scaffold.bottomNavigationBar == null, !expectedBuyer && !owner);
        expect(
          find.text('Edit Product'),
          owner ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('This is your product'),
          owner ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('Chat'),
          expectedBuyer ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('Select Size'),
          expectedBuyer ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('Add to Cart'),
          expectedBuyer ? findsOneWidget : findsNothing,
        );
        expect(
          find.byTooltip('Add to favorites'),
          expectedBuyer ? findsOneWidget : findsNothing,
        );
        expect(find.text('Manage Product'), findsNothing);
        expect(find.byKey(const ValueKey('product-overview')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('product-seller-section')),
          findsOneWidget,
        );
        final scrollRect = tester.getRect(find.byType(CustomScrollView).first);
        // Unknown viewers get no bar; owners get the Edit Product bar.
        if (!expectedBuyer && !owner) {
          expect(scrollRect.bottom, tester.view.physicalSize.height);
        }
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('product-reviews-heading')),
          260,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.byKey(const ValueKey('product-reviews-heading')),
          findsOneWidget,
        );
        expect(find.text('You May Also Like'), findsNothing);
        expect(find.text('No suggestions yet'), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
      }),
    );
  }

  testWidgets(
    'missing authenticated user never exposes buyer actions',
    (tester) async => withCatalog(() async {
      SharedPreferences.setMockInitialValues({});
      await showProduct(tester);
      expect(
        tester
            .widget<Scaffold>(find.byType(Scaffold).first)
            .bottomNavigationBar,
        isNull,
      );
      expect(find.byTooltip('Add to favorites'), findsNothing);
      expect(find.text('Buy Now'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'owner recommendations retain real rows and opening another owner restores buyer actions',
    (tester) async {
      final otherRow = productRow()
        ..['id'] = 43
        ..['name'] = 'Another seller product'
        ..['seller_ref'] = 'mobile:8';
      var recommendationReads = 0;
      await http.runWithClient(
        () async {
          await showProduct(tester, owner: true);
          await tester.scrollUntilVisible(
            find.text('You May Also Like'),
            260,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('Another seller product'), findsOneWidget);
          expect(recommendationReads, greaterThan(0));
          await tester.ensureVisible(find.text('Another seller product'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Another seller product'));
          await tester.pumpAndSettle();
          expect(find.text('Select Size'), findsOneWidget);
          expect(find.text('Chat'), findsOneWidget);
          expect(find.text('Add to Cart'), findsOneWidget);
          await tester.pumpWidget(const SizedBox.shrink());
        },
        () => MockClient((request) async {
          if (request.url.path.contains('/conversations')) {
            throw http.ClientException('Isolated presence');
          }
          if (request.method == 'POST') {
            return http.Response(
              jsonEncode({'message': 'Interaction recorded.'}),
              201,
            );
          }
          if (request.url.path.contains('/products/recommended/')) {
            expect(request.url.queryParameters['user_id'], '7');
            recommendationReads++;
            return http.Response(
              jsonEncode({
                'products': [otherRow],
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'products': []}), 200);
        }),
      );
    },
  );

  testWidgets(
    'backend ownership denial prevents local cart and favorite writes',
    (tester) async {
      await http.runWithClient(
        () async {
          await showProduct(tester);
          await tester.tap(find.byTooltip('Add to favorites'));
          await tester.pumpAndSettle();
          expect(FavoriteService.instance.isFavorite('id:42'), isFalse);
          // The favorite path still shows the server's reason.
          expect(
            find.text('You cannot purchase your own product.'),
            findsWidgets,
          );
          await choose(tester, 'Size', 'M');
          await tester.tap(find.text('Add to Cart'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(CartService.instance.items, isEmpty);
          // Add to cart failures use the add-to-cart overlay's alert.
          expect(find.text("Couldn't add to cart"), findsOneWidget);
          await tester.pumpAndSettle();
          await tester.pumpWidget(const SizedBox.shrink());
        },
        () => MockClient((request) async {
          if (request.method == 'POST') {
            return http.Response(
              jsonEncode({'error': 'You cannot purchase your own product.'}),
              403,
            );
          }
          if (request.url.path.contains('/conversations')) {
            throw http.ClientException('No isolated chat');
          }
          return http.Response(jsonEncode({'products': []}), 200);
        }),
      );
    },
  );

  testWidgets(
    'titleless gallery header uses circular controls and a readable collapsed surface',
    (tester) async => withCatalog(() async {
      await showProduct(tester);
      expect(find.byKey(const ValueKey('sample-variants-label')), findsNothing);
      expect(find.text('Product Details'), findsNothing);
      final header = tester.widget<SliverAppBar>(find.byType(SliverAppBar));
      expect(header.backgroundColor, Colors.white);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
        Colors.white,
      );
      final heroImage = tester.widget<ProductImage>(
        find.descendant(
          of: find.byType(PageView),
          matching: find.byType(ProductImage),
        ),
      );
      expect(heroImage.backgroundColor, Colors.transparent);
      expect(heroImage.fit, BoxFit.contain);
      expect(header.surfaceTintColor, Colors.transparent);
      expect(header.title, isNull);
      // The photo has no sheet edge; the collapsed title/divider stay hidden.
      expect(find.byType(FlexibleSpaceBar), findsNothing);
      expect(
        find.byKey(const ValueKey('product-collapsed-title')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('product-sheet-edge')), findsNothing);
      // Collapse the header: the name and divider fade in.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Opacity>(
              find.byKey(const ValueKey('product-collapsed-divider')),
            )
            .opacity,
        closeTo(1, 0.001),
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('product-collapsed-title')),
          matching: find.text('Campus Shirt'),
        ),
        findsOneWidget,
      );
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
      await tester.pumpAndSettle();
      for (final tooltip in ['Back', 'Cart, 0 items', 'Add to favorites']) {
        final control = find.byWidgetPredicate(
          (widget) => widget is IconButton && widget.tooltip == tooltip,
        );
        final button = tester.widget<IconButton>(control);
        expect(button.style!.shape!.resolve({}), isA<CircleBorder>());
        expect(
          button.style!.backgroundColor!.resolve({}),
          const Color(0xFFEEF0F3),
        );
        expect(button.style!.side!.resolve({}), BorderSide.none);
        expect(tester.getSize(control), const Size(48, 48));
      }
      final back = tester.widget<IconButton>(
        find.byWidgetPredicate(
          (widget) => widget is IconButton && widget.tooltip == 'Back',
        ),
      );
      expect((back.icon as Icon).icon, Icons.arrow_back);
      expect(find.text('Details'), findsNothing);
      // "Clothing" is shown by its canonical name.
      expect(find.text('Clothing and Merch'), findsOneWidget);
      expect(find.text('New'), findsOneWidget);
      // Quantity is adjusted in Checkout / Cart, never on Product Details.
      expect(find.text('Quantity'), findsNothing);
      expect(
        find.byKey(const ValueKey('product-quantity-section')),
        findsNothing,
      );
      expect(find.text('Chat'), findsOneWidget);
      expect(find.text('Add to Cart'), findsOneWidget);
      expect(find.text('Select Size'), findsOneWidget);
      // Size has extra prices, so it shows as rows (≥ 50px, never chips).
      expect(find.byType(FilterChip), findsNothing);
      for (final name in ['S', 'M', 'L']) {
        expect(
          tester.getSize(find.byKey(ValueKey('variant-Size-$name'))).height,
          greaterThanOrEqualTo(50),
        );
      }
      expect(find.textContaining('Stock:'), findsNothing);
      final pageView = find.byType(PageView);
      expect(find.byKey(const ValueKey('product-photo-counter')), findsNothing);
      expect(find.byKey(const ValueKey('product-thumb-strip')), findsNothing);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('product-overview'))).dy,
        closeTo(tester.getBottomLeft(pageView).dy + 36, .1),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  for (final imageCount in [1, 3]) {
    testWidgets(
      '$imageCount main photos show centered dots without a product thumbnail strip',
      (tester) async => withCatalog(() async {
        final row = productRow()
          ..['customization_enabled'] = false
          ..['customization_options'] = <Map<String, dynamic>>[]
          ..['images'] = [
            for (var index = 0; index < imageCount; index++)
              'data:image/gif;name=photo-$index;base64,'
                  'R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==',
          ];
        await showProduct(tester, row: row);
        final header = tester.widget<SliverAppBar>(find.byType(SliverAppBar));
        final headerSpace = find.byKey(const ValueKey('product-header-space'));
        final dots = find.byKey(const ValueKey('product-photo-dots'));
        final photo = find.byType(PageView);
        final overview = find.byKey(const ValueKey('product-overview'));
        expect(header.expandedHeight, 300.0 + kToolbarHeight);
        expect(header.pinned, isTrue);
        expect(header.stretch, isFalse);
        expect(
          find.byKey(const ValueKey('product-photo-counter')),
          findsNothing,
        );
        expect(find.byKey(const ValueKey('product-thumb-strip')), findsNothing);
        expect(
          tester.getRect(photo).bottom,
          closeTo(tester.getRect(headerSpace).bottom - 20, .1),
        );
        expect(
          tester.getRect(overview).top,
          closeTo(tester.getRect(headerSpace).bottom + 16, .1),
        );
        expect(
          tester.widget<PageView>(photo).childrenDelegate.estimatedChildCount,
          imageCount,
        );

        if (imageCount == 1) {
          expect(dots, findsNothing);
        } else {
          expect(dots, findsOneWidget);
          final center = tester.getRect(dots).center.dx;
          expect(center, closeTo(tester.view.physicalSize.width / 2, .1));
          for (var i = 0; i < imageCount; i++) {
            expect(
              find.byKey(ValueKey('product-photo-dot-$i')),
              findsOneWidget,
            );
          }
          await tester.tap(find.byKey(const ValueKey('product-photo-dot-2')));
          await tester.pumpAndSettle();
          expect(tester.widget<PageView>(photo).controller!.page, 2);
          await tester.drag(photo, const Offset(300, 0));
          await tester.pumpAndSettle();
          expect(tester.widget<PageView>(photo).controller!.page, 1);
          final selected = find.byKey(const ValueKey('product-photo-dot-1'));
          expect(
            tester
                .getSemantics(
                  find
                      .ancestor(of: selected, matching: find.byType(Semantics))
                      .first,
                )
                .flagsCollection
                .isSelected,
            ui.Tristate.isTrue,
          );
        }

        // The header keeps its original collapse/fade behavior.
        final position = tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position;
        final collapseRange = header.expandedHeight! - kToolbarHeight;
        position.jumpTo(collapseRange);
        await tester.pump();
        expect(
          tester
              .widget<Opacity>(
                find.byKey(const ValueKey('product-toolbar-background')),
              )
              .opacity,
          closeTo(1, .001),
        );
        final collapsedTitle = find.byKey(
          const ValueKey('product-collapsed-title'),
        );
        expect(
          tester.widget<Opacity>(collapsedTitle).opacity,
          closeTo(1, .001),
        );
        position.jumpTo(0);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }),
    );
  }

  testWidgets(
    'review summary shows supplied average and scrolls to the matching review section',
    (tester) async => withCatalog(() async {
      final row = productRow()
        ..['rating'] = 4.8
        ..['reviews_count'] = 12;
      await showProduct(tester, row: row);
      final summary = find.byKey(const ValueKey('product-review-summary'));
      final stars = find.byKey(const ValueKey('product-summary-stars'));
      final name = find.byKey(const ValueKey('product-heading-name'));
      final price = find.byKey(const ValueKey('product-selected-price'));
      final value = find.byKey(const ValueKey('product-rating-value'));
      final valueText = tester.widget<Text>(value);
      expect(valueText.textSpan!.toPlainText(), '4.8 (12 reviews)');
      expect(
        tester.getTopLeft(summary).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(name).dy),
      );
      // The price shares the name's row when it fits, otherwise it stacks
      // under the name (_ProductHeading). The test font draws each glyph a
      // full em wide, so "₱250.00" may stack here though it fits with Inter.
      final priceStacked =
          tester.getTopLeft(price).dy >= tester.getBottomLeft(name).dy - 0.1;
      if (!priceStacked) {
        expect(
          tester.getTopLeft(price).dy,
          closeTo(tester.getTopLeft(name).dy, 0.1),
        );
      }
      expect(
        tester.getTopLeft(summary).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(price).dy - 0.1),
      );
      expect(
        tester.getTopLeft(value).dx,
        closeTo(tester.getTopRight(stars).dx + 6, 0.1),
      );
      final starIcon = tester.widget<Icon>(stars);
      expect(starIcon.icon, Icons.star_rounded);
      expect(starIcon.color, const Color(0xFFFCB316));
      final semantics = tester.ensureSemantics();
      expect(
        tester.getSemantics(summary).label,
        contains('4.8 out of 5 stars from 12 reviews'),
      );
      expect(
        tester
            .getSemantics(summary)
            .getSemanticsData()
            .hasAction(ui.SemanticsAction.tap),
        isTrue,
      );
      await tester.tap(summary);
      await tester.pumpAndSettle();
      final heading = find.byKey(const ValueKey('product-reviews-heading'));
      final rect = tester.getRect(heading);
      expect(rect.top, greaterThanOrEqualTo(kToolbarHeight));
      expect(
        rect.bottom,
        lessThan(tester.getTopLeft(find.text('Select Size')).dy),
      );
      expect(find.text('4.8 / 5 (12 reviews)'), findsOneWidget);
      expect(
        find.text('Individual reviews are not available yet.'),
        findsOneWidget,
      );
      semantics.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'missing or invalid review data never fabricates a rating',
    (tester) async => withCatalog(() async {
      for (final (rating, count) in <(Object?, int)>[
        (null, 0),
        (4.8, 0),
        (-1, 3),
        (6, 2),
        ('NaN', 2),
        ('Infinity', 2),
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await showProduct(
          tester,
          row: productRow()
            ..['rating'] = rating
            ..['reviews_count'] = count,
        );
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('product-rating-value')))
              .textSpan!
              .toPlainText(),
          'No reviews yet',
        );
        final starIcon = tester.widget<Icon>(
          find.byKey(const ValueKey('product-summary-stars')),
        );
        expect(starIcon.icon, Icons.star_border_rounded);
        expect(starIcon.color, const Color(0xFF1A1851));
        await tester.tap(find.byKey(const ValueKey('product-review-summary')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey('product-review-details-state')),
              )
              .data,
          'No reviews yet',
        );
        expect(find.textContaining('Be the first'), findsNothing);
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'review summary reflows long names and large counts at narrow width',
    (tester) async => withCatalog(() async {
      await showProduct(
        tester,
        size: const Size(320, 700),
        scale: 2,
        row: productRow()
          ..['name'] = 'Campus Shirt With A Long Saved Product Name'
          ..['rating'] = 4.8
          ..['reviews_count'] = 1234567890,
      );
      final summary = find.byKey(const ValueKey('product-review-summary'));
      await tester.ensureVisible(summary);
      await tester.pumpAndSettle();
      expect(tester.getSize(summary).height, greaterThanOrEqualTo(48));
      expect(
        tester
            .getRect(find.byKey(const ValueKey('product-rating-value')))
            .right,
        lessThanOrEqualTo(304),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'favorite circle reacts to saved state and top cart count updates',
    (tester) async => withCatalog(() async {
      final row = productRow()
        ..['customization_enabled'] = false
        ..['customization_options'] = [];
      await showProduct(tester, row: row);
      final key = favoriteKeyForProduct(id: 42, name: 'Campus Shirt');
      if (FavoriteService.instance.isFavorite(key)) {
        await FavoriteService.instance.toggle(key);
        await tester.pumpAndSettle();
      }
      final addFavIcon = tester.widget<Icon>(
        find.descendant(
          of: find.byTooltip('Add to favorites'),
          matching: find.byType(Icon),
        ),
      );
      expect(addFavIcon.color, const Color(0xFF1A1851));
      await tester.tap(find.byTooltip('Add to favorites'));
      await tester.pumpAndSettle();
      expect(FavoriteService.instance.isFavorite(key), isTrue);
      expect(find.byTooltip('Remove from favorites'), findsOneWidget);
      final savedFavoriteButton = tester.widget<IconButton>(
        find.byWidgetPredicate(
          (widget) =>
              widget is IconButton && widget.tooltip == 'Remove from favorites',
        ),
      );
      expect(
        savedFavoriteButton.style!.backgroundColor!.resolve({}),
        const Color(0xFFEEF0F3),
      );
      final removeFavIcon = tester.widget<Icon>(
        find.descendant(
          of: find.byTooltip('Remove from favorites'),
          matching: find.byType(Icon),
        ),
      );
      expect(removeFavIcon.color, const Color(0xFFFCB315));
      await tester.tap(find.byTooltip('Remove from favorites'));
      await tester.pumpAndSettle();
      expect(FavoriteService.instance.isFavorite(key), isFalse);
      await tester.tap(find.text('Add to Cart'));
      await tester.pumpAndSettle();
      expect(CartService.instance.itemCount, 1);
      expect(
        find.descendant(
          of: find.byTooltip('Cart, 1 items'),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'Product Details header heart plays gold burst when reduce motion is off',
    (tester) async => withCatalog(() async {
      final row = productRow()
        ..['customization_enabled'] = false
        ..['customization_options'] = [];
      await showProduct(tester, row: row, reduceMotion: false);
      final key = favoriteKeyForProduct(id: 42, name: 'Campus Shirt');
      if (FavoriteService.instance.isFavorite(key)) {
        await FavoriteService.instance.toggle(key);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byTooltip('Add to favorites'));
      await tester.pump();
      final burstFinder = find.byKey(const ValueKey('favorite-like-animation'));
      expect(burstFinder, findsOneWidget);
      final lottie = tester.widget<LottieBuilder>(burstFinder);
      expect(lottie.delegates?.values?.single.value, const Color(0xFFFCB315));
      await tester.pumpAndSettle();
      final savedFavoriteButton = tester.widget<IconButton>(
        find.byWidgetPredicate(
          (widget) =>
              widget is IconButton && widget.tooltip == 'Remove from favorites',
        ),
      );
      expect(
        savedFavoriteButton.style!.backgroundColor!.resolve({}),
        const Color(0xFFEEF0F3),
      );
      final removeFavIcon = tester.widget<Icon>(
        find.descendant(
          of: find.byTooltip('Remove from favorites'),
          matching: find.byType(Icon),
        ),
      );
      expect(removeFavIcon.color, const Color(0xFFFCB315));
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'badge uses real listing age or supplied sales, never a blanket New fallback',
    (tester) async => withCatalog(() async {
      for (final (row, expected) in [
        (productRow()..['sold_count'] = 3, 'Hot'),
        (
          productRow()
            ..['submitted_at'] = DateTime.now()
                .toUtc()
                .subtract(const Duration(days: 8))
                .toIso8601String(),
          null,
        ),
        (productRow()..remove('submitted_at'), null),
        (
          productRow()
            ..['submitted_at'] = DateTime.now()
                .toUtc()
                .add(const Duration(days: 1))
                .toIso8601String(),
          null,
        ),
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await showProduct(tester, row: row);
        final badge = find.byKey(const ValueKey('product-listing-badge'));
        if (expected == null) {
          expect(badge, findsNothing);
        } else {
          expect(
            find.descendant(of: badge, matching: find.text(expected)),
            findsOneWidget,
          );
          expect(
            tester.getTopLeft(badge).dy,
            greaterThanOrEqualTo(
              tester
                  .getBottomLeft(
                    find.byKey(const ValueKey('product-heading-name')),
                  )
                  .dy,
            ),
          );
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'all product detail text uses the existing UI font including owner review status',
    (tester) async => withCatalog(() async {
      for (final owner in [false, true]) {
        await showProduct(tester, owner: owner);
        for (final element
            in find
                .descendant(
                  of: find.byType(ProductDetailsScreen),
                  matching: find.byType(Text),
                )
                .evaluate()) {
          final text = element.widget as Text;
          final style = DefaultTextStyle.of(element).style.merge(text.style);
          expect(style.fontFamily, AppTypography.family, reason: text.data);
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'required choices block checkout, selected API options reach checkout once',
    (tester) async => withCatalog(() async {
      await showProduct(tester);
      // Until the required Size is chosen the top price is a "From" price.
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-selected-price')))
            .textSpan!
            .toPlainText(),
        'From ₱250.00',
      );
      final missingBuy = find.widgetWithText(ElevatedButton, 'Select Size');
      expect(missingBuy, findsOneWidget);
      final missingBuyButton = tester.widget<ElevatedButton>(missingBuy);
      expect(missingBuyButton.onPressed, isNotNull);
      expect(
        missingBuyButton.style!.backgroundColor!.resolve({}),
        const Color(0xFFFEF3D6),
      );
      expect(
        missingBuyButton.style!.foregroundColor!.resolve({}),
        const Color(0xFF4A3300),
      );
      final buyHint = tester.widget<Semantics>(
        find.ancestor(of: missingBuy, matching: find.byType(Semantics)).first,
      );
      expect(buyHint.properties.hint, 'Choose a size first');
      final cartAction = find.byKey(
        const ValueKey('product-bottom-add-to-cart-button'),
      );
      final cartOpacity = find
          .ancestor(of: cartAction, matching: find.byType(Opacity))
          .first;
      expect(tester.widget<Opacity>(cartOpacity).opacity, .6);
      expect(
        tester
            .widget<TextButton>(
              find.descendant(
                of: cartAction,
                matching: find.byType(TextButton),
              ),
            )
            .onPressed,
        isNotNull,
      );
      await tester.tap(missingBuy);
      await tester.pump();
      expect(find.byType(CheckoutScreen), findsNothing);
      // Missing choice: scrolled to Size, red hint only for 2 seconds.
      expect(find.text('Choose one to continue'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('variant-group-error-bar')),
        findsNothing,
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Choose one to continue'), findsNothing);
      expect(find.text('Select one'), findsOneWidget);
      await choose(tester, 'Size', 'M');
      expect(find.text('Select Size'), findsNothing);
      final readyBuy = find.widgetWithText(ElevatedButton, 'Buy Now');
      expect(readyBuy, findsOneWidget);
      expect(
        tester
            .widget<ElevatedButton>(readyBuy)
            .style!
            .backgroundColor!
            .resolve({}),
        const Color(0xFFFCB315),
      );
      final readyCartOpacity = find
          .ancestor(
            of: find.byKey(const ValueKey('product-bottom-add-to-cart-button')),
            matching: find.byType(Opacity),
          )
          .first;
      expect(tester.widget<Opacity>(readyCartOpacity).opacity, 1);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-selected-price')))
            .textSpan!
            .toPlainText(),
        '\u20b1260.00',
      );
      await choose(tester, 'Print', 'Front');
      await choose(tester, 'Print', 'Back');
      await tester.tap(find.text('Buy Now'));
      await tester.pumpAndSettle();
      final checkout = tester.widget<CheckoutScreen>(
        find.byType(CheckoutScreen),
      );
      expect(checkout.selection.quantity, 1);
      expect(checkout.category, 'Clothing and Merch');
      expect(checkout.selection.unitPrice, 273);
      expect(checkout.selection.customizationPayload, [
        {'group': 'Size', 'option': 'M', 'extra_price': '10.00'},
        {'group': 'Print', 'option': 'Front', 'extra_price': '5.00'},
        {'group': 'Print', 'option': 'Back', 'extra_price': '8.00'},
      ]);
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'cart requires Size and warns about the same selection without adding twice',
    (tester) async => withCatalog(() async {
      await showProduct(tester);
      // Required Size blocks Add to Cart until chosen.
      await tester.tap(find.text('Add to Cart'));
      await tester.pump();
      expect(CartService.instance.items, isEmpty);
      expect(find.text('Choose one to continue'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      await choose(tester, 'Size', 'L');
      await choose(tester, 'Size', 'S');
      // Single choice: picking S unselects L.
      expect(
        tester.getSemantics(find.byKey(const ValueKey('variant-Size-L'))),
        isSemantics(isChecked: false, isInMutuallyExclusiveGroup: true),
      );
      expect(
        tester.getSemantics(find.byKey(const ValueKey('variant-Size-S'))),
        isSemantics(isChecked: true),
      );
      await tester.tap(find.text('Add to Cart'));
      await tester.pumpAndSettle();
      expect(CartService.instance.items.single.quantity, 1);

      // The same selection is already in the cart. Only the stepper adds units.
      await tester.tap(find.text('Add to Cart'));
      await tester.pumpAndSettle();
      final item = CartService.instance.items.single;
      expect(item.quantity, 1);
      expect(find.text('Campus Shirt is already in your cart.'), findsOneWidget);
      expect(find.text('Undo'), findsNothing);
      expect(item.category, 'Clothing and Merch');
      expect(item.unitPrice, 250);
      expect(item.selections.single.option, 'S');
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'Buy Now opens Checkout at quantity 1 capped by option stock; price follows add-ons',
    (tester) async => withCatalog(() async {
      final row = productRow();
      ((row['customization_options'] as List).first as Map)['options'] = [
        {'name': 'S', 'stock': 7, 'extra_price': '0'},
        {'name': 'M', 'stock': 30, 'extra_price': '10'},
      ];
      await showProduct(tester, row: row);
      await choose(tester, 'Size', 'M');
      String price() => tester
          .widget<Text>(find.byKey(const ValueKey('product-selected-price')))
          .textSpan!
          .toPlainText();
      expect(price(), '₱260.00');
      await choose(tester, 'Print', 'Front');
      expect(price(), '₱265.00');
      expect(find.text('+₱5.00'), findsOneWidget);

      await tester.tap(find.text('Buy Now'));
      await tester.pumpAndSettle();
      final checkout = tester.widget<CheckoutScreen>(
        find.byType(CheckoutScreen),
      );
      expect(checkout.selection.quantity, 1);
      expect(checkout.selection.maxQuantity, 30);
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();
      expect(find.text('2'), findsOneWidget);

      // Smaller stock option still caps Checkout's stepper at option stock.
      final cappedRow = productRow();
      ((cappedRow['customization_options'] as List).first as Map)['options'] = [
        {'name': 'S', 'stock': 7, 'extra_price': '0'},
        {'name': 'M', 'stock': 2, 'extra_price': '10'},
      ];
      await tester.pumpWidget(const SizedBox.shrink());
      await showProduct(tester, row: cappedRow);
      await choose(tester, 'Size', 'M');
      await tester.tap(find.text('Buy Now'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();
      expect(find.text('Max 2'), findsOneWidget);
      final plusInk = find
          .ancestor(
            of: find.byIcon(LucideIcons.plus),
            matching: find.byType(InkResponse),
          )
          .first;
      expect(tester.widget<InkResponse>(plusInk).onTap, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'saved colors use circles and retain image selection; other options stay text',
    (tester) async => withCatalog(() async {
      const image =
          'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAusB9Wl6SukAAAAASUVORK5CYII=';
      const colorImage =
          'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==';
      final row = productRow()..['image_url'] = image;
      // Circles come from the seller's hex color (backend "color").
      (row['customization_options'] as List).add({
        'name': 'Color',
        'options': [
          {'name': 'Navy', 'image': colorImage, 'color': '#1A1851'},
        ],
      });
      await showProduct(tester, row: row);
      final dots = find.byKey(const ValueKey('product-photo-dots'));
      final thumbStrip = find.byKey(const ValueKey('product-thumb-strip'));
      expect(dots, findsOneWidget);
      expect(thumbStrip, findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('product-overview'))).dy,
        closeTo(tester.getBottomLeft(thumbStrip).dy + 16, .1),
      );
      final swatch = tester.widget<Container>(
        find.byKey(const ValueKey('color-swatch-Color-Navy')),
      );
      expect((swatch.decoration as BoxDecoration).shape, BoxShape.circle);
      expect(
        (swatch.decoration as BoxDecoration).color,
        const Color(0xFF1A1851),
      );
      await choose(tester, 'Color', 'Navy');
      expect(
        tester
            .getSemantics(find.byKey(const ValueKey('variant-Color-Navy')))
            .flagsCollection
            .isSelected,
        ui.Tristate.isTrue,
      );
      // Title names the chosen color; selected circle has a 2px navy ring.
      expect(find.text('Color: Navy *'), findsOneWidget);
      expect(find.text('Colors'), findsNothing);
      final ring =
          tester
                  .widget<Container>(
                    find.byKey(const ValueKey('variant-ring-Color-Navy')),
                  )
                  .decoration!
              as BoxDecoration;
      expect(ring.border!.top.color, const Color(0xFF1A1851));
      expect(ring.border!.top.width, 2);
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      expect(
        tester.widget<PageView>(find.byType(PageView)).controller!.page,
        1,
      );
      expect(
        find.byKey(const ValueKey('product-option-preview')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('product-option-preview-label')),
        findsNothing,
      );
      await tester.drag(find.byType(PageView), const Offset(280, 0));
      await tester.pumpAndSettle();
      expect(
        tester.widget<PageView>(find.byType(PageView)).controller!.page,
        0,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'description stays fully visible without expand/collapse controls',
    (tester) async => withCatalog(() async {
      final row = productRow()
        ..['description'] = List.filled(
          8,
          'Comfortable campus clothing for everyday activities.',
        ).join(' ');
      await showProduct(tester, row: row);
      final body = find.byKey(const ValueKey('product-description-text'));
      await tester.scrollUntilVisible(
        body,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(body).data, row['description']);
      expect(tester.widget<Text>(body).maxLines, isNull);
      expect(
        find.byKey(const ValueKey('product-description-toggle')),
        findsNothing,
      );
      expect(find.byType(AnimatedSize), findsNothing);
      expect(
        tester
            .getTopLeft(find.byKey(const ValueKey('product-variant-choices')))
            .dy,
        lessThan(tester.getTopLeft(find.text('Description')).dy),
      );
      await choose(tester, 'Size', 'M');
      expect(
        tester.getSemantics(find.byKey(const ValueKey('variant-Size-M'))),
        isSemantics(isChecked: true),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'no saved variants hides the complete option section without fake choices',
    (tester) async => withCatalog(() async {
      final row = productRow()
        ..['customization_enabled'] = false
        ..['customization_options'] = [];
      await showProduct(tester, row: row, size: const Size(320, 700), scale: 2);
      expect(find.byKey(const ValueKey('sample-variants-label')), findsNothing);
      expect(find.text('No variants available.'), findsNothing);
      expect(find.text('Variants'), findsNothing);
      expect(
        find.byKey(const ValueKey('product-variant-choices')),
        findsNothing,
      );
      expect(find.byType(FilterChip), findsNothing);
      expect(find.byKey(const ValueKey('variant-Color-Gold')), findsNothing);
      await tester.tap(find.text('Add to Cart'));
      await tester.pumpAndSettle();
      expect(CartService.instance.items.single.selections, isEmpty);
      expect(CartService.instance.items.single.unitPrice, 250);
      await tester.tap(find.text('Buy Now'));
      await tester.pumpAndSettle();
      final checkout = tester.widget<CheckoutScreen>(
        find.byType(CheckoutScreen),
      );
      expect(checkout.selection.quantity, 1);
      expect(checkout.selection.selections, isEmpty);
      expect(checkout.selection.unitPrice, 250);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'name and price share a row or stack, followed by reviews and saved content with all footer actions',
    (tester) async => withCatalog(() async {
      for (final (size, scale) in [
        (const Size(375, 812), 1.0),
        (const Size(320, 700), 2.0),
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await showProduct(tester, size: size, scale: scale);
        final name = find.byKey(const ValueKey('product-heading-name'));
        await tester.scrollUntilVisible(
          name,
          160,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        final seller = find.byKey(const ValueKey('product-heading-seller'));
        final sellerSection = find.byKey(
          const ValueKey('product-seller-section'),
        );
        final description = find.text('Description');
        final descriptionBody = find.byKey(
          const ValueKey('product-description-text'),
        );
        final options = find.byKey(const ValueKey('product-variant-choices'));
        final price = find.byKey(const ValueKey('product-selected-price'));
        expect(find.text('Test Campus Seller'), findsOneWidget);
        expect(
          tester.widget<Text>(seller).style!.fontSize,
          lessThan(tester.widget<Text>(name).style!.fontSize!),
        );
        expect(
          tester.getTopLeft(seller).dy,
          greaterThan(tester.getBottomLeft(name).dy),
        );
        // Row when the price fits, stacked otherwise (always at 2x text).
        // The test font is wider than Inter, so "₱250.00" may stack at 1x.
        final priceStacked =
            tester.getTopLeft(price).dy >= tester.getBottomLeft(name).dy - 0.1;
        if (scale > 1.4) expect(priceStacked, isTrue);
        if (priceStacked) {
          expect(tester.getTopLeft(price).dx, closeTo(20, 0.1));
          expect(
            tester.getTopLeft(price).dy,
            greaterThanOrEqualTo(tester.getBottomLeft(name).dy),
          );
        } else {
          expect(
            tester.getTopLeft(price).dx,
            greaterThan(tester.getTopRight(name).dx),
          );
          expect(
            tester.getTopLeft(price).dy,
            closeTo(tester.getTopLeft(name).dy, .1),
          );
        }
        expect(
          tester
              .getTopLeft(find.byKey(const ValueKey('product-variant-choices')))
              .dy,
          greaterThan(tester.getBottomLeft(price).dy),
        );
        // Options end with an 8px band, then 12px before Description; Description
        // -> 12px -> 6px band -> 12px (30px) -> Seller.
        expect(
          tester.getTopLeft(description).dy,
          closeTo(tester.getBottomLeft(options).dy + 12, 0.1),
        );
        expect(
          tester.getTopLeft(sellerSection).dy,
          closeTo(tester.getBottomLeft(descriptionBody).dy + 30, 0.1),
        );
        final dot = find.byKey(const ValueKey('product-seller-status-dot'));
        final status = find.byKey(const ValueKey('product-seller-status'));
        final avatar = find.byKey(const ValueKey('product-seller-photo'));
        expect(
          tester.getTopRight(avatar).dx,
          lessThan(tester.getTopLeft(seller).dx),
        );
        expect(
          tester.getTopLeft(status).dy,
          greaterThan(tester.getBottomLeft(seller).dy),
        );
        expect(
          tester.getTopLeft(dot).dx,
          closeTo(tester.getTopLeft(seller).dx, 0.1),
        );
        expect(find.text('Offline'), findsOneWidget);
        expect(find.byTooltip('Seller offline'), findsOneWidget);
        final chatBtn = find.byKey(
          const ValueKey('product-bottom-chat-button'),
        );
        final chatDivider = find.byKey(
          const ValueKey('product-bottom-chat-divider'),
        );
        final addToCartBtn = find.byKey(
          const ValueKey('product-bottom-add-to-cart-button'),
        );
        final buyNowBtn = find.widgetWithText(ElevatedButton, 'Select Size');
        expect(chatBtn, findsOneWidget);
        expect(find.text('Chat'), findsOneWidget);
        expect(chatDivider, findsOneWidget);
        expect(addToCartBtn, findsOneWidget);
        expect(find.text('Add to Cart'), findsOneWidget);
        expect(
          tester.getTopRight(chatBtn).dx,
          lessThanOrEqualTo(tester.getTopLeft(chatDivider).dx),
        );
        expect(
          tester.getTopRight(chatDivider).dx,
          lessThanOrEqualTo(tester.getTopLeft(addToCartBtn).dx),
        );
        if (scale > 1.4) {
          expect(
            tester.getBottomLeft(addToCartBtn).dy,
            lessThanOrEqualTo(tester.getTopLeft(buyNowBtn).dy),
          );
        } else {
          expect(
            tester.getTopRight(addToCartBtn).dx,
            lessThanOrEqualTo(tester.getTopLeft(buyNowBtn).dx),
          );
        }
        final priceText = tester.widget<Text>(price);
        // Required Size not chosen yet: "From " + peso glyph + amount.
        final peso = (priceText.textSpan! as TextSpan).children!
            .cast<TextSpan>()
            .firstWhere((span) => span.text == '\u20b1');
        expect(peso.style!.fontFamily, priceText.style!.fontFamily);
        expect(peso.style!.fontWeight, priceText.style!.fontWeight);
        expect(peso.style!.fontSize, priceText.style!.fontSize);
        expect(priceText.semanticsLabel, 'From \u20b1250.00');
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'seller avatar uses saved photo and safely falls back when missing or broken',
    (tester) async => withCatalog(() async {
      for (final photo in [
        'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==',
        '',
        'data:image/png;base64,invalid',
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await showProduct(
          tester,
          row: productRow()..['seller_photo_url'] = photo,
        );
        final avatar = find.byKey(const ValueKey('product-seller-photo'));
        expect(tester.widget<ProductImage>(avatar).imageUrl, photo);
        expect(tester.getSize(avatar), const Size(44, 44));
        expect(find.text('Offline'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'saved option groups stack at phone and wide sizes',
    (tester) async => withCatalog(() async {
      for (final (size, scale) in [
        (const Size(375, 812), 1.0),
        (const Size(812, 600), 1.0),
        (const Size(320, 700), 2.0),
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await showProduct(
          tester,
          row: variantSampleRow(),
          size: size,
          scale: scale,
        );
        final colors = find.byKey(const ValueKey('variant-group-Color'));
        final sizes = find.byKey(const ValueKey('variant-group-Size'));
        expect(find.text('Variants'), findsNothing);
        expect(
          tester.getTopLeft(sizes).dy,
          greaterThan(tester.getBottomLeft(colors).dy),
        );
        await choose(tester, 'Color', 'Navy');
        await choose(tester, 'Size', 'L');
        await tester.tap(find.text('Buy Now'));
        await tester.pumpAndSettle();
        final selection = tester
            .widget<CheckoutScreen>(find.byType(CheckoutScreen))
            .selection;
        expect(
          selection.selections.map(
            (option) => '${option.group}:${option.option}',
          ),
          ['Color:Navy', 'Size:L'],
        );
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'group style comes from saved hex colors, name length and prices without changing payload names',
    (tester) async => withCatalog(() async {
      // (group, option names, hex colors or null, expected style)
      final cases = [
        ('Variant', ['Navy', 'White'], ['#1A1851', '#FFFFFF'], 'color'),
        // Color words alone no longer make circles: a hex is required.
        ('Colors', ['RED Cream'], null, 'list'),
        ('Flavor', ['Green', 'Brown'], null, 'list'),
        ('Size', ['M', 'L'], null, 'size'),
        ('Color', ['Custom shade'], null, 'list'),
      ];
      for (final (group, names, colors, style) in cases) {
        await tester.pumpWidget(const SizedBox.shrink());
        final row = productRow()
          ..['customization_options'] = [
            {
              'name': group,
              'required': true,
              'selection': 'single',
              'options': [
                for (var i = 0; i < names.length; i++)
                  {'name': names[i], 'color': ?colors?[i]},
              ],
            },
          ];
        await showProduct(tester, row: row);
        for (final name in names) {
          final swatch = find.byKey(ValueKey('color-swatch-$group-$name'));
          final box = find.byKey(ValueKey('variant-box-$group-$name'));
          expect(swatch, style == 'color' ? findsOneWidget : findsNothing);
          expect(box, style == 'size' ? findsOneWidget : findsNothing);
          // Circles show the name only in the title after choosing.
          expect(
            find.text(name),
            style == 'color' ? findsNothing : findsOneWidget,
          );
        }
        await choose(tester, group, names.first);
        await tester.tap(find.text('Buy Now'));
        await tester.pumpAndSettle();
        final selection = tester
            .widget<CheckoutScreen>(find.byType(CheckoutScreen))
            .selection;
        expect(selection.selections.single.group, group);
        expect(selection.selections.single.option, names.first);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'saved web color and size options use circles and text without select placeholder text',
    (tester) async => withCatalog(() async {
      await showProduct(
        tester,
        row: variantSampleRow(),
        size: const Size(320, 700),
        scale: 2,
      );
      // Required groups: name + red " *"; no Required/Optional pills.
      for (final group in ['Color', 'Size']) {
        final title = tester.widget<Text>(
          find.byKey(ValueKey('variant-group-title-$group')),
        );
        expect(title.textSpan!.toPlainText(), '$group *');
        final star = (title.textSpan! as TextSpan).children!.last as TextSpan;
        expect(star.style!.color, const Color(0xFFB42318));
      }
      expect(find.text('Required'), findsNothing);
      expect(find.text('Optional'), findsNothing);
      expect(find.text('Select one'), findsNWidgets(2));
      expect(find.byType(FilterChip), findsNothing);
      expect(find.text('L'), findsOneWidget); // size box
      await choose(tester, 'Color', 'Gold');
      await choose(tester, 'Size', 'L');
      expect(
        tester
            .getSemantics(find.byKey(const ValueKey('variant-Color-Gold')))
            .flagsCollection
            .isSelected,
        ui.Tristate.isTrue,
      );
      expect(find.text('Color: Gold *'), findsOneWidget); // required group
      // Selected size box: navy fill, white text, no check icon.
      final box =
          tester
                  .widget<AnimatedContainer>(
                    find.byKey(const ValueKey('variant-box-Size-L')),
                  )
                  .decoration!
              as BoxDecoration;
      expect(box.color, const Color(0xFF1A1851));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('variant-Size-L')),
          matching: find.byType(Icon),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'unavailable and owner views keep purchase restrictions',
    (tester) async => withCatalog(() async {
      final row = productRow()
        ..['stock'] = 0
        ..['inventory_status'] = 'out_of_stock';
      await showProduct(tester, row: row);
      expect(find.byKey(const ValueKey('product-listing-badge')), findsNothing);
      expect(
        tester
            .widget<ElevatedButton>(
              find.widgetWithText(ElevatedButton, 'Select Size'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<TextButton>(
              find.descendant(
                of: find.byKey(
                  const ValueKey('product-bottom-add-to-cart-button'),
                ),
                matching: find.byType(TextButton),
              ),
            )
            .onPressed,
        isNull,
      );
      await showProduct(tester, owner: true);
      expect(find.byKey(const ValueKey('product-listing-badge')), findsNothing);
      expect(find.text('Buy Now'), findsNothing);
      expect(find.text('Add to Cart'), findsNothing);
      expect(find.text('Edit Product'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  for (final (size, scale, brightness, highContrast) in [
    (const Size(320, 700), 2.0, Brightness.light, false),
    (const Size(812, 375), 2.0, Brightness.light, false),
    (const Size(280, 700), 1.0, Brightness.light, false),
    (const Size(390, 844), 1.0, Brightness.dark, false),
    (const Size(390, 844), 2.0, Brightness.dark, true),
  ]) {
    testWidgets(
      'responsive product choices fit $size scale $scale $brightness contrast $highContrast',
      (tester) async => withCatalog(() async {
        await showProduct(
          tester,
          size: size,
          scale: scale,
          brightness: brightness,
          highContrast: highContrast,
          bottomInset: 24,
        );
        await choose(tester, 'Size', 'M');
        final buy = find.widgetWithText(ElevatedButton, 'Buy Now');
        expect(tester.getRect(buy).bottom, lessThanOrEqualTo(size.height - 24));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        tester.view.reset();
      }),
    );
  }

  testWidgets(
    'capture native layout when PRODUCT_DETAILS_REVIEW_DIR is supplied',
    (tester) async => withCatalog(() async {
      final output = Platform.environment['PRODUCT_DETAILS_REVIEW_DIR'];
      if (output == null) return;
      await tester.runAsync(() async {
        await (FontLoader(
              'Inter',
            )..addFont(rootBundle.load('assets/fonts/inter/InterVariable.ttf')))
            .load();
        final poppins = FontLoader('Poppins');
        for (final face in [
          'Regular',
          'Medium',
          'SemiBold',
          'Bold',
          'ExtraBold',
        ]) {
          poppins.addFont(
            rootBundle.load('assets/fonts/poppins/Poppins-$face.ttf'),
          );
        }
        await poppins.load();
        final currencyFont =
            Platform.environment['PRODUCT_DETAILS_REVIEW_ROBOTO'];
        if (currencyFont != null) {
          await (FontLoader('Roboto')..addFont(
                Future.value(
                  ByteData.sublistView(File(currencyFont).readAsBytesSync()),
                ),
              ))
              .load();
        }
        await (FontLoader(
          'MaterialIcons',
        )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
        await (FontLoader('packages/lucide_icons/Lucide')..addFont(
              rootBundle.load('packages/lucide_icons/assets/lucide.ttf'),
            ))
            .load();
      });
      Future<void> captureFrame(GlobalKey capture, String filename) async {
        void repaint(RenderObject object) {
          object.markNeedsPaint();
          object.visitChildren(repaint);
        }

        repaint(capture.currentContext!.findRenderObject()!);
        await tester.pump();
        await tester.runAsync(() async {
          final boundary =
              capture.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final rendered = await boundary.toImage(pixelRatio: 2);
          final bytes = await rendered.toByteData(
            format: ui.ImageByteFormat.png,
          );
          final dir = Directory(output)..createSync(recursive: true);
          File(
            '${dir.path}/$filename.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          rendered.dispose();
        });
      }

      final capture = GlobalKey();
      await showProduct(tester, capture: capture);
      await captureFrame(capture, 'product-details-entry');
      await choose(tester, 'Size', 'M');
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-selected-price')))
            .textSpan!
            .toPlainText(),
        '\u20b1260.00',
      );
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(330);
      await tester.pumpAndSettle();
      await captureFrame(capture, 'product-details');
      for (final (size, scale, filename) in [
        (const Size(320, 700), 2.0, 'product-details-small-text'),
        (const Size(812, 375), 1.5, 'product-details-landscape'),
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        final responsiveCapture = GlobalKey();
        await showProduct(
          tester,
          size: size,
          scale: scale,
          capture: responsiveCapture,
        );
        await choose(tester, 'Size', 'M');
        await captureFrame(responsiveCapture, filename);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      final sampleCapture = GlobalKey();
      await showProduct(
        tester,
        row: variantSampleRow(),
        capture: sampleCapture,
      );
      await choose(tester, 'Color', 'Navy');
      await choose(tester, 'Size', 'L');
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(300);
      await tester.pumpAndSettle();
      await captureFrame(sampleCapture, 'product-details-web-variants');
      await tester.pumpWidget(const SizedBox.shrink());
      final coffeeCapture = GlobalKey();
      await showProduct(
        tester,
        capture: coffeeCapture,
        size: const Size(390, 844),
        row: productRow()
          ..['name'] = 'Hot Coffee'
          ..['category'] = 'Food & Beverages'
          ..['price'] = '30'
          ..['description'] = 'Freshly prepared coffee.'
          ..['customization_options'] = [
            {
              'name': 'Flavor',
              'required': true,
              'options': [
                {'name': 'RED Cream'},
              ],
            },
          ],
      );
      await captureFrame(coffeeCapture, 'product-details-coffee');
      await choose(tester, 'Flavor', 'RED Cream');
      await tester.ensureVisible(
        find.byKey(const ValueKey('product-reviews-heading')),
      );
      await tester.pumpAndSettle();
      await captureFrame(coffeeCapture, 'product-details-coffee-lower');
      for (final (highContrast, filename) in [
        (false, 'product-details-dark-parent'),
        (true, 'product-details-high-contrast-unavailable'),
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        final stateCapture = GlobalKey();
        await showProduct(
          tester,
          capture: stateCapture,
          brightness: Brightness.dark,
          highContrast: highContrast,
          bottomInset: 24,
          row: highContrast
              ? (productRow()
                  ..['stock'] = 0
                  ..['inventory_status'] = 'out_of_stock')
              : productRow(),
        );
        await captureFrame(stateCapture, filename);
      }
      for (final width in [390.0, 280.0]) {
        await tester.pumpWidget(const SizedBox.shrink());
        final ownerCapture = GlobalKey();
        await showProduct(
          tester,
          owner: true,
          capture: ownerCapture,
          size: Size(width, 844),
          row: productRow()
            ..['rating'] = 4.5
            ..['reviews_count'] = 3,
        );
        // Owner bar: note + Edit Product, never cart/Buy Now/favorite.
        expect(find.text('Edit Product'), findsOneWidget);
        expect(find.text('Buy Now'), findsNothing);
        expect(find.byTooltip('Add to favorites'), findsNothing);
        await captureFrame(ownerCapture, 'owner-${width.toInt()}-entry');
        await tester.ensureVisible(
          find.byKey(const ValueKey('product-reviews-heading')),
        );
        await tester.pumpAndSettle();
        await captureFrame(ownerCapture, 'owner-${width.toInt()}-reviews');
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'carousel combines main and option photos without duplicates and caps at eight',
    (tester) async => withCatalog(() async {
      String gif(String tag) =>
          'data:image/gif;name=$tag;base64,'
          'R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==';
      final cover = gif('cover');
      final row = productRow()
        ..['image_url'] = cover
        ..['images'] = [cover, for (var i = 0; i < 6; i++) gif('product-$i')]
        ..['customization_options'] = [
          {
            'name': 'Size',
            'selection': 'single',
            'required': true,
            'options': [
              {'name': 'Small', 'stock': 5, 'image': cover},
              {'name': 'Medium', 'stock': 5, 'image': gif('medium')},
              {'name': 'Large', 'stock': 5, 'image': gif('large')},
            ],
          },
        ];
      await showProduct(tester, row: row);
      expect(
        tester
            .widget<PageView>(find.byType(PageView))
            .childrenDelegate
            .estimatedChildCount,
        8,
      );
      for (var i = 0; i < 8; i++) {
        expect(find.byKey(ValueKey('product-photo-dot-$i')), findsOneWidget);
        expect(find.byKey(ValueKey('gallery-option-label-$i')), findsNothing);
      }
      expect(find.byKey(const ValueKey('product-photo-dot-8')), findsNothing);
      expect(
        find.byKey(const ValueKey('product-option-preview')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('product-option-preview-label')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('product-thumb-strip')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'pizza gallery combines 1 main + Small + Medium photos with 3 centered navy dots and navy variant badge',
    (tester) async => withCatalog(() async {
      String gif(String tag) =>
          'data:image/gif;name=$tag;base64,'
          'R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==';
      final main = gif('pizza-main');
      final small = gif('pizza-small');
      final medium = gif('pizza-medium');
      final row = productRow()
        ..['name'] = 'Pizza'
        ..['image_url'] = main
        ..['images'] = [main]
        ..['customization_options'] = [
          {
            'name': 'Size',
            'selection': 'single',
            'required': true,
            'options': [
              {'name': 'Small', 'stock': 4, 'image': small},
              {'name': 'Medium', 'stock': 5, 'image': medium},
            ],
          },
        ];
      await showProduct(tester, row: row);
      final pageView = find.byType(PageView);
      final dots = find.byKey(const ValueKey('product-photo-dots'));
      expect(
        tester.widget<PageView>(pageView).childrenDelegate.estimatedChildCount,
        3,
      );
      expect(dots, findsOneWidget);
      expect(
        tester.getRect(dots).center.dx,
        closeTo(tester.view.physicalSize.width / 2, .1),
      );
      for (var i = 0; i < 3; i++) {
        expect(find.byKey(ValueKey('product-photo-dot-$i')), findsOneWidget);
        expect(find.byKey(ValueKey('gallery-option-label-$i')), findsNothing);
      }
      expect(find.byKey(const ValueKey('product-photo-dot-3')), findsNothing);
      expect(
        find.byKey(const ValueKey('product-option-preview')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('product-option-preview-label')),
        findsNothing,
      );
      await tester.drag(pageView, const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(tester.widget<PageView>(pageView).controller!.page, 1);
      expect(dots, findsOneWidget);
      expect(
        find.byKey(const ValueKey('product-option-preview-label')),
        findsNothing,
      );
      final smallBadge = find.byKey(const ValueKey('gallery-option-label-1'));
      expect(smallBadge, findsOneWidget);
      final badgeBox = tester.widget<Container>(smallBadge);
      expect(
        (badgeBox.decoration! as BoxDecoration).color,
        const Color(0xFF1A1851),
      );
      final badgeText = tester.widget<Text>(
        find.descendant(of: smallBadge, matching: find.byType(Text)),
      );
      expect(badgeText.data, 'Small');
      expect(badgeText.style?.color, Colors.white);
      final photoRect = tester.getRect(pageView);
      final badgeRect = tester.getRect(smallBadge);
      final firstDotRect = tester.getRect(
        find.byKey(const ValueKey('product-photo-dot-0')),
      );
      expect(badgeRect.top, greaterThanOrEqualTo(photoRect.bottom - 1));
      expect(badgeRect.left, greaterThanOrEqualTo(16));
      expect(badgeRect.right, lessThanOrEqualTo(firstDotRect.left));
      final dot1Box = tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byKey(const ValueKey('product-photo-dot-1')),
          matching: find.byType(AnimatedContainer),
        ),
      );
      expect(
        (dot1Box.decoration! as BoxDecoration).color,
        const Color(0xFF1A1851),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'carousel dots and option strip stay synced with navy variant badge and without yellow pill',
    (tester) async => withCatalog(() async {
      String gif(String tag) =>
          'data:image/gif;name=$tag;base64,'
          'R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==';
      final main = gif('main');
      final second = gif('second');
      final row = productRow()
        ..['image_url'] = main
        ..['images'] = [main, second]
        ..['customization_options'] = [
          {
            'name': 'Size',
            'selection': 'single',
            'required': true,
            'options': [
              {'name': 'Small', 'stock': 0, 'image': gif('small')},
              {'name': 'Medium', 'stock': 5, 'image': gif('medium')},
              {'name': 'Large', 'stock': 5},
            ],
          },
          {
            'name': 'Extras',
            'selection': 'multiple',
            'required': false,
            'options': [
              {'name': 'Sauce', 'image': gif('sauce'), 'extra_price': '5'},
              {'name': 'Napkin', 'extra_price': '0'},
            ],
          },
        ];
      await showProduct(tester, row: row);
      final pageView = find.byType(PageView);
      expect(
        tester.widget<PageView>(pageView).childrenDelegate.estimatedChildCount,
        5,
      );
      final dots = find.byKey(const ValueKey('product-photo-dots'));
      expect(dots, findsOneWidget);
      expect(
        tester.getRect(dots).center.dx,
        closeTo(tester.view.physicalSize.width / 2, .1),
      );
      final strip = find.byKey(const ValueKey('product-thumb-strip'));
      expect(strip, findsOneWidget);
      for (var i = 0; i < 3; i++) {
        expect(find.byKey(ValueKey('product-thumb-$i')), findsOneWidget);
      }
      final soldOutTile = find.byKey(const ValueKey('product-thumb-0'));
      expect(tester.widget<GestureDetector>(soldOutTile).onTap, isNull);
      for (final name in ['Small', 'Medium', 'Sauce']) {
        expect(
          find.descendant(of: strip, matching: find.text(name)),
          findsNothing,
        );
      }

      await tester.tap(find.byKey(const ValueKey('product-thumb-1')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('product-option-preview')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('product-option-preview-label')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('gallery-option-label-3')),
        findsOneWidget,
      );
      final mediumBadge = tester.widget<Container>(
        find.byKey(const ValueKey('gallery-option-label-3')),
      );
      expect(
        (mediumBadge.decoration! as BoxDecoration).color,
        const Color(0xFF1A1851),
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('gallery-option-label-3')),
          matching: find.text('Medium'),
        ),
        findsOneWidget,
      );
      expect(tester.widget<PageView>(pageView).controller!.page, 3);
      expect(dots, findsOneWidget);
      final mediumDot = tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byKey(const ValueKey('product-photo-dot-3')),
          matching: find.byType(AnimatedContainer),
        ),
      );
      expect(
        (mediumDot.decoration! as BoxDecoration).color,
        const Color(0xFF1A1851),
      );
      final mediumTile = tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byKey(const ValueKey('product-thumb-1')),
          matching: find.byType(AnimatedContainer),
        ),
      );
      expect(
        (mediumTile.decoration! as BoxDecoration).border!.top.color,
        const Color(0xFF1A1851),
      );
      expect(
        tester
            .getSemantics(find.byKey(const ValueKey('variant-Size-Medium')))
            .flagsCollection
            .isChecked,
        ui.CheckedState.isTrue,
      );
      expect(find.text('Buy Now'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('product-photo-dot-1')));
      await tester.pumpAndSettle();
      expect(tester.widget<PageView>(pageView).controller!.page, 1);

      await tester.tap(find.byKey(const ValueKey('product-thumb-2')));
      await tester.pumpAndSettle();
      expect(tester.widget<PageView>(pageView).controller!.page, 4);
      expect(
        find.byKey(const ValueKey('product-option-preview-label')),
        findsNothing,
      );
      expect(
        tester
            .getSemantics(find.byKey(const ValueKey('variant-Extras-Sauce')))
            .flagsCollection
            .isChecked,
        isNot(ui.CheckedState.isTrue),
      );
      await tester.pumpWidget(const SizedBox.shrink());

      await showProduct(tester, row: row, owner: true);
      await tester.tap(find.byKey(const ValueKey('product-thumb-1')));
      await tester.pumpAndSettle();
      expect(tester.widget<PageView>(pageView).controller!.page, 3);
      expect(find.byKey(const ValueKey('product-photo-dots')), findsOneWidget);
      expect(find.text('Edit Product'), findsOneWidget);
      expect(find.text('Buy Now'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());

      row['images'] = [main];
      await showProduct(tester, row: row);
      expect(
        tester
            .widget<PageView>(find.byType(PageView))
            .childrenDelegate
            .estimatedChildCount,
        4,
      );
      expect(find.byKey(const ValueKey('product-photo-dots')), findsOneWidget);
      expect(find.byKey(const ValueKey('product-thumb-strip')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());

      row['images'] = [main, second];
      row['customization_options'] = [
        {
          'name': 'Size',
          'selection': 'single',
          'required': true,
          'options': [
            {'name': 'Medium', 'stock': 5},
          ],
        },
      ];
      await showProduct(tester, row: row);
      expect(find.byKey(const ValueKey('product-thumb-strip')), findsNothing);
      expect(find.byKey(const ValueKey('product-photo-dots')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'title block B1 shows heading/From price, tag chips, split meta row and hides Expiry Date line',
    (tester) async => withCatalog(() async {
      final year = DateTime.now().year;
      final row = productRow()
        ..['name'] = 'Pizza'
        ..['price'] = '250'
        ..['category'] = 'Snacks'
        ..['stock'] = 130
        ..['sold_count'] = 0
        ..['expiry_date'] = '$year-11-20'
        ..['customization_options'] = [
          {
            'name': 'Size',
            'selection': 'single',
            'required': true,
            'options': [
              {'name': 'Small', 'stock': 40, 'extra_price': '0'},
              {'name': 'Medium', 'stock': 50, 'extra_price': '100'},
              {'name': 'Large', 'stock': 40, 'extra_price': '200'},
            ],
          },
        ];
      await showProduct(tester, row: row);

      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-heading-name')))
            .data,
        'Pizza',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-selected-price')))
            .textSpan!
            .toPlainText(),
        'From ₱250.00',
      );

      final tagRow = find.byKey(const ValueKey('product-tag-row'));
      expect(tagRow, findsOneWidget);
      expect(
        find.descendant(of: tagRow, matching: find.text('New')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tagRow, matching: find.text('Snacks')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tagRow, matching: find.text('Expires Nov 20')),
        findsOneWidget,
      );
      expect(find.text('Expiry Date'), findsNothing);

      final metaRow = find.byKey(const ValueKey('product-meta-row'));
      expect(metaRow, findsOneWidget);
      final ratingText = tester.widget<Text>(
        find.byKey(const ValueKey('product-rating-value')),
      );
      expect(ratingText.textSpan!.toPlainText(), 'No reviews yet');
      expect(ratingText.style!.fontWeight, FontWeight.w400);
      final stockSummary = find.byKey(const ValueKey('product-stock-summary'));
      final stockText = tester.widget<Text>(stockSummary);
      expect(stockText.textSpan!.toPlainText(), '130 left');
      expect(find.textContaining('0 sold'), findsNothing);
      expect(
        tester.getTopLeft(stockSummary).dx,
        greaterThan(
          tester
              .getTopLeft(find.byKey(const ValueKey('product-review-summary')))
              .dx,
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'price omits From when all required options cost the same',
    (tester) async => withCatalog(() async {
      final row = productRow()
        ..['price'] = '250'
        ..['customization_options'] = [
          {
            'name': 'Flavor',
            'selection': 'single',
            'required': true,
            'options': [
              {'name': 'Cheese', 'stock': 10, 'extra_price': '0'},
              {'name': 'Pepperoni', 'stock': 10, 'extra_price': '0'},
            ],
          },
        ];
      await showProduct(tester, row: row);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-selected-price')))
            .textSpan!
            .toPlainText(),
        '₱250.00',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'stock summary shows amber Only N left and Out of stock states',
    (tester) async => withCatalog(() async {
      await showProduct(
        tester,
        row: productRow()
          ..['sold_count'] = 120
          ..['stock'] = 4
          ..['inventory_status'] = 'low_stock',
      );
      final lowWidget = tester.widget<Text>(
        find.byKey(const ValueKey('product-stock-summary')),
      );
      final lowSpan = lowWidget.textSpan! as TextSpan;
      expect(lowSpan.toPlainText(), 'Only 4 left');
      final lowStockChild = lowSpan.children!.last as TextSpan;
      expect(lowStockChild.style!.color, const Color(0xFF854F0B));
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-sold-count')))
            .data,
        '· 120 sold',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await showProduct(
        tester,
        row: productRow()
          ..['sold_count'] = 12
          ..['stock'] = 0
          ..['inventory_status'] = 'out_of_stock',
      );
      final outWidget = tester.widget<Text>(
        find.byKey(const ValueKey('product-stock-summary')),
      );
      final outSpan = outWidget.textSpan! as TextSpan;
      expect(outSpan.toPlainText(), 'Out of stock');
      final outStockChild = outSpan.children!.last as TextSpan;
      expect(outStockChild.style!.color, const Color(0xFF993C1D));
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-sold-count')))
            .data,
        '· 12 sold',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'owner view omits New/Hot badge while keeping tag row category and meta row',
    (tester) async => withCatalog(() async {
      await showProduct(
        tester,
        owner: true,
        row: productRow()
          ..['category'] = 'Snacks'
          ..['sold_count'] = 5
          ..['stock'] = 20
          ..['rating'] = 4.5
          ..['reviews_count'] = 3,
      );
      expect(find.byKey(const ValueKey('product-listing-badge')), findsNothing);
      expect(find.text('New'), findsNothing);
      expect(find.text('Hot'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('product-tag-row')),
          matching: find.text('Snacks'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('product-meta-row')), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-rating-value')))
            .textSpan!
            .toPlainText(),
        '4.5 (3 reviews)',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-sold-count')))
            .data,
        '· 5 sold',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-stock-summary')))
            .textSpan!
            .toPlainText(),
        '20 left',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'meta row follows selected size stock, hides 0 sold, and keeps non-option products unchanged',
    (tester) async => withCatalog(() async {
      final row = productRow()
        ..['stock'] = 130
        ..['sold_count'] = 0
        ..['customization_options'] = [
          {
            'name': 'Size',
            'selection': 'single',
            'required': true,
            'options': [
              {'name': 'Medium', 'stock': 30, 'extra_price': '10'},
              {'name': 'Large', 'stock': 3, 'extra_price': '20'},
              {'name': 'Solo', 'stock': 1, 'extra_price': '0'},
            ],
          },
        ];
      await showProduct(tester, row: row);
      TextSpan stockSpan() =>
          tester
                  .widget<Text>(
                    find.byKey(const ValueKey('product-stock-summary')),
                  )
                  .textSpan!
              as TextSpan;

      expect(stockSpan().toPlainText(), '130 left');
      expect(find.byKey(const ValueKey('product-sold-count')), findsNothing);
      expect(find.textContaining('0 sold'), findsNothing);

      await choose(tester, 'Size', 'Medium');
      expect(stockSpan().toPlainText(), 'Medium · 30 left');
      expect(
        (stockSpan().children!.last as TextSpan).style!.color,
        const Color(0xFF1A1851),
      );

      await choose(tester, 'Size', 'Large');
      expect(stockSpan().toPlainText(), 'Large · Only 3 left');
      expect(
        (stockSpan().children!.last as TextSpan).style!.color,
        const Color(0xFF854F0B),
      );

      await choose(tester, 'Size', 'Solo');
      expect(stockSpan().toPlainText(), 'Solo · Last one');
      expect(
        (stockSpan().children!.last as TextSpan).style!.color,
        const Color(0xFF854F0B),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await showProduct(
        tester,
        row: productRow()
          ..['stock'] = 130
          ..['sold_count'] = 34,
      );
      expect(stockSpan().toPlainText(), '130 left');
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-sold-count')))
            .data,
        '· 34 sold',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await showProduct(
        tester,
        row: productRow()
          ..['customization_enabled'] = false
          ..['customization_options'] = []
          ..['stock'] = 27
          ..['sold_count'] = 0,
      );
      expect(stockSpan().toPlainText(), '27 left');

      await tester.pumpWidget(const SizedBox.shrink());
      await showProduct(
        tester,
        row: productRow()
          ..['customization_enabled'] = false
          ..['customization_options'] = []
          ..['stock'] = null
          ..['sold_count'] = 0,
      );
      expect(stockSpan().toPlainText(), '');
      expect(
        find.byKey(const ValueKey('product-review-summary')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'narrow 320px large-text meta row keeps stock whole and ellipsizes review label without overflow',
    (tester) async => withCatalog(() async {
      await tester.runAsync(() async {
        await (FontLoader(
              'Inter',
            )..addFont(rootBundle.load('assets/fonts/inter/InterVariable.ttf')))
            .load();
      });
      await showProduct(
        tester,
        size: const Size(320, 700),
        scale: 1.5,
        row: productRow()
          ..['rating'] = 4.8
          ..['reviews_count'] = 1234567890
          ..['sold_count'] = 34
          ..['stock'] = 96,
      );
      expect(find.byKey(const ValueKey('product-meta-row')), findsOneWidget);
      expect(
        tester.widget<Widget>(find.byKey(const ValueKey('product-meta-row'))),
        isA<Row>(),
      );
      final stockFinder = find.byKey(const ValueKey('product-stock-summary'));
      final ratingFinder = find.byKey(const ValueKey('product-rating-value'));
      final ratingWidget = tester.widget<Text>(ratingFinder);
      expect(ratingWidget.maxLines, 1);
      expect(ratingWidget.overflow, TextOverflow.ellipsis);
      expect(tester.getRect(stockFinder).height, lessThan(30));
      expect(tester.getRect(stockFinder).right, lessThanOrEqualTo(300.1));
      expect(
        tester.getRect(ratingFinder).right,
        lessThanOrEqualTo(tester.getRect(stockFinder).left),
      );
      expect(
        tester.getRect(find.byKey(const ValueKey('product-sold-count'))).right,
        lessThanOrEqualTo(tester.getRect(stockFinder).left),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      // Extreme 2.0x text scale at 320px also renders with zero overflow.
      await showProduct(
        tester,
        size: const Size(320, 700),
        scale: 2.0,
        row: productRow()
          ..['rating'] = 4.8
          ..['reviews_count'] = 1234567890
          ..['sold_count'] = 34
          ..['stock'] = 96,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      tester.view.reset();
    }),
  );

  testWidgets(
    'title block B1 shows heading/From price, tag chips, split meta row and hides Expiry Date line',
    (tester) async => withCatalog(() async {
      final year = DateTime.now().year;
      final row = productRow()
        ..['name'] = 'Pizza'
        ..['price'] = '250'
        ..['category'] = 'Snacks'
        ..['stock'] = 130
        ..['sold_count'] = 0
        ..['expiry_date'] = '$year-11-20'
        ..['customization_options'] = [
          {
            'name': 'Size',
            'selection': 'single',
            'required': true,
            'options': [
              {'name': 'Small', 'stock': 40, 'extra_price': '0'},
              {'name': 'Medium', 'stock': 50, 'extra_price': '100'},
              {'name': 'Large', 'stock': 40, 'extra_price': '200'},
            ],
          },
        ];
      await showProduct(tester, row: row);

      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-heading-name')))
            .data,
        'Pizza',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-selected-price')))
            .textSpan!
            .toPlainText(),
        'From ₱250.00',
      );

      final tagRow = find.byKey(const ValueKey('product-tag-row'));
      expect(tagRow, findsOneWidget);
      expect(
        find.descendant(of: tagRow, matching: find.text('New')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tagRow, matching: find.text('Snacks')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tagRow, matching: find.text('Expires Nov 20')),
        findsOneWidget,
      );
      expect(find.text('Expiry Date'), findsNothing);

      final metaRow = find.byKey(const ValueKey('product-meta-row'));
      expect(metaRow, findsOneWidget);
      final ratingText = tester.widget<Text>(
        find.byKey(const ValueKey('product-rating-value')),
      );
      expect(ratingText.textSpan!.toPlainText(), 'No reviews yet');
      final stockSummary = find.byKey(const ValueKey('product-stock-summary'));
      final stockText = tester.widget<Text>(stockSummary);
      expect(stockText.textSpan!.toPlainText(), '130 left');
      expect(find.textContaining('0 sold'), findsNothing);
      expect(
        tester.getTopLeft(stockSummary).dx,
        greaterThan(
          tester
              .getTopLeft(find.byKey(const ValueKey('product-review-summary')))
              .dx,
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'price omits From when all required options cost the same',
    (tester) async => withCatalog(() async {
      final row = productRow()
        ..['price'] = '250'
        ..['customization_options'] = [
          {
            'name': 'Flavor',
            'selection': 'single',
            'required': true,
            'options': [
              {'name': 'Cheese', 'stock': 10, 'extra_price': '0'},
              {'name': 'Pepperoni', 'stock': 10, 'extra_price': '0'},
            ],
          },
        ];
      await showProduct(tester, row: row);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-selected-price')))
            .textSpan!
            .toPlainText(),
        '₱250.00',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'stock summary shows amber Only N left and Out of stock states',
    (tester) async => withCatalog(() async {
      await showProduct(
        tester,
        row: productRow()
          ..['sold_count'] = 120
          ..['stock'] = 4
          ..['inventory_status'] = 'low_stock',
      );
      final lowWidget = tester.widget<Text>(
        find.byKey(const ValueKey('product-stock-summary')),
      );
      final lowSpan = lowWidget.textSpan! as TextSpan;
      expect(lowSpan.toPlainText(), 'Only 4 left');
      final lowStockChild = lowSpan.children!.last as TextSpan;
      expect(lowStockChild.style!.color, const Color(0xFF854F0B));
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-sold-count')))
            .data,
        '· 120 sold',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await showProduct(
        tester,
        row: productRow()
          ..['sold_count'] = 12
          ..['stock'] = 0
          ..['inventory_status'] = 'out_of_stock',
      );
      final outWidget = tester.widget<Text>(
        find.byKey(const ValueKey('product-stock-summary')),
      );
      final outSpan = outWidget.textSpan! as TextSpan;
      expect(outSpan.toPlainText(), 'Out of stock');
      final outStockChild = outSpan.children!.last as TextSpan;
      expect(outStockChild.style!.color, const Color(0xFF993C1D));
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-sold-count')))
            .data,
        '· 12 sold',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'owner view omits New/Hot badge while keeping tag row category and meta row',
    (tester) async => withCatalog(() async {
      await showProduct(
        tester,
        owner: true,
        row: productRow()
          ..['category'] = 'Snacks'
          ..['sold_count'] = 5
          ..['stock'] = 20
          ..['rating'] = 4.5
          ..['reviews_count'] = 3,
      );
      expect(find.byKey(const ValueKey('product-listing-badge')), findsNothing);
      expect(find.text('New'), findsNothing);
      expect(find.text('Hot'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('product-tag-row')),
          matching: find.text('Snacks'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('product-meta-row')), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-rating-value')))
            .textSpan!
            .toPlainText(),
        '4.5 (3 reviews)',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-sold-count')))
            .data,
        '· 5 sold',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-stock-summary')))
            .textSpan!
            .toPlainText(),
        '20 left',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'meta row follows selected size stock, hides 0 sold, and keeps non-option products unchanged',
    (tester) async => withCatalog(() async {
      final row = productRow()
        ..['stock'] = 130
        ..['sold_count'] = 0
        ..['customization_options'] = [
          {
            'name': 'Size',
            'selection': 'single',
            'required': true,
            'options': [
              {'name': 'Medium', 'stock': 30, 'extra_price': '10'},
              {'name': 'Large', 'stock': 3, 'extra_price': '20'},
              {'name': 'Solo', 'stock': 1, 'extra_price': '0'},
            ],
          },
        ];
      await showProduct(tester, row: row);
      TextSpan stockSpan() =>
          tester
                  .widget<Text>(
                    find.byKey(const ValueKey('product-stock-summary')),
                  )
                  .textSpan!
              as TextSpan;

      expect(stockSpan().toPlainText(), '130 left');
      expect(find.byKey(const ValueKey('product-sold-count')), findsNothing);
      expect(find.textContaining('0 sold'), findsNothing);

      await choose(tester, 'Size', 'Medium');
      expect(stockSpan().toPlainText(), 'Medium · 30 left');
      expect(
        (stockSpan().children!.last as TextSpan).style!.color,
        const Color(0xFF1A1851),
      );

      await choose(tester, 'Size', 'Large');
      expect(stockSpan().toPlainText(), 'Large · Only 3 left');
      expect(
        (stockSpan().children!.last as TextSpan).style!.color,
        const Color(0xFF854F0B),
      );

      await choose(tester, 'Size', 'Solo');
      expect(stockSpan().toPlainText(), 'Solo · Last one');
      expect(
        (stockSpan().children!.last as TextSpan).style!.color,
        const Color(0xFF854F0B),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await showProduct(
        tester,
        row: productRow()
          ..['stock'] = 130
          ..['sold_count'] = 34,
      );
      expect(stockSpan().toPlainText(), '130 left');
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('product-sold-count')))
            .data,
        '· 34 sold',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await showProduct(
        tester,
        row: productRow()
          ..['customization_enabled'] = false
          ..['customization_options'] = []
          ..['stock'] = 27
          ..['sold_count'] = 0,
      );
      expect(stockSpan().toPlainText(), '27 left');

      await tester.pumpWidget(const SizedBox.shrink());
      await showProduct(
        tester,
        row: productRow()
          ..['customization_enabled'] = false
          ..['customization_options'] = []
          ..['stock'] = null
          ..['sold_count'] = 0,
      );
      expect(stockSpan().toPlainText(), '');
      expect(
        find.byKey(const ValueKey('product-review-summary')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );

  testWidgets(
    'narrow 320px large-text meta row keeps stock whole and ellipsizes review label without overflow',
    (tester) async => withCatalog(() async {
      await tester.runAsync(() async {
        await (FontLoader(
              'Inter',
            )..addFont(rootBundle.load('assets/fonts/inter/InterVariable.ttf')))
            .load();
      });
      await showProduct(
        tester,
        size: const Size(320, 700),
        scale: 1.5,
        row: productRow()
          ..['rating'] = 4.8
          ..['reviews_count'] = 1234567890
          ..['sold_count'] = 34
          ..['stock'] = 96,
      );
      expect(find.byKey(const ValueKey('product-meta-row')), findsOneWidget);
      expect(
        tester.widget<Widget>(find.byKey(const ValueKey('product-meta-row'))),
        isA<Row>(),
      );
      final stockFinder = find.byKey(const ValueKey('product-stock-summary'));
      final ratingFinder = find.byKey(const ValueKey('product-rating-value'));
      final ratingWidget = tester.widget<Text>(ratingFinder);
      expect(ratingWidget.maxLines, 1);
      expect(ratingWidget.overflow, TextOverflow.ellipsis);
      expect(tester.getRect(stockFinder).height, lessThan(30));
      expect(tester.getRect(stockFinder).right, lessThanOrEqualTo(300.1));
      expect(
        tester.getRect(ratingFinder).right,
        lessThanOrEqualTo(tester.getRect(stockFinder).left),
      );
      expect(
        tester.getRect(find.byKey(const ValueKey('product-sold-count'))).right,
        lessThanOrEqualTo(tester.getRect(stockFinder).left),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      // Extreme 2.0x text scale at 320px also renders with zero overflow.
      await showProduct(
        tester,
        size: const Size(320, 700),
        scale: 2.0,
        row: productRow()
          ..['rating'] = 4.8
          ..['reviews_count'] = 1234567890
          ..['sold_count'] = 34
          ..['stock'] = 96,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      tester.view.reset();
    }),
  );

  testWidgets(
    'meta row separates sold count beside clickable reviews from selected variant stock on 390px and wider screens',
    (tester) async => withCatalog(() async {
      for (final width in [390.0, 720.0]) {
        final row = productRow()
          ..['rating'] = 4.6
          ..['reviews_count'] = 8
          ..['sold_count'] = 12
          ..['stock'] = 80
          ..['customization_options'] = [
            {
              'name': 'Size',
              'selection': 'single',
              'required': true,
              'options': [
                {'name': 'Small', 'stock': 30, 'extra_price': '0'},
                {'name': 'Large', 'stock': 50, 'extra_price': '20'},
              ],
            },
          ];
        await showProduct(tester, size: Size(width, 844), row: row);
        await choose(tester, 'Size', 'Large');

        final reviewFinder = find.byKey(
          const ValueKey('product-review-summary'),
        );
        final soldFinder = find.byKey(const ValueKey('product-sold-count'));
        final stockFinder = find.byKey(const ValueKey('product-stock-summary'));

        expect(
          tester.widget<Widget>(find.byKey(const ValueKey('product-meta-row'))),
          isA<Row>(),
        );
        expect(tester.widget<Text>(soldFinder).data, '· 12 sold');
        expect(
          tester.widget<Text>(stockFinder).textSpan!.toPlainText(),
          'Large · 50 left',
        );
        expect(
          tester.getTopLeft(soldFinder).dx,
          greaterThanOrEqualTo(tester.getTopLeft(reviewFinder).dx),
        );
        expect(
          tester.getTopRight(soldFinder).dx,
          lessThanOrEqualTo(tester.getTopLeft(stockFinder).dx),
        );

        await tester.tap(reviewFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }
      tester.view.reset();
    }),
  );

  testWidgets(
    'seller card shows bordered BFPT offline dot, Message chat button, and whole-card chat tap; owner hides button',
    (tester) async {
      var chatIntentCalls = 0;
      await http.runWithClient(
        () async {
          SharedPreferences.setMockInitialValues({
            'campushub_logged_user': jsonEncode({'id': 7, 'role': 'User'}),
            'campushub_chat_token': 'isolated-product-test-token',
          });
          await showProduct(
            tester,
            row: productRow()
              ..['program'] = 'BFPT'
              ..['seller'] = 'Maria Santos',
          );
          final section = find.byKey(const ValueKey('product-seller-section'));
          expect(section, findsOneWidget);
          final cardBox = tester.widget<Container>(
            find.descendant(
              of: section,
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Container &&
                    w.decoration is BoxDecoration &&
                    (w.decoration! as BoxDecoration).borderRadius ==
                        BorderRadius.circular(12),
              ),
            ),
          );
          final border =
              (cardBox.decoration! as BoxDecoration).border! as Border;
          expect(border.top.color, const Color(0xFFE2E8F0));

          expect(find.text('BFPT · Offline'), findsOneWidget);
          final dotBox =
              tester
                      .widget<Container>(
                        find.byKey(const ValueKey('product-seller-status-dot')),
                      )
                      .decoration!
                  as BoxDecoration;
          expect(dotBox.color, const Color(0xFF1A1851));

          final msgButton = find.byKey(
            const ValueKey('product-seller-message'),
          );
          expect(msgButton, findsOneWidget);
          expect(find.text('Message'), findsOneWidget);
          expect(
            tester
                .widget<Icon>(
                  find.descendant(of: msgButton, matching: find.byType(Icon)),
                )
                .icon,
            LucideIcons.messageCircle,
          );
          expect(
            tester
                .widget<Icon>(
                  find.descendant(
                    of: find.byKey(
                      const ValueKey('product-bottom-chat-button'),
                    ),
                    matching: find.byType(Icon),
                  ),
                )
                .icon,
            LucideIcons.messageCircle,
          );

          // Tapping Message opens chat flow.
          await tester.ensureVisible(msgButton);
          await tester.pumpAndSettle();
          await tester.tap(msgButton);
          await tester.pumpAndSettle();
          expect(chatIntentCalls, 1);
          ScaffoldMessenger.of(tester.element(msgButton)).clearSnackBars();
          await tester.pumpAndSettle();

          // Tapping the card InkWell outside the button also opens chat flow.
          await tester.tap(
            find.byKey(const ValueKey('product-heading-seller')),
          );
          await tester.pumpAndSettle();
          expect(chatIntentCalls, 2);
          await tester.pumpWidget(const SizedBox.shrink());

          // Owner view: no Message button.
          await showProduct(
            tester,
            owner: true,
            row: productRow()..['program'] = 'BFPT',
          );
          expect(
            find.byKey(const ValueKey('product-seller-message')),
            findsNothing,
          );
          expect(find.text('BFPT · Offline'), findsOneWidget);
          await tester.pumpWidget(const SizedBox.shrink());
          tester.view.reset();
        },
        () => MockClient((request) async {
          if (request.method == 'POST' &&
              request.url.path.endsWith('/products/interaction/')) {
            final data = jsonDecode(request.body) as Map<String, dynamic>;
            if (data['intent'] == 'chat') chatIntentCalls++;
            return http.Response(
              jsonEncode({'allowed': true, 'product_id': data['product_id']}),
              200,
            );
          }
          if (request.url.path.contains('/conversations')) {
            throw http.ClientException(
              'Presence unavailable in isolated UI test',
            );
          }
          return http.Response(jsonEncode({'products': []}), 200);
        }),
      );
    },
  );

  testWidgets(
    'empty reviews render on one line while rated reviews keep the full section',
    (tester) async => withCatalog(() async {
      await showProduct(tester, row: productRow());
      final heading = find.byKey(const ValueKey('product-reviews-heading'));
      final emptyState = find.byKey(
        const ValueKey('product-review-details-state'),
      );
      expect(tester.widget<Text>(heading).data, 'Ratings & Reviews');
      expect(tester.widget<Text>(emptyState).data, 'No reviews yet');
      expect(
        tester.getCenter(emptyState).dy,
        closeTo(tester.getCenter(heading).dy, 2.0),
      );
      expect(
        tester.getTopRight(emptyState).dx,
        greaterThan(tester.getTopLeft(heading).dx),
      );
      await tester.pumpWidget(const SizedBox.shrink());

      await showProduct(
        tester,
        row: productRow()
          ..['rating'] = 4.8
          ..['reviews_count'] = 12,
      );
      expect(find.text('4.8 / 5 (12 reviews)'), findsOneWidget);
      expect(
        find.text('Individual reviews are not available yet.'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      tester.view.reset();
    }),
  );

  testWidgets(
    'You May Also Like uses shared ProductCard, opens on tap, hides when empty, and fits at 2.0x text scale',
    (tester) async {
      final otherRow = productRow()
        ..['id'] = 88
        ..['name'] = 'Cheese Sticks'
        ..['price'] = '35'
        ..['seller'] = 'Ana Cruz'
        ..['seller_ref'] = 'mobile:9'
        ..['rating'] = 4.9
        ..['reviews_count'] = 4;

      await http.runWithClient(
        () async {
          SharedPreferences.setMockInitialValues({
            'campushub_logged_user': jsonEncode({'id': 7, 'role': 'User'}),
            'campushub_chat_token': 'isolated-product-test-token',
          });
          await showProduct(tester, scale: 2.0);
          await tester.scrollUntilVisible(
            find.text('You May Also Like'),
            260,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(find.byType(ProductCard), findsOneWidget);
          expect(
            find.byKey(const ValueKey('related-product-88')),
            findsOneWidget,
          );
          expect(find.byKey(const ValueKey('product-cart-88')), findsOneWidget);
          expect(find.text('Ana Cruz'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Shared ProductCard own-product behavior check.
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 158,
                    child: ProductCard(
                      product: ProductItem.fromJson(
                        productRow()
                          ..['id'] = 90
                          ..['name'] = 'Chocolate Ice Cream'
                          ..['seller_ref'] = 'mobile:7',
                      ),
                      viewerRef: 'mobile:7',
                      onOpen: () {},
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('product-own-90')), findsOneWidget);
          expect(find.byKey(const ValueKey('product-cart-90')), findsNothing);
          expect(tester.takeException(), isNull);

          // Tapping related ProductCard navigates to that product's details.
          await tester.pumpWidget(const SizedBox.shrink());
          await showProduct(tester);
          await tester.scrollUntilVisible(
            find.text('You May Also Like'),
            260,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('related-product-88')));
          await tester.pumpAndSettle();
          expect(find.text('Cheese Sticks'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          tester.view.reset();
        },
        () => MockClient((request) async {
          if (request.url.path.contains('/conversations')) {
            throw http.ClientException('Isolated presence');
          }
          if (request.method == 'POST') {
            return http.Response(
              jsonEncode({'allowed': true, 'message': 'ok'}),
              200,
            );
          }
          if (request.url.path.contains('/products/recommended/')) {
            return http.Response(
              jsonEncode({
                'products': [otherRow],
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'products': []}), 200);
        }),
      );
    },
  );

  testWidgets('verified cross-sell feed uses Frequently Bought Together', (
    tester,
  ) async {
    final row = productRow()
      ..['id'] = 88
      ..['name'] = 'Paired snack'
      ..['seller_ref'] = 'mobile:9';
    await http.runWithClient(
      () async {
        SharedPreferences.setMockInitialValues({
          'campushub_logged_user': jsonEncode({'id': 7, 'role': 'User'}),
          'campushub_chat_token': 'isolated-product-test-token',
        });
        await showProduct(tester);
        await tester.scrollUntilVisible(
          find.text('Frequently Bought Together'),
          260,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('You May Also Like'), findsNothing);
        expect(
          find.byKey(const ValueKey('related-product-88')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
      () => MockClient((request) async {
        if (request.url.path.contains('/conversations')) {
          throw http.ClientException('Isolated presence');
        }
        if (request.url.path.contains('/products/recommended/')) {
          return http.Response(
            jsonEncode({
              'mode': 'cross_sell',
              'products': [row],
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'products': []}), 200);
      }),
    );
  });

  testWidgets(
    'cart badge hides at 0, shows 3, caps 47 at 9+ at corner, and announces Cart, N items',
    (tester) async => withCatalog(() async {
      SharedPreferences.setMockInitialValues({
        'campushub_logged_user': jsonEncode({'id': 7, 'role': 'User'}),
        'campushub_chat_token': 'isolated-product-test-token',
      });
      await CartService.instance.clear();
      await showProduct(tester);

      // 0 items: badge hidden, Semantics includes count 0.
      expect(find.byKey(const ValueKey('product-cart-badge')), findsNothing);
      expect(find.byTooltip('Cart, 0 items'), findsOneWidget);

      // 3 items: badge shows '3'.
      await CartService.instance.addFromProduct(
        productId: 500,
        productName: 'Badge Test Item',
        imageUrl: '',
        category: 'Snacks',
        sellerName: 'Test Seller',
        sellerContact: '',
        sellerRef: 'mobile:9',
        pickupSpot: '',
        basePrice: 50,
        selection: const BuySelection(
          selections: [],
          summary: '',
          unitPrice: 50,
          quantity: 3,
          maxQuantity: 99,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Cart, 3 items'), findsOneWidget);
      final badge3 = find.byKey(const ValueKey('product-cart-badge'));
      expect(badge3, findsOneWidget);
      expect(
        find.descendant(of: badge3, matching: find.text('3')),
        findsOneWidget,
      );

      // 47 total items (+44): badge caps at '9+' at corner without overlapping cart icon.
      await CartService.instance.addFromProduct(
        productId: 501,
        productName: 'Badge Test Item 2',
        imageUrl: '',
        category: 'Snacks',
        sellerName: 'Test Seller',
        sellerContact: '',
        sellerRef: 'mobile:9',
        pickupSpot: '',
        basePrice: 50,
        selection: const BuySelection(
          selections: [],
          summary: '',
          unitPrice: 50,
          quantity: 44,
          maxQuantity: 99,
        ),
      );
      await tester.pumpAndSettle();
      final cartBtn = find.byTooltip('Cart, 47 items');
      expect(cartBtn, findsOneWidget);
      final cartSemantics = tester.getSemantics(cartBtn);
      expect(cartSemantics.tooltip, 'Cart, 47 items');
      expect(cartSemantics.label, 'Cart, 47 items');
      final badge47 = find.byKey(const ValueKey('product-cart-badge'));
      expect(badge47, findsOneWidget);
      expect(
        find.descendant(of: badge47, matching: find.text('9+')),
        findsOneWidget,
      );
      final iconRect = tester.getRect(
        find.descendant(
          of: cartBtn,
          matching: find.byIcon(LucideIcons.shoppingCart),
        ),
      );
      final badgeRect = tester.getRect(badge47);
      expect(badgeRect.right, greaterThan(iconRect.center.dx));
      expect(badgeRect.top, lessThan(iconRect.center.dy));

      await CartService.instance.clear();
      await tester.pumpWidget(const SizedBox.shrink());
    }),
  );
}
