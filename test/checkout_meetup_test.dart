import 'dart:convert';

import 'package:campushub/module_app/models/cart_item.dart';
import 'package:campushub/module_app/models/product_customization.dart';
import 'package:campushub/module_app/screens/cart_screen.dart';
import 'package:campushub/module_app/screens/checkout_screen.dart';
import 'package:campushub/module_app/services/cart_service.dart';
import 'package:campushub/module_app/services/meetup_message_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const selection = BuySelection(
  quantity: 1,
  selections: [],
  summary: '',
  unitPrice: 25,
);

http.Response reply(http.Request request, {bool omitSellerRef = false}) {
  if (request.url.path.endsWith('/api/orders/checkout/')) {
    final items = (jsonDecode(request.body)['items'] as List).cast<Map>();
    return http.Response(
      jsonEncode({
        'checkout_id': 7,
        'orders': [
          for (final item in items)
            {
              'id': item['product_id'] + 1000,
              'seller_ref': item['product_id'] == 1 ? 'mobile:11' : 'admin:22',
              'seller_name': item['product_id'] == 1
                  ? 'Seller One'
                  : 'Seller Two',
              'payment_status': 'unpaid',
              'total_price': '25.00',
            },
        ],
      }),
      201,
    );
  }
  if (request.url.path.endsWith('/quote/')) {
    final rows = (jsonDecode(request.body)['items'] as List).cast<Map>();
    return http.Response(
      jsonEncode({
        'items': [
          for (final row in rows)
            {
              'product_id': row['product_id'],
              'quantity': row['quantity'],
              'available': 10,
              'unit_price': '25.00',
              'subtotal': '25.00',
              'total': '25.00',
              'delivery_fee': '0.00',
              'delivery_supported': true,
            },
        ],
      }),
      200,
    );
  }
  if (request.url.path.endsWith('/api/orders/')) {
    final row = jsonDecode(request.body) as Map;
    final id = row['product_id'] as int;
    return http.Response(
      jsonEncode({
        'order': {
          'id': id + 1000,
          if (!omitSellerRef) 'seller_ref': id == 1 ? 'mobile:11' : 'admin:22',
          'seller_name': id == 1 ? 'Seller One' : 'Seller Two',
          'payment_status': 'unpaid',
          'total_price': '25.00',
        },
      }),
      201,
    );
  }
  final interaction = jsonDecode(request.body) as Map;
  return http.Response(
    jsonEncode({'allowed': true, 'product_id': interaction['product_id']}),
    200,
  );
}

