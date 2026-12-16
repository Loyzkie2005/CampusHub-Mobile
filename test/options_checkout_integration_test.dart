import 'dart:convert';

import 'package:campushub/module_app/models/product_customization.dart';
import 'package:campushub/module_app/screens/cart_screen.dart';
import 'package:campushub/module_app/screens/checkout_screen.dart';
import 'package:campushub/module_app/screens/profile_details_pages.dart';
import 'package:campushub/module_app/services/cart_service.dart';
import 'package:campushub/module_app/widgets/marketplace/product_option_groups.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'product_details_layout_test.dart' as fixtures;

const selected = [
  SelectedCustomization(group: 'Size', option: 'M', extraPrice: 20),
  SelectedCustomization(group: 'Add-ons', option: 'Extra rice', extraPrice: 15),
  SelectedCustomization(group: 'Add-ons', option: 'Egg', extraPrice: 10),
];

void main() {
  testWidgets('legacy saved-order currency is corrected only for display', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'campushub_logged_user': jsonEncode({'id': 7, 'email': 'b@example.test'}),
      'campushub_chat_token': 'isolated-token',
    });
    await http.runWithClient(
      () async {
        await tester.pumpWidget(const MaterialApp(home: ProfileOrdersPage()));
        await tester.pumpAndSettle();
        expect(find.textContaining('(+₱20.00)'), findsOneWidget);
      },
      () => MockClient(
        (_) async => http.Response(
          jsonEncode({
            'orders': [
              {
                'id': 1,
                'product_name': 'Legacy meal',
                'quantity': 1,
                'total_price': '270.00',
                'option': 'M (+P20.00)',
                'status': 'pending',
              },
            ],
          }),
          200,
          headers: const {'content-type': 'application/json'},
        ),
      ),
    );
  });
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'campushub_chat_token': 'isolated-token',
      'campushub_logged_user': jsonEncode({
        'id': 7,
        'first_name': 'Test',
        'full_name': 'Test Buyer',
        'user_type': 'student',
        'contact_number': '09123456789',
        'student_id': 'TEST-ID',
      }),
    }),
  );

  testWidgets(
    'third add-on is blocked for two seconds and untracked choices remain available',
    (tester) async {
      addTearDown(tester.view.reset);
      await fixtures.withCatalog(() async {
        final row = fixtures.productRow()
          ..['customization_options'] = [
            {
              'name': 'Add-ons',
              'selection': 'multiple',
              'max_select': 2,
              'options': [
                {'name': 'Rice', 'extra_price': '15'},
                {'name': 'Egg', 'extra_price': '10'},
                {'name': 'Cheese'},
              ],
            },
          ];
        await fixtures.showProduct(tester, row: row);
        await fixtures.choose(tester, 'Add-ons', 'Rice');
        await fixtures.choose(tester, 'Add-ons', 'Egg');
        await fixtures.choose(tester, 'Add-ons', 'Cheese');
        final groups = tester.widget<ProductOptionGroups>(
          find.byType(ProductOptionGroups),
        );
        expect(groups.selected['Add-ons'], {'Rice', 'Egg'});
        expect(find.text('You can choose up to 2'), findsOneWidget);
        expect(
          tester.widget<Text>(find.text('You can choose up to 2')).style!.color,
          const Color(0xFF1A1851),
        );
        expect(find.textContaining('Sold out'), findsNothing);
        expect(
          find.byKey(const ValueKey('variant-group-low-stock-Add-ons')),
          findsNothing,
        );
        expect(find.text('+₱15.00'), findsOneWidget);
        await tester.pump(const Duration(seconds: 2));
        expect(find.text('You can choose up to 2'), findsNothing);
        expect(find.text('Choose up to 2'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    },
  );

  testWidgets(
    'cart shows grouped option lines and disables plus at the tracked limit',
    (tester) async {
      await http.runWithClient(
        () async {
          await CartService.instance.clear();
          await CartService.instance.addFromProduct(
            productId: 54,
            productName: 'Meal',
            imageUrl: '',
            category: 'Meals',
            sellerName: 'Seller',
            sellerContact: '',
            basePrice: 250,
            selection: const BuySelection(
              quantity: 2,
              selections: selected,
              summary: 'Display only',
              unitPrice: 295,
              maxQuantity: 2,
              addonGroups: {'Add-ons'},
            ),
          );
          await tester.pumpWidget(const MaterialApp(home: CartScreen()));
          await tester.pumpAndSettle();
          expect(
            find.text('Size: M · Add-ons: Extra rice, Egg'),
            findsOneWidget,
          );
          final plus = find
              .ancestor(
                of: find.byIcon(LucideIcons.plus),
                matching: find.byType(InkWell),
              )
              .first;
          await tester.tap(plus);
          await tester.pumpAndSettle();
          expect(find.text('Only 2 left in stock.'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
        () => MockClient(
          (_) async => http.Response('{"allowed":true,"product_id":54}', 200),
        ),
      );
    },
  );

  testWidgets(
    'an explicit server stock failure clamps checkout and keeps the order payload intact',
    (tester) async {
      final quantities = <int>[];
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(
              home: CheckoutScreen(
                productId: 54,
                productName: 'Meal',
                basePrice: 250,
                imageUrl: '',
                category: 'Meals',
                sellerName: 'Seller',
                sellerContact: '',
                selection: BuySelection(
                  quantity: 5,
                  selections: selected,
                  summary: 'Display only',
                  unitPrice: 295,
                  maxQuantity: 5,
                  addonGroups: {'Add-ons'},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(quantities, [5, 2]);
          expect(find.text('Max 2'), findsOneWidget);
          expect(find.text('Only two remain'), findsOneWidget);
          final plus = find
              .ancestor(
                of: find.byIcon(LucideIcons.plus),
                matching: find.byType(InkResponse),
              )
              .first;
          expect(tester.widget<InkResponse>(plus).onTap, isNull);
          expect(find.text('Size: M'), findsOneWidget);
          expect(find.text('Add-ons: Extra rice, Egg'), findsOneWidget);
          await tester.pumpWidget(const SizedBox.shrink());
        },
        () => MockClient((request) async {
          final body = jsonDecode(request.body) as Map;
          final row = (body['items'] as List).single as Map;
          expect((row['customization'] as List).first.keys.toSet(), {
            'group',
            'option',
            'extra_price',
          });
          final quantity = row['quantity'] as int;
          quantities.add(quantity);
          if (quantity > 2) {
            return http.Response(
              '{"error":"Only two remain","product_id":54,"available":2}',
              400,
            );
          }
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'product_id': 54,
                  'quantity': quantity,
                  'available': 2,
                  'unit_price': '295.00',
                  'subtotal': '${295 * quantity}.00',
                  'total': '${295 * quantity}.00',
                  'delivery_fee': '0.00',
                  'delivery_supported': false,
                },
              ],
            }),
            200,
          );
        }),
      );
    },
  );
}
