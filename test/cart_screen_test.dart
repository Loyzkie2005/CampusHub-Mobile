import 'dart:convert';

import 'package:campushub/module_app/models/cart_item.dart';
import 'package:campushub/module_app/models/product_customization.dart';
import 'package:campushub/module_app/screens/cart_screen.dart';
import 'package:campushub/module_app/services/cart_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _seedItem({
  required int productId,
  required String name,
  required String sellerName,
  String pickupSpot = 'CITC Lobby',
  double unitPrice = 100,
  int quantity = 1,
  int? maxQuantity = 5,
  List<SelectedCustomization> selections = const [],
}) async {
  // Seed saved lines directly. These tests exercise My Cart after an add.
  await CartService.instance.restoreItem(
    CartItem.fromProduct(
      productId: productId,
      productName: name,
      imageUrl: '',
      category: 'Meals',
      sellerName: sellerName,
      sellerContact: '',
      pickupSpot: pickupSpot,
      basePrice: unitPrice,
      selection: BuySelection(
        quantity: quantity,
        selections: selections,
        summary: '',
        unitPrice: unitPrice,
        maxQuantity: maxQuantity,
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'campushub_chat_token': 'test-token',
      'campushub_logged_user': jsonEncode({
        'id': 9,
        'full_name': 'Test Buyer',
        'user_type': 'student',
      }),
    });
    await CartService.instance.clear();
  });

  testWidgets('empty cart shows empty state and hides Clear All and summary', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: CartScreen()));
    await tester.pumpAndSettle();

    expect(find.text('My Cart (0)'), findsOneWidget);
    expect(find.text('Select All'), findsNothing);
    expect(find.text('Deselect All'), findsNothing);
    expect(find.text('Clear All'), findsNothing);
    expect(find.text('Your Cart Is Empty'), findsOneWidget);
    expect(
      find.text('Add products from the marketplace to see them here.'),
      findsOneWidget,
    );
    expect(find.text('Browse Products'), findsOneWidget);
    expect(find.textContaining('Checkout All'), findsNothing);
  });

  testWidgets(
    'groups by seller, shows navy stepper count, unit price, and summary',
    (tester) async {
      await _seedItem(
        productId: 1,
        name: 'Halo-Halo',
        sellerName: 'Campus Canteen',
        pickupSpot: 'Pickup',
        unitPrice: 200,
        quantity: 2,
        maxQuantity: 2,
        selections: const [
          SelectedCustomization(group: 'Size', option: 'Large', extraPrice: 0),
          SelectedCustomization(
            group: 'Add-ons',
            option: 'Extra Leche',
            extraPrice: 0,
          ),
        ],
      );
      await _seedItem(
        productId: 2,
        name: 'Iced Coffee',
        sellerName: 'Bean Corner',
        pickupSpot: 'Library',
        unitPrice: 75,
        quantity: 1,
        maxQuantity: 3,
      );

      await tester.pumpWidget(const MaterialApp(home: CartScreen()));
      await tester.pumpAndSettle();

      expect(find.text('My Cart (3)'), findsOneWidget);
      expect(find.text('Clear All'), findsNothing);
      expect(find.text('Campus Canteen'), findsOneWidget);
      expect(find.text('Bean Corner'), findsOneWidget);
      expect(find.text('Size: Large · Add-ons: Extra Leche'), findsOneWidget);
      expect(find.text('₱200.00'), findsOneWidget);
      expect(find.textContaining('each'), findsNothing);
      expect(find.text('₱400.00'), findsOneWidget);
      expect(find.text('Checkout From This Seller'), findsNothing);
      expect(find.text('Pickup'), findsNothing);
      expect(find.byType(Checkbox), findsNWidgets(4));

      // Verify stepper quantity text has explicit navy color (not faded).
      final qtyText = tester.widget<Text>(find.text('2').first);
      expect(qtyText.style?.color, const Color(0xFF1A1851));
      expect(qtyText.style?.fontWeight, FontWeight.w600);

      // Summary assertions: starts unselected (Select All, ₱0.00, Checkout disabled).
      expect(find.textContaining('Subtotal'), findsNothing);
      expect(find.text('Payment'), findsNothing);
      expect(find.text('Select All'), findsOneWidget);
      expect(
        tester.getCenter(find.text('Select All')).dy,
        lessThan(tester.getCenter(find.text('Bean Corner')).dy),
      );
      expect(
        tester.getCenter(find.text('Select All')).dx,
        greaterThan(tester.getCenter(find.text('Bean Corner')).dx),
      );
      expect(find.text('Total'), findsOneWidget);
      expect(find.text('₱0.00'), findsOneWidget);
      expect(find.text('Checkout (₱0.00)'), findsOneWidget);

      // Checking Iced Coffee updates total to ₱75.00.
      await tester.tap(find.bySemanticsLabel('Select Iced Coffee'));
      await tester.pumpAndSettle();
      expect(find.text('Select All'), findsOneWidget);
      expect(find.text('Checkout (₱75.00)'), findsOneWidget);

      // Checking Halo-Halo as well switches to Checkout All (₱475.00) + Deselect All.
      await tester.tap(find.bySemanticsLabel('Select Halo-Halo'));
      await tester.pumpAndSettle();
      expect(find.text('Deselect All'), findsOneWidget);
      expect(find.text('₱475.00'), findsOneWidget);
      expect(find.text('Checkout All (₱475.00)'), findsOneWidget);

      // Tapping Deselect All switches bottom bar to Move to Favorites + Delete.
      await tester.tap(find.text('Deselect All'));
      await tester.pumpAndSettle();
      expect(find.text('Select All'), findsOneWidget);
      expect(find.text('Total'), findsNothing);
      expect(find.textContaining('Checkout'), findsNothing);
      expect(find.text('Move to Favorites'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      // Tapping Select All selects all items and keeps Move to Favorites + Delete.
      await tester.tap(find.text('Select All'));
      await tester.pumpAndSettle();
      expect(find.text('Deselect All'), findsOneWidget);
      expect(find.text('Move to Favorites'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      // Trash icon is at the top-right; quantity stepper is on the right beside unit price; line total is bottom right.
      final haloPlusFinder = find.bySemanticsLabel('Increase quantity').last;
      await tester.ensureVisible(haloPlusFinder);
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(haloPlusFinder).dx,
        greaterThan(tester.getCenter(find.text('₱200.00')).dx),
      );
      expect(
        tester.getCenter(haloPlusFinder).dy,
        greaterThan(tester.getCenter(find.byIcon(Iconsax.trash_copy).last).dy),
      );
      expect(
        tester.getCenter(find.text('₱400.00')).dy,
        greaterThan(tester.getCenter(haloPlusFinder).dy),
      );

      // Plus at max stock on Halo-Halo (inserted before Iced Coffee, so .last) shows stock SnackBar.
      await tester.tap(haloPlusFinder);
      await tester.pumpAndSettle();
      expect(find.text('Only 2 left in stock.'), findsOneWidget);
    },
  );

  testWidgets('delete flow: non-last item uses Undo SnackBar, last item asks confirm', (
    tester,
  ) async {
    await _seedItem(
      productId: 1,
      name: 'Item One',
      sellerName: 'Seller A',
      unitPrice: 50,
    );
    await _seedItem(
      productId: 2,
      name: 'Item Two',
      sellerName: 'Seller A',
      unitPrice: 60,
    );

    await tester.pumpWidget(const MaterialApp(home: CartScreen()));
    await tester.pumpAndSettle();

    // Delete first displayed item (Item Two) -> immediate remove + Undo.
    await tester.tap(find.byIcon(Iconsax.trash_copy).first);
    await tester.pumpAndSettle();

    expect(find.text('Item Two'), findsNothing);
    expect(find.text('Removed Item Two'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);

    // Undo restores the item.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Item Two'), findsOneWidget);

    // Remove Item Two again, leaving Item One as last item of Seller A.
    await tester.tap(find.byIcon(Iconsax.trash_copy).first);
    await tester.pumpAndSettle();
    expect(find.text('Item Two'), findsNothing);
    expect(find.text('Removed Item Two'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Removed Item Two'), findsNothing);
    expect(find.text('Undo'), findsNothing);
    expect(CartService.instance.items.single.productName, 'Item One');

    // Minus at qty=1 stays at 1 and does not open remove dialog.
    await tester.tap(find.bySemanticsLabel('Decrease quantity').first);
    await tester.pumpAndSettle();
    expect(find.text('Remove Item?'), findsNothing);
    expect(find.text('Item One'), findsOneWidget);

    // Trash icon on last item of Seller A triggers confirm dialog.
    await tester.tap(find.byIcon(Iconsax.trash_copy).first);
    await tester.pumpAndSettle();
    expect(find.text('Remove Item?'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();

    expect(find.text('Your Cart Is Empty'), findsOneWidget);
  });

  testWidgets('unavailable item shows pill and is excluded from totals', (
    tester,
  ) async {
    await _seedItem(
      productId: 1,
      name: 'Sold Out Item',
      sellerName: 'Seller A',
      unitPrice: 120,
      quantity: 1,
      maxQuantity: 5,
    );
    await CartService.instance.updateStockLimit(
      CartService.instance.items.first.id,
      0,
    );

    await tester.pumpWidget(const MaterialApp(home: CartScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Unavailable'), findsOneWidget);
    expect(find.text('Checkout (₱0.00)'), findsOneWidget);
  });
}
