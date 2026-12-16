import 'dart:convert';

import 'package:campushub/module_app/models/cart_item.dart';
import 'package:campushub/module_app/models/product_customization.dart';
import 'package:campushub/module_app/services/cart_service.dart';
import 'package:campushub/module_app/widgets/order_summary_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const choices = [
  SelectedCustomization(group: 'Size', option: 'M', extraPrice: 20),
  SelectedCustomization(group: 'Add-ons', option: 'Extra rice', extraPrice: 15),
  SelectedCustomization(group: 'Add-ons', option: 'Egg', extraPrice: 10),
];

CartItem line(
  List<SelectedCustomization> selections, {
  String summary = 'Display only',
}) => CartItem.fromProduct(
  productId: 54,
  productName: 'Meal',
  imageUrl: '',
  category: 'Meals',
  sellerName: 'Seller',
  sellerContact: '',
  basePrice: 250,
  selection: BuySelection(
    quantity: 1,
    selections: selections,
    summary: summary,
    unitPrice: 295,
    maxQuantity: 2,
    addonGroups: const {'Add-ons'},
  ),
);

Map<String, dynamic> legacy() => {
  'id': '54|m (+p20.00), extra rice (+p15.00), egg (+p10.00)',
  'product_id': 54,
  'product_name': 'Meal',
  'quantity': 1,
  'unit_price': '295.00',
  'summary': 'M (+P20.00), Extra rice (+P15.00), Egg (+P10.00)',
  'selections': choices.map((item) => item.toJson()).toList(),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'missing required defaults by type and explicit booleans remain authoritative',
    () {
      for (final type in ['single', 'multiple']) {
        final parsed = ProductCustomizationGroup.fromJson({
          'selection': type,
          'options': [],
        });
        expect(parsed.required, type == 'single');
        expect(parsed.isAddon, type == 'multiple');
        expect(
          ProductCustomizationGroup.fromJson({
            'selection': type,
            'required': false,
          }).required,
          isFalse,
        );
        expect(
          ProductCustomizationGroup.fromJson({
            'selection': type,
            'required': true,
          }).required,
          isTrue,
        );
      }
    },
  );
  test(
    'maximum is parsed only for multiple groups and invalid text is absent',
    () {
      expect(
        ProductCustomizationGroup.fromJson({
          'selection': 'multiple',
          'max_select': '2',
        }).maxSelect,
        2,
      );
      expect(
        ProductCustomizationGroup.fromJson({
          'selection': 'single',
          'max_select': 2,
        }).maxSelect,
        isNull,
      );
      for (final raw in [null, '', 'invalid', 2.5]) {
        expect(
          ProductCustomizationGroup.fromJson({
            'selection': 'multiple',
            'max_select': raw,
          }).maxSelect,
          isNull,
        );
      }
    },
  );
  test('contextual prices and nullable stock match their actual meaning', () {
    final variant = ProductCustomizationGroup.fromJson({'selection': 'single'});
    final addon = ProductCustomizationGroup.fromJson({'selection': 'multiple'});
    const option = ProductCustomizationOption(
      name: 'M',
      extraPrice: 20,
      stock: 2,
    );
    expect(option.priceLabelFor(variant, 250), '₱270.00');
    expect(
      const ProductCustomizationOption(
        name: 'Rice',
        extraPrice: 15,
      ).priceLabelFor(addon, 250),
      '+₱15.00',
    );
    expect(
      const ProductCustomizationOption(name: 'Free').priceLabelFor(addon, 250),
      '',
    );
    expect(option.lowStockLabel, 'Only 2 left');
    expect(
      const ProductCustomizationOption(name: 'Last', stock: 1).lowStockLabel,
      'Last one',
    );
    const untracked = ProductCustomizationOption(name: 'Rice');
    expect(untracked.isTracked, isFalse);
    expect(untracked.isSoldOut, isFalse);
    expect(untracked.isLowStock, isFalse);
    expect(untracked.lowStockLabel, '');
  });
  test(
    'selected tracked minimum wins, and untracked options never constrain it',
    () {
      final config = ProductCustomizationConfig.fromJson({
        'customization_enabled': true,
        'customization_options': [
          {
            'name': 'Size',
            'selection': 'single',
            'options': [
              {'name': 'M', 'stock': 2},
            ],
          },
          {
            'name': 'Add-ons',
            'selection': 'multiple',
            'options': [
              {'name': 'Extra rice'},
              {'name': 'Egg'},
            ],
          },
        ],
      });
      expect(maxQuantityForSelections(config, choices, 99), 2);
      expect(
        maxQuantityForSelections(config, choices.skip(1).toList(), 10),
        10,
      );
      expect(
        maxQuantityForSelections(config, choices.skip(1).toList(), null),
        isNull,
      );
    },
  );
  test('merge identity ignores selection order and summary wording', () {
    expect(line(choices).id, '54|Add-ons=Egg|Add-ons=Extra rice|Size=M');
    expect(
      line(choices.reversed.toList(), summary: 'Different display').id,
      line(choices).id,
    );
    expect(CartItem.fromJson(legacy()).id, line(choices).id);
  });
  test(
    'legacy saved carts load with safe metadata defaults and untouched prices',
    () {
      final restored = CartItem.decodeList(jsonEncode([legacy()])).single;
      expect(restored.maxQuantity, isNull);
      expect(restored.addonGroups, isEmpty);
      expect(restored.quantity, 1);
      expect(restored.unitPrice, 295);
      expect(
        restored.selections.map((item) => item.toJson()),
        choices.map((item) => item.toJson()),
      );
      final plain = legacy();
      plain['selections'] = [];
      plain['summary'] = 'Existing option';
      expect(CartItem.fromJson(plain).id, '54|existing option');
    },
  );
  test(
    'new metadata survives JSON and copy operations without entering the selection payload',
    () {
      final restored = CartItem.decodeList(
        CartItem.encodeList([line(choices)]),
      ).single.copyWith(quantity: 2);
      expect(restored.maxQuantity, 2);
      expect(restored.addonGroups, {'Add-ons'});
      expect(restored.buySelection.maxQuantity, 2);
      expect(restored.buySelection.addonGroups, {'Add-ons'});
      expect(restored.buySelection.customizationPayload.first.keys.toSet(), {
        'group',
        'option',
        'extra_price',
      });
    },
  );
  test(
    'one formatter produces variant/add-on lines and keeps legacy output without metadata',
    () {
      expect(formatCustomizationLines(choices, addonGroups: {'Add-ons'}), [
        'Size: M',
        'Add-ons: Extra rice, Egg',
      ]);
      expect(formatCustomizationLines(choices), [
        'Size: M (+₱20.00)',
        'Add-ons: Extra rice, Egg',
      ]);
      expect(formatCustomizationLines([]), isEmpty);
    },
  );
  test(
    'a saved legacy line merges with a new add through CartService',
    () async {
      SharedPreferences.setMockInitialValues({
        'campushub_logged_user': jsonEncode({
          'id': 9,
          'full_name': 'Buyer',
          'user_type': 'student',
        }),
        'campushub_chat_token': 'test-token',
        'campushub_cart_items:mobile:9': jsonEncode([legacy(), legacy()]),
      });
      await http.runWithClient(
        () async {
          await CartService.instance.addFromProduct(
            productId: 54,
            productName: 'Meal',
            imageUrl: '',
            category: 'Meals',
            sellerName: 'Seller',
            sellerContact: '',
            basePrice: 250,
            selection: line(choices.reversed.toList()).buySelection,
          );
          expect(CartService.instance.items, hasLength(1));
          expect(CartService.instance.items.single.quantity, 2);
          expect(CartService.instance.items.single.maxQuantity, 2);
          await CartService.instance.updateQuantity(
            CartService.instance.items.single.id,
            3,
          );
          expect(CartService.instance.items.single.quantity, 2);
        },
        () => MockClient(
          (request) async =>
              http.Response('{"allowed":true,"product_id":54}', 200),
        ),
      );
    },
  );
}
