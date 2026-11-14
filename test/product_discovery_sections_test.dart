import 'dart:convert';

import 'package:campushub/module_app/screens/products_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Favorites keeps every saved product in one grid', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'campushub_favorite_products': [for (var id = 1; id <= 6; id++) 'id:$id'],
    });
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: ProductsScreen(favoritesOnly: true)),
        );
        await tester.pumpAndSettle();
        expect(find.text('Popular Products'), findsNothing);
        expect(find.byType(GridView), findsOneWidget);
        final grid = tester.widget<GridView>(find.byType(GridView));
        expect(grid.childrenDelegate.estimatedChildCount, 6);
        await tester.scrollUntilVisible(
          find.text('Favorite fixture 6'),
          250,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(find.text('Favorite fixture 6'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
      () => MockClient((request) async {
        if (request.url.path != '/api/products/approved/') {
          return http.Response('{}', 404);
        }
        return http.Response(
          jsonEncode({
            'products': [
              for (var id = 1; id <= 6; id++)
                {
                  'id': id,
                  'name': 'Favorite fixture $id',
                  'price': '25',
                  'stock': 10,
                },
            ],
          }),
          200,
        );
      }),
    );
  });
}
