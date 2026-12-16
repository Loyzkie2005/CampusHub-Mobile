import 'dart:ui' show PointerDeviceKind;

import 'package:campushub/module_app/controllers/cart_controller.dart';
import 'package:campushub/module_app/models/cart_item.dart';
import 'package:campushub/module_app/widgets/cart_icon_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    Get.testMode = true;
    SharedPreferences.setMockInitialValues({
      'campushub_logged_user': '{"id":42}',
      'campushub_chat_token': 'test-only',
    });
  });
  tearDown(() => Get.reset());

  testWidgets('Cart stays clear on hover, long press and return from My Cart', (
    tester,
  ) async {
    final cart = CartController.instance;
    await cart.load();
    await cart.restoreItem(
      CartItem.fromJson({
        'product_id': 1,
        'product_name': 'Notebook',
        'seller_ref': 'mobile:9',
        'quantity': 2,
        'unit_price': '20',
      }),
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: CartIconButton(icon: Icons.shopping_cart_outlined),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.byType(IconButton);
    expect(find.bySemanticsLabel('Cart'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(tester.widget<IconButton>(button).hoverColor, Colors.transparent);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(button));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Cart'), findsNothing);
    expect(find.byTooltip('Cart'), findsNothing);
    await mouse.removePointer();
    final press = await tester.startGesture(tester.getCenter(button));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Cart'), findsNothing);
    await press.cancel();
    await tester.pumpAndSettle();
    final focus = tester.widget<IconButton>(button).focusNode!;
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('My Cart (2)'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
    expect(find.text('Cart'), findsNothing);
    expect(find.text('2'), findsOneWidget);
    expect(find.bySemanticsLabel('Cart'), findsOneWidget);
  });

  testWidgets('Cart can still be reached by keyboard and activated once', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CartIconButton(onPressed: () => taps++)),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(find.byTooltip('Cart'), findsNothing);
  });
}
