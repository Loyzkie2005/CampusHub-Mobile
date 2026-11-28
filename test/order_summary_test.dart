import 'dart:convert';
import 'dart:ui' show Tristate;

import 'package:campushub/module_app/models/product_customization.dart';
import 'package:campushub/module_app/services/checkout_validation.dart';
import 'package:campushub/module_app/widgets/order_summary_widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('payment circles select once and keep locked choices unchanged', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final payments = <String>[];
    final fulfillment = <String>[];
    Future<void> pump({bool locked = false, bool delivery = true}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: OrderSummaryCard(
                items: const [],
                subtotal: 0,
                locked: locked,
                deliverySupported: delivery,
                onPaymentMethodChanged: payments.add,
                onFulfillmentChanged: (method, _) => fulfillment.add(method),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder circle(String method) => find.descendant(
      of: find.byKey(ValueKey('checkout-cash-$method')),
      matching: find.byType(Radio<String>),
    );

    await pump();
    expect(find.byIcon(LucideIcons.store), findsOneWidget);
    expect(find.byIcon(Icons.handshake_outlined), findsOneWidget);
    for (final method in ['pickup', 'delivery']) {
      final size = tester.getSize(circle(method));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }
    await tester.tapAt(tester.getCenter(circle('delivery')));
    await tester.pumpAndSettle();
    expect(payments, ['cash_on_delivery']);
    expect(fulfillment, ['seller_delivery']);
    expect(
      find.byKey(const ValueKey('checkout-delivery-destination')),
      findsOneWidget,
    );

    await tester.tapAt(tester.getCenter(circle('pickup')));
    await tester.pumpAndSettle();
    expect(payments, ['cash_on_delivery', 'cash_on_pickup']);
    expect(fulfillment, ['seller_delivery', 'pickup']);
    expect(
      find.byKey(const ValueKey('checkout-delivery-destination')),
      findsNothing,
    );

    await tester.tap(find.byIcon(Icons.handshake_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cash on pickup'));
    await tester.pumpAndSettle();
    expect(payments, [
      'cash_on_delivery',
      'cash_on_pickup',
      'cash_on_delivery',
      'cash_on_pickup',
    ]);

    await pump(locked: true);
    await tester.tapAt(tester.getCenter(circle('delivery')));
    await tester.pumpAndSettle();
    expect(payments, hasLength(4));

    await pump(delivery: false);
    await tester.tapAt(tester.getCenter(circle('delivery')));
    await tester.pumpAndSettle();
    expect(payments, hasLength(4));
    expect(
      find.byKey(const ValueKey('checkout-delivery-destination')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('order summary shows item details and accepts a seller message', (
    tester,
  ) async {
    final messageController = TextEditingController();
    addTearDown(messageController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: OrderSummaryCard(
              items: const [
                OrderSummaryLineItem(
                  productName: 'Hotdog',
                  sellerName: 'Campus Store',
                  imageUrl: '',
                  quantity: 1,
                  unitPrice: 65,
                  selections: [
                    SelectedCustomization(
                      group: 'Size',
                      option: 'Medium',
                      extraPrice: 25,
                    ),
                  ],
                ),
              ],
              subtotal: 65,
              sellerMessageController: messageController,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Hotdog'), findsOneWidget);
    expect(find.text('Size: Medium (+\u20b125.00)'), findsOneWidget);
    expect(find.text('x1'), findsNothing);
    expect(find.text('Pickup or meet-up'), findsOneWidget);
    expect(find.text('Cash on pickup'), findsOneWidget);
    expect(find.text('Campus meet-up'), findsOneWidget);
    expect(find.byKey(const ValueKey('checkout-cash-pickup')), findsOneWidget);
    expect(find.text('Order Summary'), findsNothing);
    expect(find.text('Delivery Fee'), findsNothing);
    expect(find.text('Platform Fee'), findsNothing);
    expect(find.text('Add note'), findsOneWidget);

    final msgRect = tester.getRect(find.text('Add note'));
    final payRect = tester.getRect(find.text('Pickup or meet-up'));
    final orderSummaryRect = tester.getRect(find.text('Total').last);
    final subtotalRect = tester.getRect(
      find.textContaining('Subtotal (').first,
    );

    expect(payRect.top, greaterThan(msgRect.bottom));
    expect(orderSummaryRect.top, greaterThan(payRect.bottom));
    expect(subtotalRect.top, lessThan(orderSummaryRect.top));

    await tester.tap(find.text('Add note'));
    await tester.pumpAndSettle();

    expect(
      find.text('Leave an optional message for the seller.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), 'No ketchup, please.');
    expect(messageController.text, 'No ketchup, please.');
  });

  testWidgets('quantity controller responds to plus and minus taps', (
    tester,
  ) async {
    var changedQty = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OrderSummaryCard(
            items: const [
              OrderSummaryLineItem(
                productName: 'Hotdog',
                imageUrl: '',
                quantity: 2,
                unitPrice: 65,
                selections: [],
              ),
            ],
            subtotal: 130,
            onQuantityChanged: (_, qty) => changedQty = qty,
          ),
        ),
      ),
    );

    expect(find.text('x2'), findsNothing);
    expect(find.byIcon(LucideIcons.minus), findsOneWidget);
    expect(find.byIcon(LucideIcons.plus), findsOneWidget);

    await tester.tap(find.byIcon(LucideIcons.plus));
    await tester.pump();
    expect(changedQty, 3);

    await tester.tap(find.byIcon(LucideIcons.minus));
    await tester.pump();
    expect(changedQty, 1);
  });

  testWidgets(
    'seller delivery selection sends method and actual destination separately from payment',
    (tester) async {
      String? selected;
      String? destination;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: OrderSummaryCard(
                items: const [
                  OrderSummaryLineItem(
                    productName: 'Hotdog',
                    imageUrl: '',
                    quantity: 1,
                    unitPrice: 65,
                    selections: [],
                  ),
                ],
                subtotal: 65,
                deliverySupported: true,
                onFulfillmentChanged: (method, address) {
                  selected = method;
                  destination = address;
                },
              ),
            ),
          ),
        ),
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey('checkout-cash-delivery')),
      );
      await tester.tap(find.byKey(const ValueKey('checkout-cash-delivery')));
      await tester.pumpAndSettle();
      expect(selected, 'seller_delivery');
      await tester.enterText(
        find.byKey(const ValueKey('checkout-delivery-destination')),
        'Actual test destination',
      );
      expect(destination, 'Actual test destination');
      expect(find.text('Campus meet-up'), findsOneWidget);
      expect(
        find.text(
          'The seller brings it to you on campus. Pay cash on hand-over.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'summary card and place-order bar make no-online-payment explicit for pickup and meet-up',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var method = 'pickup';
      Future<void> pump({
        double width = 390,
        double scale = 1,
        String? errorMessage,
        bool isLoading = false,
      }) async {
        tester.view.physicalSize = Size(width, 844);
        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) => MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: OrderSummaryCard(
                    items: const [
                      OrderSummaryLineItem(
                        productName: 'Pizza',
                        imageUrl: '',
                        quantity: 1,
                        unitPrice: 250,
                        selections: [],
                      ),
                    ],
                    subtotal: 250,
                    deliverySupported: true,
                    onFulfillmentChanged: (next, _) =>
                        setState(() => method = next),
                  ),
                ),
                bottomNavigationBar: CheckoutPlaceOrderBar(
                  subtotal: 250,
                  fulfillmentMethod: method,
                  isLoading: isLoading,
                  errorMessage: errorMessage,
                  onPressed: () {},
                ),
              ),
            ),
          ),
        );
        if (isLoading) {
          await tester.pump();
        } else {
          await tester.pumpAndSettle();
        }
      }

      await pump();
      expect(find.text('Pay in cash either way.'), findsNothing);
      expect(find.text('Pay in cash when you pick it up'), findsOneWidget);
      expect(find.byKey(const ValueKey('order-summary-title')), findsOneWidget);
      expect(find.text('Order summary'), findsOneWidget);
      expect(find.text('Pickup fee'), findsNothing);
      expect(find.text('Free'), findsNothing);
      expect(find.byType(Divider), findsWidgets);
      expect(find.text('Total'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('order-summary-payment')),
        findsNothing,
      );
      expect(find.text('Cash at pickup'), findsNothing);
      expect(
        find.byKey(const ValueKey('checkout-no-online-payment')),
        findsNothing,
      );
      expect(find.byIcon(LucideIcons.info), findsNothing);
      expect(find.textContaining('No online payment'), findsNothing);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('checkout-bar-payment')))
            .data,
        'Total · Cash',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('checkout-bar-total')))
            .data,
        '\u20b1250.00',
      );
      final buttonRect = tester.getRect(
        find.widgetWithText(ElevatedButton, 'Place Order'),
      );
      expect(buttonRect.width, closeTo(358, .5));

      // Switch to Campus meet-up.
      await tester.ensureVisible(
        find.byKey(const ValueKey('checkout-cash-delivery')),
      );
      await tester.tap(find.byKey(const ValueKey('checkout-cash-delivery')));
      await tester.pumpAndSettle();
      expect(find.text('Meet-up fee'), findsNothing);
      expect(find.text('Cash on hand-over'), findsNothing);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('checkout-bar-payment')))
            .data,
        'Total · Cash',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('checkout-bar-total')))
            .data,
        '\u20b1250.00',
      );

      // Error message sits above the bar and loading disables Place Order.
      await pump(errorMessage: 'Stock changed.');
      final errFinder = find.byKey(const ValueKey('checkout-submit-error'));
      expect(errFinder, findsOneWidget);
      expect(find.text('Stock changed.'), findsOneWidget);
      expect(
        tester.getRect(errFinder).bottom,
        lessThanOrEqualTo(
          tester
              .getRect(find.byKey(const ValueKey('checkout-bar-payment')))
              .top,
        ),
      );

      await pump(isLoading: true);
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Small 320px phone + 2.0x text scale renders with zero overflow.
      await pump(width: 320, scale: 2.0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Cash on pickup shows pickup spot pill for single seller, multi seller, and missing spot',
    (tester) async {
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Future<void> pumpSummary(
        List<OrderSummaryLineItem> items, {
        double scale = 1,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: OrderSummaryCard(items: items, subtotal: 100),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      const itemOne = OrderSummaryLineItem(
        productName: 'Pizza',
        sellerName: 'Ana Cruz',
        sellerRef: 'mobile:1',
        pickupSpot: 'IT Building 104',
        imageUrl: '',
        quantity: 1,
        unitPrice: 100,
        selections: [],
      );

      // 1. Single seller with spot shows pin pill 'IT Building 104'.
      await pumpSummary(const [itemOne]);
      expect(find.text('Pay in cash when you pick it up'), findsOneWidget);
      final chipFinder = find.byKey(const ValueKey('checkout-pickup-spot'));
      expect(chipFinder, findsOneWidget);
      expect(
        find.descendant(of: chipFinder, matching: find.text('IT Building 104')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: chipFinder,
          matching: find.byIcon(LucideIcons.mapPin),
        ),
        findsOneWidget,
      );

      // 2. Two sellers shows '2 pickup spots'.
      await pumpSummary(const [
        itemOne,
        OrderSummaryLineItem(
          productName: 'Ice Cream',
          sellerName: 'Ben Santos',
          sellerRef: 'mobile:2',
          pickupSpot: 'Canteen',
          imageUrl: '',
          quantity: 1,
          unitPrice: 20,
          selections: [],
        ),
      ]);
      expect(
        find.descendant(of: chipFinder, matching: find.text('2 pickup spots')),
        findsOneWidget,
      );

      // 3. No spot shows 'Spot to be confirmed'.
      await pumpSummary(const [
        OrderSummaryLineItem(
          productName: 'Pizza',
          sellerName: 'Ana Cruz',
          pickupSpot: '',
          imageUrl: '',
          quantity: 1,
          unitPrice: 100,
          selections: [],
        ),
      ]);
      expect(
        find.descendant(
          of: chipFinder,
          matching: find.text('Spot to be confirmed'),
        ),
        findsOneWidget,
      );

      // 4. Long spot at 320px + large text wraps without overflow.
      await pumpSummary(const [
        OrderSummaryLineItem(
          productName: 'Pizza',
          sellerName: 'Ana Cruz',
          pickupSpot:
              'Academic Innovations Building Third Floor Wing B Room 304',
          imageUrl: '',
          quantity: 1,
          unitPrice: 100,
          selections: [],
        ),
      ], scale: 2.0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'buyer row removes heading, formats PH phones cleanly, and preserves unknown formats without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Future<void> pumpBuyer({
        required String contact,
        String fullName = 'Lester Bulay',
        String studentId = '2024305678',
        double scale = 1,
      }) async {
        SharedPreferences.setMockInitialValues({
          'campushub_logged_user': jsonEncode({
            'id': 1,
            'full_name': fullName,
            'student_id': studentId,
            'contact_number': contact,
            'user_type': 'student',
          }),
        });
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: CheckoutBuyerDetails(
                key: ValueKey('$contact-$fullName-$studentId-$scale'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      // Standard mobile '09817149553' -> 'ID 2024305678 · (+63 981 714 9553)'
      await pumpBuyer(contact: '09817149553');
      expect(find.text('Your details'), findsNothing);
      expect(find.byIcon(LucideIcons.user), findsOneWidget);
      expect(find.text('Lester Bulay'), findsOneWidget);
      expect(find.text('ID 2024305678 · (+63 981 714 9553)'), findsOneWidget);

      // '09171234567' -> '(+63 917 123 4567)'
      await pumpBuyer(contact: '09171234567', studentId: '');
      expect(find.text('(+63 917 123 4567)'), findsOneWidget);

      // '+639171234567' -> '(+63 917 123 4567)'
      await pumpBuyer(contact: '+639171234567', studentId: '');
      expect(find.text('(+63 917 123 4567)'), findsOneWidget);

      // Unknown format stays as entered in parentheses, even at 320px + 2.0x scale.
      await pumpBuyer(contact: '+1-555-0199', scale: 2.0);
      expect(find.text('ID 2024305678 · (+1-555-0199)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'meet-up fields use product-form labels, navy focus, red error border, navy selection, and 200-char counter',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final formKey = GlobalKey<FormState>();

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            textSelectionTheme: const TextSelectionThemeData(
              cursorColor: Color(0xFFFCB315),
              selectionHandleColor: Color(0xFFFCB315),
            ),
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: const OrderSummaryCard(
                  items: [
                    OrderSummaryLineItem(
                      productName: 'Pizza',
                      imageUrl: '',
                      quantity: 1,
                      unitPrice: 250,
                      selections: [],
                    ),
                  ],
                  subtotal: 250,
                  deliverySupported: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('checkout-cash-delivery')),
      );
      await tester.tap(find.byKey(const ValueKey('checkout-cash-delivery')));
      await tester.pumpAndSettle();

      final spotFieldFinder = find.byKey(
        const ValueKey('checkout-delivery-destination'),
      );
      final msgFieldFinder = find.byKey(
        const ValueKey('checkout-meetup-message'),
      );
      expect(spotFieldFinder, findsOneWidget);
      expect(msgFieldFinder, findsOneWidget);

      // Labels sit above fields; counter 0/200 sits below the message field.
      final spotLabel = find.text('Meet-up spot *', findRichText: true);
      expect(spotLabel, findsOneWidget);
      expect(
        tester.getRect(spotLabel).bottom,
        lessThanOrEqualTo(tester.getRect(spotFieldFinder).top),
      );
      final msgLabel = find.text(
        'Message to seller (optional)',
        findRichText: true,
      );
      expect(msgLabel, findsOneWidget);
      expect(
        tester.getRect(msgLabel).bottom,
        lessThanOrEqualTo(tester.getRect(msgFieldFinder).top),
      );
      final msgCounter0 = find.byKey(const ValueKey('checkout-meetup-counter'));
      expect(msgCounter0, findsOneWidget);
      expect(tester.widget<Text>(msgCounter0).data, '0/200');
      expect(
        tester.getRect(msgCounter0).top,
        greaterThanOrEqualTo(tester.getRect(msgFieldFinder).bottom),
      );

      // Check placeholders, border styling & navy cursor/selection handle override.
      final spotInput = tester.widget<TextField>(
        find.descendant(of: spotFieldFinder, matching: find.byType(TextField)),
      );
      final msgInput = tester.widget<TextField>(
        find.descendant(of: msgFieldFinder, matching: find.byType(TextField)),
      );
      final dec = spotInput.decoration!;
      expect(dec.labelText, isNull);
      expect(dec.hintText, 'e.g. MSC -01');
      expect(msgInput.decoration!.hintText, 'Anything to ask the seller?');
      final enabled = dec.enabledBorder! as OutlineInputBorder;
      final focused = dec.focusedBorder! as OutlineInputBorder;
      final error = dec.errorBorder! as OutlineInputBorder;
      expect(enabled.borderSide.color, const Color(0xFFE8EAF0));
      expect(enabled.borderRadius, BorderRadius.circular(12));
      expect(focused.borderSide.color, OrderSummaryConstants.navy);
      expect(focused.borderSide.width, 1.8);
      expect(focused.borderRadius, BorderRadius.circular(12));
      expect(error.borderSide.color, const Color(0xFFB42318));
      expect(spotInput.cursorColor, OrderSummaryConstants.navy);

      final themeInSubtree = Theme.of(tester.element(spotFieldFinder));
      expect(
        themeInSubtree.textSelectionTheme.cursorColor,
        const Color(0xFF1A1851),
      );
      expect(
        themeInSubtree.textSelectionTheme.selectionHandleColor,
        const Color(0xFF1A1851),
      );

      // Empty/invalid spot shows 'Enter a meet-up spot'; valid entry clears it.
      expect(formKey.currentState!.validate(), isFalse);
      await tester.pumpAndSettle();
      expect(find.text('Enter a meet-up spot'), findsOneWidget);

      await tester.enterText(spotFieldFinder, 'Library entrance');
      await tester.pumpAndSettle();
      expect(find.text('Enter a meet-up spot'), findsNothing);

      // Message counter updates to 12/200 and enforces 200-char limit.
      await tester.enterText(msgFieldFinder, 'Free at 3 PM');
      await tester.pumpAndSettle();
      expect(find.text('12/200'), findsOneWidget);

      await tester.enterText(msgFieldFinder, 'a' * 220);
      await tester.pumpAndSettle();
      expect(find.text('200/200'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'round quantity buttons reflect 1, max limit, locked state, semantics, and 36px tap area',
    (tester) async {
      Color borderColorFor(IconData icon) {
        final box = tester.widget<AnimatedContainer>(
          find
              .ancestor(
                of: find.byIcon(icon),
                matching: find.byType(AnimatedContainer),
              )
              .first,
        );
        return ((box.decoration! as BoxDecoration).border! as Border).top.color;
      }

      var qty = 1;
      int? maxQty;
      var locked = false;

      Future<void> pumpStepper() async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => OrderSummaryCard(
                  items: [
                    OrderSummaryLineItem(
                      productName: 'Pizza',
                      imageUrl: '',
                      quantity: qty,
                      maxQuantity: maxQty,
                      unitPrice: 100,
                      selections: const [],
                    ),
                  ],
                  subtotal: qty * 100,
                  onQuantityChanged: locked
                      ? null
                      : (_, next) => setState(() => qty = next),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      // 1. Quantity 1: minus faded (25% navy), plus navy; tap plus -> 2, both navy.
      await pumpStepper();
      expect(
        find.byKey(const ValueKey('checkout-qty-stepper')),
        findsOneWidget,
      );
      expect(
        borderColorFor(LucideIcons.minus),
        OrderSummaryConstants.navy.withValues(alpha: .25),
      );
      expect(borderColorFor(LucideIcons.plus), OrderSummaryConstants.navy);

      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();
      expect(qty, 2);
      expect(borderColorFor(LucideIcons.minus), OrderSummaryConstants.navy);
      expect(borderColorFor(LucideIcons.plus), OrderSummaryConstants.navy);

      // Semantics and 36px tap area checks.
      expect(find.bySemanticsLabel('Decrease quantity'), findsOneWidget);
      expect(find.bySemanticsLabel('Quantity 2'), findsOneWidget);
      expect(find.bySemanticsLabel('Increase quantity'), findsOneWidget);
      for (final icon in [LucideIcons.minus, LucideIcons.plus]) {
        final button = find.ancestor(
          of: find.byIcon(icon),
          matching: find.byType(CheckoutRoundQtyButton),
        );
        expect(tester.getSize(button), const Size(36, 36));
      }

      // 2. Stock limit (e.g. 30): plus faded, amber 'Max 30' below, minus works.
      qty = 30;
      maxQty = 30;
      await pumpStepper();
      expect(
        borderColorFor(LucideIcons.plus),
        OrderSummaryConstants.navy.withValues(alpha: .25),
      );
      expect(borderColorFor(LucideIcons.minus), OrderSummaryConstants.navy);
      final maxTextFinder = find.text('Max 30');
      expect(maxTextFinder, findsOneWidget);
      final maxText = tester.widget<Text>(maxTextFinder);
      expect(maxText.style?.color, const Color(0xFF854F0B));
      expect(maxText.style?.fontSize, 11);
      expect(maxText.style?.fontWeight, FontWeight.w600);
      expect(
        tester.getRect(maxTextFinder).top,
        greaterThanOrEqualTo(
          tester
              .getRect(find.byKey(const ValueKey('checkout-qty-stepper')))
              .bottom,
        ),
      );

      await tester.tap(find.byIcon(LucideIcons.minus));
      await tester.pumpAndSettle();
      expect(qty, 29);

      // 3. Locked checkout (onQuantityChanged == null): both faded, taps ignored.
      locked = true;
      await pumpStepper();
      expect(
        borderColorFor(LucideIcons.minus),
        OrderSummaryConstants.navy.withValues(alpha: .25),
      );
      expect(
        borderColorFor(LucideIcons.plus),
        OrderSummaryConstants.navy.withValues(alpha: .25),
      );
      await tester.tap(find.byIcon(LucideIcons.minus));
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();
      expect(qty, 29);

      // 4. Hover and click highlight turn the enabled circle navy, then reset.
      locked = false;
      qty = 2;
      maxQty = 5;
      await pumpStepper();

      final plusFinder = find.byIcon(LucideIcons.plus);
      BoxDecoration circleDecoration(IconData icon) {
        final box = tester.widget<AnimatedContainer>(
          find
              .ancestor(
                of: find.byIcon(icon),
                matching: find.byType(AnimatedContainer),
              )
              .first,
        );
        return box.decoration! as BoxDecoration;
      }

      expect(circleDecoration(LucideIcons.plus).color, Colors.white);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump();
      await mouse.moveTo(tester.getCenter(plusFinder));
      await tester.pumpAndSettle();
      expect(
        circleDecoration(LucideIcons.plus).color,
        Color.alphaBlend(
          OrderSummaryConstants.navy.withValues(alpha: .10),
          Colors.white,
        ),
      );

      final tap = await tester.startGesture(tester.getCenter(plusFinder));
      await tester.pump(const Duration(milliseconds: 150));
      expect(circleDecoration(LucideIcons.plus).color, OrderSummaryConstants.navy);
      expect(tester.widget<Icon>(plusFinder).color, Colors.white);

      await tap.up();
      await tester.pumpAndSettle();
      expect(qty, 3);
      await mouse.moveTo(const Offset(-10, -10));
      await mouse.removePointer();
      await tester.pumpAndSettle();
      expect(circleDecoration(LucideIcons.plus).color, Colors.white);
    },
  );

  testWidgets(
    'Subtotal row toggles itemized list, updates semantics, respects reduce-motion, and avoids 320px overflow',
    (tester) async {
      final items = [
        OrderSummaryLineItem(
          productName: 'Chocolate Ice Cream',
          imageUrl: '',
          quantity: 1,
          unitPrice: 20,
          selections: const [],
        ),
        OrderSummaryLineItem(
          productName: 'Pizza',
          imageUrl: '',
          quantity: 1,
          unitPrice: 250,
          selections: [
            SelectedCustomization(group: 'Size', option: 'Large', extraPrice: 0),
          ],
        ),
      ];

      Future<void> pumpSummary({
        Size size = const Size(390, 844),
        bool disableAnimations = false,
        double textScale = 1.0,
      }) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                disableAnimations: disableAnimations,
                textScaler: TextScaler.linear(textScale),
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: OrderSummaryCard(items: items, subtotal: 270),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      final handle = tester.ensureSemantics();
      try {
        await pumpSummary();

        final toggle = find.byKey(const ValueKey('summary-items-toggle'));
        expect(toggle, findsOneWidget);
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('order-summary-heading')))
              .data,
          'Subtotal (2 items)',
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey('order-summary-subtotal-price')),
              )
              .data,
          '\u20b1270.00',
        );
        expect(find.byKey(const ValueKey('summary-item-list')), findsNothing);
        expect(find.text('Total'), findsOneWidget);
        expect(find.text('\u20b1270.00'), findsNWidgets(2));
        expect(
          find.byKey(const ValueKey('order-summary-payment')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('checkout-no-online-payment')),
          findsNothing,
        );
        expect(find.byIcon(LucideIcons.info), findsNothing);
        expect(find.textContaining('No online payment'), findsNothing);

        AnimatedRotation chevronRotation() => tester.widget<AnimatedRotation>(
          find
              .descendant(of: toggle, matching: find.byType(AnimatedRotation))
              .first,
        );
        expect(chevronRotation().turns, 0);
        expect(chevronRotation().duration, const Duration(milliseconds: 200));

        final collapsedNode = tester.getSemantics(toggle);
        expect(collapsedNode.flagsCollection.isButton, isTrue);
        expect(collapsedNode.flagsCollection.isExpanded, Tristate.isFalse);
        expect(
          collapsedNode.label,
          'Subtotal, 2 items, \u20b1270.00. Show items',
        );

        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();

        expect(chevronRotation().turns, 0.25);
        final list = find.byKey(const ValueKey('summary-item-list'));
        expect(list, findsOneWidget);
        expect(
          find.descendant(
            of: list,
            matching: find.text('Chocolate Ice Cream \u00d7 1', findRichText: true),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: list, matching: find.text('\u20b120.00')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: list,
            matching: find.text('Pizza \u00d7 1', findRichText: true),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: list, matching: find.text('\u20b1250.00')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: list, matching: find.text('Size: Large')),
          findsOneWidget,
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey('order-summary-subtotal-price')),
              )
              .data,
          '\u20b1270.00',
        );

        final expandedNode = tester.getSemantics(toggle);
        expect(expandedNode.flagsCollection.isExpanded, Tristate.isTrue);
        expect(
          expandedNode.label,
          'Subtotal, 2 items, \u20b1270.00. Hide items',
        );

        // Tap again to collapse.
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(chevronRotation().turns, 0);
        expect(find.byKey(const ValueKey('summary-item-list')), findsNothing);
      } finally {
        handle.dispose();
      }

      // Reduce motion uses Duration.zero for chevron rotation and AnimatedSize.
      await pumpSummary(disableAnimations: true);
      final toggleZero = find.byKey(const ValueKey('summary-items-toggle'));
      final rotZero = tester.widget<AnimatedRotation>(
        find
            .descendant(of: toggleZero, matching: find.byType(AnimatedRotation))
            .first,
      );
      final sizeZero = tester.widget<AnimatedSize>(find.byType(AnimatedSize).first);
      expect(rotZero.duration, Duration.zero);
      expect(sizeZero.duration, Duration.zero);

      // 320px width + 2.0x text scale expands without overflow.
      await pumpSummary(size: const Size(320, 720), textScale: 2.0);
      await tester.ensureVisible(toggleZero);
      await tester.tap(toggleZero);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'silent validation fades Totals, disables Place Order, announces liveRegion, and shows error box with Retry',
    (tester) async {
      final validation = CheckoutValidation()..loading = true;
      var retried = 0;

      Future<void> pumpCheck({required double subtotal}) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: OrderSummaryCard(
                  items: [
                    OrderSummaryLineItem(
                      productName: 'Pizza',
                      imageUrl: '',
                      quantity: 1,
                      unitPrice: subtotal,
                      selections: const [],
                    ),
                  ],
                  subtotal: subtotal,
                  validation: validation,
                  onRetryValidation: () => retried += 1,
                ),
              ),
              bottomNavigationBar: CheckoutPlaceOrderBar(
                subtotal: subtotal,
                isLoading: false,
                checking: validation.loading,
                onPressed: validation.ready ? () {} : null,
              ),
            ),
          ),
        );
        await tester.pump();
      }

      // 1. Loading: no "Checking..." banner, no layout jump, Totals fade to 0.45, Place Order disabled.
      await pumpCheck(subtotal: 250);
      expect(find.text('Checking current stock and total…'), findsNothing);
      expect(find.byKey(const ValueKey('checkout-validation-error')), findsNothing);

      final barTotalFinder = find.byKey(const ValueKey('checkout-bar-total'));
      final barFadeFinder = find
          .ancestor(of: barTotalFinder, matching: find.byType(AnimatedOpacity))
          .first;
      final barFade = tester.widget<AnimatedOpacity>(barFadeFinder);
      expect(barFade.opacity, 0.45);
      expect(barFade.duration, const Duration(milliseconds: 150));

      final summaryFadeFinder = find
          .descendant(
            of: find.byType(OrderSummaryCard),
            matching: find.byType(AnimatedOpacity),
          )
          .first;
      final summaryFade = tester.widget<AnimatedOpacity>(summaryFadeFinder);
      expect(summaryFade.opacity, 0.45);
      expect(
        tester
            .widget<Semantics>(
              find
                  .ancestor(of: barFadeFinder, matching: find.byType(Semantics))
                  .first,
            )
            .properties
            .liveRegion,
        isTrue,
      );
      expect(
        tester
            .widget<Semantics>(
              find
                  .ancestor(
                    of: summaryFadeFinder,
                    matching: find.byType(Semantics),
                  )
                  .first,
            )
            .properties
            .liveRegion,
        isTrue,
      );
      expect(
        tester
            .widget<ElevatedButton>(
              find.widgetWithText(ElevatedButton, 'Place Order'),
            )
            .onPressed,
        isNull,
      );

      // 2. Ready: Totals return to opacity 1.0 and Place Order enables.
      validation
        ..loading = false
        ..quotes = [
          {'subtotal': '500.00', 'delivery_supported': true},
        ];
      await pumpCheck(subtotal: 500);
      await tester.pump(const Duration(milliseconds: 200));

      final barFadeReady = tester.widget<AnimatedOpacity>(
        find.ancestor(of: barTotalFinder, matching: find.byType(AnimatedOpacity)).first,
      );
      final summaryFadeReady = tester.widget<AnimatedOpacity>(
        find
            .descendant(
              of: find.byType(OrderSummaryCard),
              matching: find.byType(AnimatedOpacity),
            )
            .first,
      );
      expect(barFadeReady.opacity, 1);
      expect(summaryFadeReady.opacity, 1);
      expect(
        tester
            .widget<ElevatedButton>(
              find.widgetWithText(ElevatedButton, 'Place Order'),
            )
            .onPressed,
        isNotNull,
      );

      // 3. Error: red error box with alertCircle + Retry triggers onRetryValidation.
      validation
        ..loading = false
        ..quotes = []
        ..error = 'Only 1 item left in stock.';
      await pumpCheck(subtotal: 500);

      final errBox = find.byKey(const ValueKey('checkout-validation-error'));
      expect(errBox, findsOneWidget);
      expect(
        (tester.widget<Container>(errBox).decoration! as BoxDecoration).color,
        const Color(0xFFFEF3F2),
      );
      expect(
        find.descendant(of: errBox, matching: find.byIcon(LucideIcons.alertCircle)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: errBox, matching: find.text('Only 1 item left in stock.')),
        findsOneWidget,
      );
      expect(find.text('Retry checkout check'), findsNothing);
      final retryBtn = find.descendant(of: errBox, matching: find.text('Retry'));
      expect(retryBtn, findsOneWidget);
      await tester.ensureVisible(retryBtn);
      await tester.tap(retryBtn);
      await tester.pump();
      expect(retried, 1);
    },
  );
}
