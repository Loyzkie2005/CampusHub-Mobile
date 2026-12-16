import 'dart:convert';

import 'package:campushub/module_app/controllers/cart_controller.dart';
import 'package:campushub/module_app/models/cart_item.dart';
import 'package:campushub/module_app/models/product_item.dart';
import 'package:campushub/module_app/screens/cart_screen.dart';
import 'package:campushub/module_app/widgets/home/home_preview_cards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const product = {
  'id': 7,
  'name': 'Suman',
  'price': '20.00',
  'price_display': '₱22.00 – ₱25.00',
  'stock': 10,
  'seller': 'Seller',
  'customization_enabled': true,
  'customization_options': [
    {
      'name': 'Flavor',
      'required': true,
      'options': [
        {'name': 'Cheese', 'stock': 0, 'extra_price': '2.00'},
        {'name': 'Choco', 'stock': 10, 'extra_price': '5.00'},
      ],
    },
    {
      'name': 'Extras',
      'selection': 'multiple',
      'max_select': 1,
      'options': [
        {'name': 'Coconut', 'extra_price': '3.00'},
        {'name': 'Sugar', 'extra_price': '1.00'},
      ],
    },
  ],
};
const simple = {
  'id': 8,
  'name': 'Fried Rice',
  'price': '65.00',
  'stock': 5,
  'seller': 'Seller',
};
final confirm = find.byKey(const ValueKey('confirm-cart-options'));
Finder option(String name) => find.byKey(ValueKey('variant-Flavor-$name'));

