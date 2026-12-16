import 'package:campushub/module_app/controllers/app_bindings.dart';
import 'package:campushub/module_app/controllers/cart_controller.dart';
import 'package:campushub/module_app/controllers/session_controller.dart';
import 'package:campushub/module_app/models/cart_item.dart';
import 'package:campushub/module_app/services/auth_service.dart';
import 'package:campushub/module_app/services/cart_service.dart' as legacy_cart;
import 'package:campushub/module_app/session/session_service.dart'
    as legacy_session;
import 'package:campushub/module_app/widgets/seller/product_inventory_fields.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.testMode = true;
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() => Get.reset());

  test('bindings and compatibility imports resolve one shared controller', () {
    CampusHubBindings().dependencies();
    final original = Get.find<CartController>();
    CampusHubBindings().dependencies();
    expect(CartController.instance, same(original));
    expect(legacy_cart.CartService.instance, same(original));
    expect(SessionController.instance, same(Get.find<SessionController>()));
  });

  test('cart updates notify GetX and retain persisted stock limits', () async {
    const item = CartItem(
      id: 'fixture',
      productId: 71,
      productName: 'Fixture notebook',
      imageUrl: '',
      category: 'School Supplies',
      sellerName: 'Fixture seller',
      sellerContact: '',
      basePrice: 10,
      quantity: 2,
      selections: [],
      summary: '',
      unitPrice: 10,
      maxQuantity: 4,
    );
    SharedPreferences.setMockInitialValues({
      'campushub_logged_user': '{"id":71}',
      'campushub_chat_token': 'fixture-token',
      'campushub_cart_items:mobile:71': CartItem.encodeList([item]),
    });
    final cart = CartController();
    await cart.load();
    var notifications = 0;
    final remove = cart.addListener(() => notifications++);
    await cart.updateQuantity(cart.items.single.id, 50);
    expect(cart.itemCount, 4);
    expect(cart.subtotal, 40);
    expect(notifications, 1);
    final reloaded = CartController();
    await reloaded.load();
    expect(reloaded.items.single.quantity, 4);
    expect(reloaded.items.single.maxQuantity, 4);
    remove();
    cart.dispose();
    reloaded.dispose();
  });

  test(
    'session controller publishes saved identity and clears it at logout',
    () async {
      final user = AuthUser.fromJson({
        'id': 71,
        'username': 'fixture-user',
        'full_name': 'Fixture User',
        'user_type': 'student',
        'profile_completed': true,
      });
      await legacy_session.SessionService.saveUser(
        user,
        chatToken: 'fixture-token',
        remember: false,
      );
      final session = Get.find<SessionController>();
      expect(session.user?.id, 71);
      expect(
        (await SharedPreferences.getInstance()).getBool(
          'campushub_remember_login',
        ),
        isFalse,
      );
      await legacy_session.SessionService.clearUser();
      expect(session.user, isNull);
      expect(await session.loadUser(), isNull);
    },
  );

  testWidgets('two screen instances own isolated controllers and close them', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              ProductInventorySelector(value: 'simple', onChanged: (_) {}),
              ProductInventorySelector(value: 'simple', onChanged: (_) {}),
            ],
          ),
        ),
      ),
    );
    final builders = tester
        .widgetList<GetBuilder<ProductInventorySelectorController>>(
          find.byType(GetBuilder<ProductInventorySelectorController>),
        )
        .toList();
    final first = builders[0].init!;
    final second = builders[1].init!;
    expect(first, isNot(same(second)));
    await tester.tap(find.byKey(const ValueKey('more-stock-options')).first);
    await tester.pump();
    expect(find.byKey(const ValueKey('inventory-fifo')), findsOneWidget);
    expect(find.byKey(const ValueKey('more-stock-options')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(first.isClosed, isTrue);
    expect(second.isClosed, isTrue);
    var changedAfterClose = false;
    first.change(() => changedAfterClose = true);
    expect(changedAfterClose, isFalse);
  });
}
