import 'package:campushub/module_app/screens/seller_edit_product_page.dart';
import 'package:campushub/module_app/services/seller_application_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class EditService extends SellerApplicationService {
  Map<String, dynamic>? sent;
  @override
  Future<Map<String, dynamic>> manageProduct(
    int productId,
    Map<String, dynamic> payload,
  ) async {
    sent = payload;
    return {};
  }
}

void main() {
  testWidgets('editor ignores brown dark theme and uses CampusHub colors', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.brown,
            brightness: Brightness.dark,
          ),
        ),
        home: SellerEditProductPage(
          id: 7,
          service: EditService(),
          product: {
            'name': 'Suman',
            'price': '20',
            'category': 'Snacks',
            'images': ['', ''],
          },
        ),
      ),
    );
    final context = tester.element(find.text('Save Changes'));
    final theme = Theme.of(context);
    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme.primary, const Color(0xFF1A1851));
    expect(theme.scaffoldBackgroundColor, Colors.white);
    expect(theme.textTheme.bodyMedium!.fontFamily, 'Inter');
    expect(
      theme.filledButtonTheme.style!.backgroundColor!.resolve({}),
      const Color(0xFF1A1851),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('per-variant dates are prefilled and saved independently', (
    tester,
  ) async {
    final service = EditService();
    final date = DateTime.now().add(const Duration(days: 15));
    final iso =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SellerEditProductPage(
                  id: 7,
                  service: service,
                  product: {
                    'name': 'Suman',
                    'category': 'Snacks',
                    'price': '20',
                    'is_perishable': true,
                    'inventory_method': 'simple',
                    'product_type': 'single',
                    'updated_at': '2026-12-16T00:00:00+08:00',
                    'customization_options': [
                      {
                        'name': 'Flavor',
                        'options': [
                          {
                            'name': 'Cheese',
                            'stock': 45,
                            'extra_price': '0',
                            'low_stock_threshold': 5,
                            'expiry_date': iso,
                          },
                          {
                            'name': 'Choco',
                            'stock': 7,
                            'extra_price': '0',
                            'low_stock_threshold': 5,
                          },
                        ],
                      },
                    ],
                  },
                ),
              ),
            ),
            child: const Text('Open editor'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open editor'));
    await tester.pumpAndSettle();
    final choco = find.byKey(const ValueKey('seller-edit-expiry-Flavor-Choco'));
    await tester.ensureVisible(choco);
    await tester.tap(choco);
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(service.sent!['expiry_changes'], hasLength(1));
    expect(service.sent!['expiry_changes'][0]['group'], 'Flavor');
    expect(service.sent!['expiry_changes'][0]['option'], 'Choco');
    expect(service.sent!['expiry_changes'][0]['expiry_date'], isNotEmpty);
    expect(service.sent!.containsKey('stock'), isFalse);
    expect(service.sent!['expected_updated_at'], '2026-12-16T00:00:00+08:00');
  });
}