Future<void> mountCard(WidgetTester tester, Map<String, dynamic> data) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: MarketplacePreviewCard(product: ProductItem.fromJson(data)),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey('product-cart-${data['id']}')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final cart = CartController.instance;
  final requests = <http.Request>[];
  MockClient client() => MockClient((request) async {
    requests.add(request);
    if (request.url.path.endsWith('/approved/')) {
      return http.Response(
        jsonEncode({
          'products': [product, simple],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    final body = jsonDecode(request.body) as Map;
    if (request.url.path.endsWith('/quote/')) {
      return http.Response(
        jsonEncode({
          'items': [
            for (final item in body['items'])
              {
                ...item as Map,
                'available': 10,
                'unit_price': '25.00',
                'subtotal': '25.00',
                'total': '25.00',
              },
          ],
        }),
        200,
      );
    }
    return http.Response(
      jsonEncode({'allowed': true, 'product_id': body['product_id']}),
      200,
    );
  });
  setUp(() async {
    requests.clear();
    SharedPreferences.setMockInitialValues({
      'campushub_logged_user': jsonEncode({
        'id': 42,
        'full_name': 'Test Buyer',
        'user_type': 'student',
      }),
      'campushub_chat_token': 'test-only',
    });
    await cart.clear();
  });
  testWidgets('swiping the picker away cancels without writing a cart line', (
    tester,
  ) async {
    await http.runWithClient(() async {
      await mountCard(tester, product);
      expect(find.text('Cheese (Sold out)'), findsOneWidget);
      expect(tester.widget<InkWell>(option('Cheese')).onTap, isNull);
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.dragFrom(
        tester.getTopLeft(find.byType(BottomSheet)) + const Offset(150, 18),
        const Offset(0, 600),
      );
      await tester.pumpAndSettle();
      expect(confirm, findsNothing);
      expect(cart.items, isEmpty);
      expect(requests, isEmpty);
    }, client);
  });
  testWidgets(
    'no selectable flavor keeps confirmation disabled on a small phone',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await http.runWithClient(() async {
        await mountCard(tester, {
          ...product,
          'customization_options': [
            {
              'name': 'Flavor',
              'required': true,
              'options': [
                for (int i = 1; i <= 10; i++) {'name': 'Flavor $i', 'stock': 0},
              ],
            },
          ],
        });
        await tester.drag(
          find.byType(SingleChildScrollView).last,
          const Offset(0, -550),
        );
        await tester.pump(const Duration(milliseconds: 500));
        expect(option('Flavor 10').hitTestable(), findsOneWidget);
        expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        expect(cart.items, isEmpty);
        expect(requests, isEmpty);
      }, client);
    },
  );
  testWidgets(
    'Home saves flavor, price and stock, then adds plain food in one tap',
    (tester) async {
      await http.runWithClient(() async {
        await mountCard(tester, product);
        await tester.tap(option('Choco'));
        await tester.pump();
        expect(find.text('Add to cart · ₱25.00'), findsOneWidget);
        await tester.tap(find.text('Coconut'));
        await tester.pump();
        await tester.tap(find.text('Sugar'));
        await tester.pump();
        expect(find.text('You can choose up to 1'), findsOneWidget);
        expect(find.text('Add to cart · ₱28.00'), findsOneWidget);
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        final line = cart.items.single;
        expect(line.maxQuantity, 10);
        expect(line.unitPrice, 28);
        expect(line.summary, 'Flavor: Choco · Add-ons: Coconut');
        expect(CartItem.fromJson(line.toJson()).needsOptionCheck, isFalse);
        expect(line.selections.map((s) => s.option), ['Choco', 'Coconut']);
        expect(
          requests.where((r) => r.url.path.endsWith('/interaction/')),
          hasLength(1),
        );
        await mountCard(tester, simple);
        await tester.pumpAndSettle();
        expect(confirm, findsNothing);
        expect(cart.lineCount, 2);
        final rice = cart.items.singleWhere((item) => item.productId == 8);
        expect(rice.selections, isEmpty);
        expect(CartItem.fromJson(rice.toJson()).needsOptionCheck, isFalse);
        await mountCard(tester, simple);
        await tester.pumpAndSettle();
        final notice = find.text('Fried Rice is already in your cart.');
        expect(notice, findsOneWidget);
        final bar = tester.widget<SnackBar>(find.byType(SnackBar));
        expect(bar.backgroundColor, CartScreen.navy);
        expect(bar.action, isNull);
        expect(cart.itemCount, 2);
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(notice, findsNothing);
        await mountCard(tester, product);
        await tester.tap(option('Choco'));
        await tester.pump();
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(cart.lineCount, 3);
        expect(cart.items.first.selections.single.option, 'Choco');
      }, client);
    },
  );
  testWidgets('older cart can cancel or accept a reduced stock limit', (
    tester,
  ) async {
    await http.runWithClient(() async {
      await cart.restoreItem(
        CartItem.fromJson({
          'product_id': 7,
          'product_name': 'Suman',
          'unit_price': '20.00',
          'quantity': 12,
          'seller_name': 'Seller',
        }),
      );
      await tester.pumpWidget(const MaterialApp(home: CartScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Select Suman'));
      await tester.pumpAndSettle();
      for (final cancel in [true, false]) {
        await tester.tap(find.textContaining('Checkout All'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(option('Choco'));
        await tester.pump();
        expect(find.textContaining('Only 10 available'), findsOneWidget);
        await tester.tap(cancel ? find.byTooltip('Close') : confirm);
        await tester.pumpAndSettle();
        expect(cart.items.single.quantity, cancel ? 12 : 10);
        expect(cart.items.single.needsOptionCheck, cancel);
        expect(requests.any((r) => r.url.path.endsWith('/quote/')), isFalse);
      }
    }, client);
  });
  testWidgets('matching flavor combines with the existing line for review', (
    tester,
  ) async {
    await http.runWithClient(() async {
      final old = {
        'product_id': 7,
        'product_name': 'Suman',
        'unit_price': '20.00',
        'quantity': 1,
        'seller_name': 'Seller',
      };
      await cart.restoreItem(
        CartItem.fromJson({
          ...old,
          'selections': [
            {'group': 'Flavor', 'option': 'Choco', 'extra_price': '5.00'},
          ],
        }),
      );
      await cart.restoreItem(CartItem.fromJson(old));
      await tester.pumpWidget(const MaterialApp(home: CartScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Select Suman').first);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Checkout ('));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(option('Choco'));
      await tester.pump();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(cart.items.single.quantity, 2);
      expect(cart.items.single.totalPrice, 50);
      expect(find.textContaining('Matching items combined'), findsOneWidget);
      expect(requests.any((r) => r.url.path.endsWith('/quote/')), isFalse);
    }, client);
  });
  testWidgets(
    'old mixed cart asks before quoting and carries the flavor into checkout',
    (tester) async {
      await http.runWithClient(() async {
        for (final data in [product, simple]) {
          await cart.restoreItem(
            CartItem.fromJson({
              'product_id': data['id'],
              'product_name': data['name'],
              'unit_price': data['price'],
              'quantity': 1,
              'seller_name': 'Seller',
            }),
          );
        }
        await tester.pumpWidget(const MaterialApp(home: CartScreen()));
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('Select Suman'));
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('Select Fried Rice'));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Checkout All'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(requests.map((r) => r.url.path), ['/api/products/approved/']);
        await tester.tap(option('Choco'));
        await tester.pump();
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(cart.lineCount, 2);
        expect(find.text('Checkout'), findsOneWidget);
        final quote = requests.singleWhere(
          (r) => r.url.path.endsWith('/quote/'),
        );
        final rows = (jsonDecode(quote.body)['items'] as List).cast<Map>();
        expect(rows.singleWhere((r) => r['product_id'] == 7)['customization'], [
          {'group': 'Flavor', 'option': 'Choco', 'extra_price': '5.00'},
        ]);
        expect(
          rows.singleWhere((r) => r['product_id'] == 8)['customization'],
          isEmpty,
        );
        expect(tester.takeException(), isNull);
      }, client);
    },
  );
}
