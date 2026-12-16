import 'dart:async';
import 'dart:convert';

import 'package:campushub/module_app/controllers/cart_controller.dart';
import 'package:campushub/module_app/models/cart_item.dart';
import 'package:campushub/module_app/screens/cart_screen.dart';
import 'package:campushub/module_app/services/auth_service.dart';
import 'package:campushub/module_app/services/product_service.dart';
import 'package:campushub/module_app/session/session_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

CartItem line(int id, String seller) => CartItem.fromJson({
  'product_id': id,
  'product_name': 'Item $id',
  'seller_ref': seller,
  'seller_name': 'Seller',
  'unit_price': '20.00',
  'quantity': 1,
  'options_checked': true,
});

Future<void> signIn(int id, {bool token = true}) => SessionService.saveUser(
  AuthUser.fromJson({
    'id': id,
    'username': 'buyer-$id',
    'user_type': 'student',
  }),
  chatToken: token ? 'test-$id' : null,
);

Future<bool> add(CartItem item) => CartController.instance.addFromProduct(
  productId: item.productId,
  productName: item.productName,
  sellerRef: item.sellerRef,
  sellerName: item.sellerName,
  sellerContact: '',
  imageUrl: '',
  category: 'Meals',
  basePrice: item.unitPrice,
  selection: item.buySelection,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CartController cart;
  late SharedPreferences prefs;
  setUp(() async {
    Get.testMode = true;
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    cart = CartController.instance;
  });
  tearDown(() => Get.reset());

  test('shared cart is never assigned to a buyer or a seller', () async {
    final legacy = CartItem.encodeList([
      line(1, 'mobile:2'),
      line(2, 'mobile:3'),
    ]);
    await prefs.setString('campushub_cart_items', legacy);
    await cart.load();
    expect(cart.items, isEmpty);
    await signIn(1);
    expect(cart.items, isEmpty);
    await signIn(2);
    expect(cart.items, isEmpty);
    expect(prefs.getString('campushub_cart_items'), legacy);
  });

  test(
    'switching and signing out replace the badge and restore only the buyer',
    () async {
      await signIn(1);
      final food = line(7, 'mobile:2');
      await http.runWithClient(
        () async => expect(await add(food), isTrue),
        () => MockClient((request) async {
          expect(jsonDecode(request.body)['user_id'], 1);
          return http.Response('{"allowed":true,"product_id":7}', 200);
        }),
      );
      expect(cart.itemCount, 1);
      await SessionService.clearUser();
      expect(cart.buyerId, isNull);
      expect(cart.itemCount, 0);
      await signIn(2);
      expect(cart.itemCount, 0);
      await cart.restoreItem(line(9, 'mobile:1'));
      await signIn(1);
      expect(cart.items.single.productId, 7);
      final fresh = CartController();
      await fresh.load();
      expect(fresh.items.single.productId, 7);
      await signIn(2);
      expect(cart.items.single.productId, 9);
      await signIn(1, token: false);
      expect(cart.items, isEmpty);
      await cart.load();
      expect(cart.items, isEmpty);
    },
  );

  test(
    'own rows are blocked on load, undo and add while admin IDs stay distinct',
    () async {
      final own = line(7, 'mobile:2');
      final admin = line(8, 'admin:2');
      await prefs.setString(
        'campushub_cart_items:mobile:2',
        CartItem.encodeList([own, admin]),
      );
      await signIn(2);
      expect(cart.items.single.productId, 8);
      await cart.restoreItem(own);
      await expectLater(add(own), throwsA(isA<ProductLoadException>()));
      expect(cart.items.single.productId, 8);
    },
  );

  test('a late add cannot insert a line under a different login', () async {
    await signIn(1);
    final started = Completer<void>();
    final response = Completer<http.Response>();
    await http.runWithClient(
      () async {
        final pending = add(line(7, 'mobile:2'));
        await started.future;
        await signIn(2);
        response.complete(
          http.Response('{"allowed":true,"product_id":7}', 200),
        );
        await expectLater(pending, throwsStateError);
      },
      () => MockClient((request) {
        started.complete();
        return response.future;
      }),
    );
    expect(cart.items, isEmpty);
    await signIn(1);
    expect(cart.items, isEmpty);
  });

  test(
    'a late checkout only removes the original buyer’s matching item',
    () async {
      final food = line(7, 'mobile:3');
      await signIn(1);
      await cart.restoreItem(food);
      await signIn(2);
      await cart.restoreItem(food);
      await cart.removePurchased({food.id}, buyerId: 1);
      expect(cart.itemCount, 1);
      await signIn(1);
      expect(cart.items, isEmpty);
      await signIn(2);
      expect(cart.itemCount, 1);
    },
  );

  testWidgets('My Cart changes accounts while Undo is still visible', (
    tester,
  ) async {
    await signIn(1);
    await cart.restoreItem(line(7, 'mobile:3'));
    await cart.restoreItem(line(8, 'mobile:3'));
    await tester.pumpWidget(const MaterialApp(home: CartScreen()));
    await tester.pumpAndSettle();
    expect(find.text('My Cart (2)'), findsOneWidget);
    await tester.tap(find.byIcon(Iconsax.trash_copy).first);
    await tester.pumpAndSettle();
    expect(find.text('Undo'), findsOneWidget);
    final oldUndo = tester.widget<SnackBarAction>(find.byType(SnackBarAction));
    await signIn(2);
    await tester.pumpAndSettle();
    expect(find.text('My Cart (0)'), findsOneWidget);
    expect(find.text('Item 7'), findsNothing);
    expect(find.text('Undo'), findsNothing);
    oldUndo.onPressed();
    await tester.pumpAndSettle();
    expect(cart.items, isEmpty);
    await signIn(1);
    await tester.pumpAndSettle();
    expect(find.text('My Cart (1)'), findsOneWidget);
    expect(find.text('Item 7'), findsOneWidget);
  });

  test('startup restores only the cart of the confirmed mobile user', () async {
    const user = {'id': 12, 'username': 'buyer-12', 'user_type': 'student'};
    await prefs.setString('campushub_logged_user', jsonEncode(user));
    await prefs.setBool('campushub_remember_login', true);
    await prefs.setString('campushub_chat_token', 'test-12');
    await prefs.setString(
      'campushub_cart_items:mobile:12',
      CartItem.encodeList([line(4, 'mobile:3')]),
    );
    expect(cart.itemCount, 0);
    await http.runWithClient(
      () async {
        expect((await SessionService.restoreUser())?.id, 12);
        expect(cart.items.single.productId, 4);
      },
      () => MockClient(
        (_) async => http.Response(jsonEncode({'user': user}), 200),
      ),
    );
    await http.runWithClient(() async {
      expect(await SessionService.restoreUser(), isNull);
      expect(cart.itemCount, 0);
    }, () => MockClient((_) async => http.Response('{}', 401)));
  });
}
