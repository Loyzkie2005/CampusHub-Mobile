import 'dart:convert';

import 'package:campushub/module_app/models/product_item.dart';
import 'package:campushub/module_app/screens/seller_add_product_page.dart';
import 'package:campushub/module_app/services/product_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('public category API keeps the nine ordered names and expiry flags', () async {
    final rows = ProductService.fallbackCategories
        .map((c) => {'name': c.name, 'perishable': c.perishable})
        .toList();
    final client = MockClient((request) async {
      expect(request.url.path, '/api/products/categories/');
      return http.Response(jsonEncode(rows), 200);
    });
    final result = await ProductService.fetchCategories(
      client: client,
      baseUrls: ['https://categories.example'],
    );
    expect(result.map((c) => c.name).toList(), [
      'Meals', 'Snacks', 'Desserts', 'Beverages', 'School Supplies',
      'Books and Reviewers', 'Clothing and Merch', 'Accessories',
      'Others',
    ]);
    for (final category in result) {
      expect(
        ProductItem.isPerishableCategory(category.name),
        category.perishable,
      );
    }
    client.close();
  });

  test('offline fallback and unmigrated products use canonical categories', () async {
    final client = MockClient((_) async => http.Response('offline', 503));
    final result = await ProductService.fetchCategories(
      client: client,
      baseUrls: ['https://categories.example'],
    );
    expect(result.length, 9);
    expect(ProductItem.isPerishableCategory('Rice Meals'), isTrue);
    expect(ProductItem.isPerishableCategory('Breakfast'), isTrue);
    expect(ProductItem.isPerishableCategory('Clothing'), isFalse);
    // Legacy "Electronics" maps to Others now that Gadgets is removed.
    expect(ProductItem.canonicalCategory('Electronics'), 'Others');
    final product = ProductItem.fromJson({
      'name': 'Legacy rice', 'price': 40, 'category': 'Rice Meals', 'stock': 4,
    });
    expect(product.category, 'Meals');
    client.close();
  });

  testWidgets('Add Product category menu offers all nine including unused names',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final names = ProductService.fallbackCategories.map((c) => c.name).toList();
    await tester.pumpWidget(MaterialApp(
      home: SellerAddProductPage(categories: names),
    ));
    final field = find.byKey(const ValueKey('product-category'));
    await tester.ensureVisible(field);
    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNWidgets(9));
    expect(find.text('Books and Reviewers'), findsWidgets);
    expect(find.text('Gadgets'), findsNothing);
    expect(find.text('Others'), findsWidgets);
  });
}
