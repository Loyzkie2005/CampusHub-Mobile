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
      'campushub_favorite_products:guest': [
        for (var id = 1; id <= 6; id++) 'id:$id',
      ],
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

  testWidgets(
    'ProductsScreen quietly refreshes new approvals, ignores offline failures, pauses in background, and stops on dispose',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      var calls = 0;
      var offline = false;
      var rows = [
        {'id': 1, 'name': 'Initial Snack', 'price': '25.00', 'stock': 10},
      ];
      await http.runWithClient(
        () async {
          await tester.pumpWidget(const MaterialApp(home: ProductsScreen()));
          await tester.pumpAndSettle();
          expect(calls, 1);
          expect(find.text('Initial Snack'), findsOneWidget);

          // Unchanged poll after 15s: no spinner, list intact.
          await tester.pump(const Duration(seconds: 15));
          expect(calls, 2);
          expect(find.byType(CircularProgressIndicator), findsNothing);

          // New approval arrives on the next 15s poll without spinner.
          rows = [
            ...rows,
            {'id': 2, 'name': 'Fresh Approval', 'price': '40.00', 'stock': 8},
          ];
          await tester.pump(const Duration(seconds: 15));
          expect(find.byType(CircularProgressIndicator), findsNothing);
          await tester.pumpAndSettle();
          expect(calls, 3);
          expect(find.text('Fresh Approval'), findsOneWidget);

          // Server offline during quiet poll keeps existing list and shows no error card.
          offline = true;
          await tester.pump(const Duration(seconds: 15));
          await tester.pumpAndSettle();
          final callsAfterOffline = calls;
          expect(callsAfterOffline, greaterThan(3));
          expect(find.text('Fresh Approval'), findsOneWidget);
          expect(find.text('Unable to load products'), findsNothing);

          // Background pauses polling; resuming refreshes immediately.
          offline = false;
          rows = [
            ...rows,
            {'id': 3, 'name': 'Resumed Snack', 'price': '30.00', 'stock': 5},
          ];
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.paused,
          );
          await tester.pump(const Duration(seconds: 30));
          expect(calls, callsAfterOffline);

          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await tester.pumpAndSettle();
          expect(calls, callsAfterOffline + 1);
          expect(find.text('Resumed Snack'), findsOneWidget);

          // Leaving screen cancels timer cleanly.
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 30));
          expect(calls, callsAfterOffline + 1);
          expect(tester.takeException(), isNull);
        },
        () => MockClient((request) async {
          if (request.url.path != '/api/products/approved/') {
            return http.Response('{}', 404);
          }
          calls++;
          if (offline) return http.Response('Service unavailable', 503);
          return http.Response(jsonEncode({'products': rows}), 200);
        }),
      );
    },
  );
}