Future<void> seedShirtChoices() async {
  for (final size in ['', 'Large']) {
    await CartService.instance.restoreItem(
      CartItem.fromJson({
        'product_id': 1,
        'product_name': 'CITC Org Shirt',
        'seller_name': 'Seller One',
        'quantity': 1,
        'unit_price': '25.00',
        'options_checked': true,
        'selections': [
          if (size.isNotEmpty) {'group': 'Size', 'option': size},
        ],
      }),
    );
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'campushub_chat_token': 'isolated-token',
      'campushub_logged_user': jsonEncode({
        'id': 1,
        'full_name': 'Test Buyer',
        'user_type': 'student',
        'contact_number': '09123456789',
      }),
    });
    await CartService.instance.clear();
    MeetupMessageService.testSender = null;
  });
  tearDown(() => MeetupMessageService.testSender = null);

  test('legacy cart JSON loads with no seller ref or pickup spot', () {
    final items = CartItem.decodeList(
      jsonEncode([
        {
          'product_id': 1,
          'product_name': 'Old Product',
          'seller_name': 'Seller One',
          'quantity': 1,
          'unit_price': '25.00',
        },
      ]),
    );
    expect(items.single.sellerRef, isNull);
    expect(items.single.pickupSpot, '');
    expect(
      CartItem.decodeList(CartItem.encodeList(items)).single.pickupSpot,
      '',
    );
  });

  test('chat formatter includes order, item, spot, and optional message', () {
    expect(
      formatMeetupMessage(
        orderId: 7,
        firstItemName: 'CITC Org Shirt',
        spot: 'CITC Building, Room 301',
        note: "I'm free after 2 PM.",
      ),
      "Meet-up for order #7 · CITC Org Shirt\nSpot: CITC Building, Room 301\nI'm free after 2 PM.",
    );
  });

  testWidgets('two-seller cart checkout sends two order-ref chat messages', (
    tester,
  ) async {
    final sent = <String>[];
    final checkoutRequests = <http.Request>[];
    MeetupMessageService.testSender =
        ({
          required sellerRef,
          required sellerName,
          required orderId,
          required firstItemName,
          required spot,
          String note = '',
        }) async {
          sent.add(
            '$sellerRef:${formatMeetupMessage(orderId: orderId, firstItemName: firstItemName, spot: spot, note: note)}',
          );
          return true;
        };
    await http.runWithClient(
      () async {
        await CartService.instance.addFromProduct(
          productId: 1,
          productName: 'CITC Org Shirt',
          imageUrl: '',
          category: 'Clothing',
          sellerName: 'Seller One',
          sellerContact: '',
          sellerRef: 'mobile:11',
          pickupSpot: 'CITC Lobby',
          basePrice: 25,
          selection: selection,
        );
        await CartService.instance.addFromProduct(
          productId: 2,
          productName: 'Notebook',
          imageUrl: '',
          category: 'School Supplies',
          sellerName: 'Seller Two',
          sellerContact: '',
          sellerRef: 'admin:22',
          pickupSpot: 'Library Lobby',
          basePrice: 25,
          selection: selection,
        );
        await tester.pumpWidget(const MaterialApp(home: CartScreen()));
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('Select CITC Org Shirt'));
        await tester.ensureVisible(find.bySemanticsLabel('Select Notebook'));
        await tester.tap(find.bySemanticsLabel('Select Notebook'));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Checkout All'));
        await tester.pumpAndSettle();
        final delivery = find.byKey(const ValueKey('checkout-cash-delivery'));
        await tester.ensureVisible(delivery);
        await tester.pumpAndSettle();
        await tester.tap(delivery);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('checkout-delivery-destination')),
          'CITC Building, Room 301',
        );
        await tester.enterText(
          find.byKey(const ValueKey('checkout-meetup-message')),
          "I'm free after 2 PM.",
        );
        await tester.pump();
        await tester.ensureVisible(find.text('Place Order'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Place Order'));
        await tester.pumpAndSettle();
        expect(checkoutRequests, hasLength(1));
        final request = checkoutRequests.single;
        final items = (jsonDecode(request.body)['items'] as List).cast<Map>();
        expect(
          items.map((item) => item['product_id']),
          unorderedEquals([1, 2]),
        );
        expect(
          items.every(
            (item) => item['delivery_destination'] == 'CITC Building, Room 301',
          ),
          isTrue,
        );
        expect(
          request.headers.entries.any(
            (entry) =>
                entry.key.toLowerCase() == 'idempotency-key' &&
                entry.value.isNotEmpty,
          ),
          isTrue,
        );
        expect(sent, hasLength(2));
        expect(
          sent.any(
            (s) => s.startsWith(
              'mobile:11:Meet-up for order #1001 · CITC Org Shirt',
            ),
          ),
          isTrue,
        );
        expect(
          sent.any(
            (s) => s.startsWith('admin:22:Meet-up for order #1002 · Notebook'),
          ),
          isTrue,
        );
        expect(
          sent.every(
            (s) => s.contains(
              "\nSpot: CITC Building, Room 301\nI'm free after 2 PM.",
            ),
          ),
          isTrue,
        );
        expect(find.text('Orders placed'), findsOneWidget);
        // The result page is still open. Both lines must already be gone.
        expect(CartService.instance.items, isEmpty);
        final reopened = CartService();
        await reopened.load();
        expect(reopened.items, isEmpty);
        expect(
          (await SharedPreferences.getInstance()).getString(
            'last_meetup_spot_1',
          ),
          'CITC Building, Room 301',
        );
      },
      () => MockClient((request) async {
        if (request.url.path.endsWith('/api/orders/checkout/')) {
          checkoutRequests.add(request);
        }
        return reply(request);
      }),
    );
  });

  testWidgets('a rejected checkout keeps selected and unselected items', (
    tester,
  ) async {
    var submissions = 0;
    await http.runWithClient(
      () async {
        await seedShirtChoices();
        await tester.pumpWidget(const MaterialApp(home: CartScreen()));
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('Select CITC Org Shirt').first);
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Checkout ('));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Place Order'));
        await tester.pumpAndSettle();
        expect(submissions, 1);
        expect(CartService.instance.lineCount, 2);
        final reopened = CartService();
        await reopened.load();
        expect(reopened.lineCount, 2);
        expect(find.text('Order placed'), findsNothing);
      },
      () => MockClient((request) async {
        if (request.url.path.endsWith('/api/orders/checkout/')) {
          submissions++;
          return http.Response('{"error":"Stock changed."}', 400);
        }
        return reply(request);
      }),
    );
  });

  testWidgets('unconfirmed cart keeps both lines until a confirmed retry', (
    tester,
  ) async {
    final keys = <String?>[];
    await http.runWithClient(
      () async {
        await seedShirtChoices();
        await tester.pumpWidget(const MaterialApp(home: CartScreen()));
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('Select CITC Org Shirt').first);
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Checkout ('));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Place Order'));
        await tester.pumpAndSettle();
        expect(find.text('Try Again'), findsOneWidget);
        final beforeRetry = CartService();
        await beforeRetry.load();
        expect(beforeRetry.lineCount, 2);
        await tester.ensureVisible(find.text('Try Again'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Try Again'));
        await tester.pumpAndSettle();
        expect(keys, hasLength(2));
        expect(keys.first, isNotNull);
        expect(keys.last, keys.first);
        expect(find.text('Order placed'), findsOneWidget);
        final afterRetry = CartService();
        await afterRetry.load();
        expect(afterRetry.items.single.selections, isEmpty);
        await tester.ensureVisible(find.text('Continue Shopping'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue Shopping'));
        await tester.pumpAndSettle();
        expect(find.text('My Cart (1)'), findsOneWidget);
      },
      () => MockClient((request) async {
        if (request.url.path.endsWith('/api/orders/checkout/')) {
          keys.add(request.headers['Idempotency-Key']);
          if (keys.length == 1) return http.Response('{}', 503);
        }
        return reply(request);
      }),
    );
  });

  testWidgets(
    'missing response ref does not chat, shows notice and remembers spot',
    (tester) async {
      var chatCalls = 0;
      MeetupMessageService.testSender =
          ({
            required sellerRef,
            required sellerName,
            required orderId,
            required firstItemName,
            required spot,
            String note = '',
          }) async {
            chatCalls++;
            return true;
          };
      await http.runWithClient(
        () async {
          await seedShirtChoices();
          await tester.pumpWidget(
            const MaterialApp(
              home: CheckoutScreen(
                productId: 1,
                productName: 'CITC Org Shirt',
                basePrice: 25,
                selection: selection,
                imageUrl: '',
                category: 'Clothing',
                sellerName: 'Seller One',
                sellerContact: '',
                pickupSpot: 'CITC Lobby',
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('checkout-pickup-spot')),
            findsOneWidget,
          );
          expect(find.text('CITC Lobby'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('checkout-meetup-message')),
            findsNothing,
          );
          final delivery = find.byKey(const ValueKey('checkout-cash-delivery'));
          await tester.ensureVisible(delivery);
          await tester.pumpAndSettle();
          await tester.tap(delivery);
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey('checkout-delivery-destination')),
            'Library Entrance',
          );
          await tester.ensureVisible(find.text('Place Order'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Place Order'));
          await tester.pumpAndSettle();
          expect(chatCalls, 0);
          final reopened = CartService();
          await reopened.load();
          expect(reopened.items.single.selections.single.option, 'Large');
          expect(
            find.text('Message the seller from your order to share details.'),
            findsOneWidget,
          );
          expect(
            (await SharedPreferences.getInstance()).getString(
              'last_meetup_spot_1',
            ),
            'Library Entrance',
          );
        },
        () =>
            MockClient((request) async => reply(request, omitSellerRef: true)),
      );
    },
  );

  testWidgets(
    'chat failure cannot undo the order and shows the follow-up note',
    (tester) async {
      var calls = 0;
      MeetupMessageService.testSender =
          ({
            required sellerRef,
            required sellerName,
            required orderId,
            required firstItemName,
            required spot,
            String note = '',
          }) async {
            calls++;
            return false;
          };
      await http.runWithClient(() async {
        await tester.pumpWidget(
          const MaterialApp(
            home: CheckoutScreen(
              productId: 1,
              productName: 'CITC Org Shirt',
              basePrice: 25,
              selection: selection,
              imageUrl: '',
              category: 'Clothing',
              sellerName: 'Seller One',
              sellerContact: '',
              pickupSpot: 'CITC Lobby',
            ),
          ),
        );
        await tester.pumpAndSettle();
        final option = find.byKey(const ValueKey('checkout-cash-delivery'));
        await tester.ensureVisible(option);
        await tester.pumpAndSettle();
        await tester.tap(option);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('checkout-delivery-destination')),
          'Library Entrance',
        );
        await tester.ensureVisible(find.text('Place Order'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Place Order'));
        await tester.pumpAndSettle();
        expect(calls, 1);
        expect(find.byKey(const ValueKey('order-placed-view')), findsOneWidget);
        expect(
          find.text('Message the seller from your order to share details.'),
          findsOneWidget,
        );
      }, () => MockClient((request) async => reply(request)));
    },
  );

  testWidgets('empty meet-up spot blocks Place Order with the explicit error', (
    tester,
  ) async {
    var orderPosts = 0;
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(
            home: CheckoutScreen(
              productId: 1,
              productName: 'CITC Org Shirt',
              basePrice: 25,
              selection: selection,
              imageUrl: '',
              category: 'Clothing',
              sellerName: 'Seller One',
              sellerContact: '',
              pickupSpot: 'CITC Lobby',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Total · Cash'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('checkout-meetup-message')),
          findsNothing,
        );
        final option = find.byKey(const ValueKey('checkout-cash-delivery'));
        await tester.ensureVisible(option);
        await tester.pumpAndSettle();
        await tester.tap(option);
        await tester.pumpAndSettle();
        expect(find.text('Total · Cash'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('checkout-delivery-destination')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('checkout-meetup-message')),
          findsOneWidget,
        );
        await tester.ensureVisible(find.text('Place Order'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Place Order'));
        await tester.pump();
        expect(find.text('Enter a meet-up spot'), findsOneWidget);
        expect(orderPosts, 0);
      },
      () => MockClient((request) async {
        if (request.url.path.endsWith('/api/orders/')) orderPosts++;
        return reply(request);
      }),
    );
  });

  testWidgets('next checkout restores last meet-up spot', (tester) async {
    SharedPreferences.setMockInitialValues({
      'campushub_chat_token': 'isolated-token',
      'last_meetup_spot_1': 'CITC Building, Room 301',
      'campushub_logged_user': jsonEncode({
        'id': 1,
        'full_name': 'Test Buyer',
        'user_type': 'student',
      }),
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: CheckoutScreen(
            productId: 1,
            productName: 'CITC Org Shirt',
            basePrice: 25,
            selection: selection,
            imageUrl: '',
            category: 'Clothing',
            sellerName: 'Seller One',
            sellerContact: '',
          ),
        ),
      );
      await tester.pumpAndSettle();
      final delivery = find.byKey(const ValueKey('checkout-cash-delivery'));
      await tester.ensureVisible(delivery);
      await tester.pumpAndSettle();
      await tester.tap(delivery);
      await tester.pumpAndSettle();
      final input = tester.widget<TextFormField>(
        find.byKey(const ValueKey('checkout-delivery-destination')),
      );
      expect(input.controller!.text, 'CITC Building, Room 301');
    }, () => MockClient((request) async => reply(request)));
  });
}
