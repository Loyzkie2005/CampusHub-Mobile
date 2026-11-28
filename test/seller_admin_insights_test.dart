import 'package:campushub/module_app/screens/seller_workspace_content.dart';
import 'package:campushub/module_app/widgets/navigation/seller_drawer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'seller_test_fixtures.dart';

void main() {
  Widget wrap(Map<String, dynamic> data) => MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: SellerWorkspaceContent(
          destination: SellerDestination.overview,
          data: data,
          onNavigate: (_) {},
          onAddProduct: () {},
          onCreateBundle: (_) {},
          onReload: () {},
          onPeriod: (_) {},
          onOrdersPage: (_) {},
          sellerFirstName: 'Lester',
          homeHighlightsOnly: true,
        ),
      ),
    ),
  );

  testWidgets('hides admin insights card when admin_insights is absent or empty', (
    tester,
  ) async {
    final data = sellerWorkspaceFixture();
    await tester.pumpWidget(wrap(data));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('seller-admin-insights-card')),
      findsNothing,
    );
    expect(find.text('From CampusHub admin'), findsNothing);
  });

  testWidgets('renders latest shared analytics, note, and expands earlier shares', (
    tester,
  ) async {
    final data = sellerWorkspaceFixture();
    data['admin_insights'] = [
      {
        'id': 12,
        'shared_at': '2026-11-18T10:00:00+08:00',
        'period_label': 'Nov 1 – 30, 2026',
        'is_new': true,
        'note': 'Restock Pizza before Friday',
        'summary': {
          'revenue': '400.00',
          'completed_orders': 4,
          'units_sold': 12,
          'pending_orders': 1,
          'top_product': {'name': 'Pizza', 'units': 12},
          'low_stock': ['Pizza'],
          'expiring': ['Cheese Pizza'],
        },
      },
      {
        'id': 11,
        'shared_at': '2026-11-10T09:00:00+08:00',
        'period_label': 'Oct 1 – 31, 2026',
        'is_new': false,
        'note': 'Earlier note from admin',
        'summary': {
          'revenue': '250.00',
          'completed_orders': 2,
          'units_sold': 5,
          'pending_orders': 0,
        },
      },
    ];

    await tester.pumpWidget(wrap(data));
    await tester.pumpAndSettle();

    final card = find.byKey(const ValueKey('seller-admin-insights-card'));
    expect(card, findsOneWidget);
    expect(find.text('From CampusHub admin'), findsOneWidget);
    expect(find.text('New'), findsOneWidget);
    expect(find.text('Shared Nov 18 · Nov 1 – 30, 2026'), findsOneWidget);
    expect(find.text('₱400.00'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('Top product: Pizza · 12 sold'), findsOneWidget);
    expect(find.text('Low stock: Pizza'), findsOneWidget);
    expect(find.text('Expiring soon: Cheese Pizza'), findsOneWidget);
    expect(find.text('"Restock Pizza before Friday"'), findsOneWidget);

    expect(find.text('"Earlier note from admin"'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('seller-admin-insights-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('"Earlier note from admin"'), findsOneWidget);
    expect(find.text('Shared Nov 10 · Oct 1 – 31, 2026'), findsOneWidget);
  });
}
