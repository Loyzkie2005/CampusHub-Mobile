import 'dart:convert';
import 'package:campushub/module_app/controllers/cart_controller.dart';
import 'package:campushub/module_app/models/product_customization.dart';
import 'package:campushub/module_app/services/buyer_recommendation_signals.dart';
import 'package:campushub/module_app/services/product_service.dart';
import 'package:campushub/module_app/services/search_history_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'actual successful cart add records intent but denied add does not',
    () async {
      SharedPreferences.setMockInitialValues({
        'campushub_logged_user': jsonEncode({'id': 73, 'role': 'User'}),
        'campushub_chat_token': 'token-73',
      });
      final cart = CartController();
      Future<void> add(int id) => cart.addFromProduct(
        productId: id,
        productName: 'Fixture',
        imageUrl: '',
        category: 'Snacks',
        sellerName: 'Seller',
        sellerContact: '',
        basePrice: 20,
        selection: const BuySelection(
          quantity: 1,
          selections: [],
          summary: '',
          unitPrice: 20,
          maxQuantity: 5,
        ),
      );
      await http.runWithClient(
        () async {
          await add(7);
          await expectLater(add(8), throwsA(isA<ProductLoadException>()));
        },
        () => MockClient((request) async {
          final body = jsonDecode(request.body);
          expect(body['intent'], 'cart');
          expect(body['user_id'], 73);
          return body['product_id'] == 7
              ? http.Response(
                  jsonEncode({'allowed': true, 'product_id': 7}),
                  200,
                )
              : http.Response(jsonEncode({'error': 'Not allowed'}), 403);
        }),
      );
      expect(cart.lineCount, 1);
      expect(await BuyerRecommendationSignals.cartIdsFor(73), [7]);
      expect(await BuyerRecommendationSignals.cartIdsFor(74), isEmpty);
    },
  );

  test(
    'recommendation requests send only current account signals, clearing removes searches',
    () async {
      SharedPreferences.setMockInitialValues({
        'campushub_logged_user': jsonEncode({'id': 73, 'role': 'User'}),
        'campushub_chat_token': 'token-73',
        'campushub_search_history_73': ['chocolate', 'cake'],
        'campushub_search_history_74': ['rice'],
        'campushub_recommendation_cart_74': [
          '99:${DateTime.now().millisecondsSinceEpoch}',
        ],
        'campushub_cart_items': '[{"productId":999}]',
        'campushub_favorite_products:mobile:73': ['id:8'],
      });
      await BuyerRecommendationSignals.recordCart(73, 7);
      await BuyerRecommendationSignals.recordCart(73, 6);
      await BuyerRecommendationSignals.recordCart(73, 7);
      expect(await BuyerRecommendationSignals.cartIdsFor(73), [7, 6]);
      expect(await BuyerRecommendationSignals.cartIdsFor(74), [99]);

      Future<void> verify(List<String> terms) async {
        final feed = await http.runWithClient(
          () => ProductService.fetchRecommendedFeed(userId: 73),
          () => MockClient((request) async {
            expect(request.method, 'POST');
            expect(request.url.queryParameters['user_id'], '73');
            expect(request.url.queryParameters['favorite_ids'], '8');
            expect(request.headers['authorization'], 'Bearer token-73');
            expect(jsonDecode(request.body), {
              'search_terms': terms,
              'cart_ids': [7, 6],
            });
            return http.Response(
              jsonEncode({
                'products': [
                  {'id': 42, 'name': 'Relevant product'},
                ],
                'personalized': true,
                'mode': 'personalized',
              }),
              200,
            );
          }),
        );
        expect(feed.products.single.id, 42);
        expect(feed.personalized, isTrue);
      }

      await verify(['chocolate', 'cake']);
      await SearchHistoryService.instance.removeSearch('cake');
      await verify(['chocolate']);
      await SearchHistoryService.instance.clearSearches();
      await verify([]);
      expect(await SearchHistoryService.instance.searchesFor(74), ['rice']);
    },
  );

  test(
    'cart signals expire and are not inferred from legacy cart storage',
    () async {
      final old = DateTime.now()
          .subtract(const Duration(days: 31))
          .millisecondsSinceEpoch;
      SharedPreferences.setMockInitialValues({
        'campushub_recommendation_cart_73': ['4:$old'],
        'campushub_cart_items': '[{"productId":999}]',
      });
      expect(await BuyerRecommendationSignals.cartIdsFor(73), isEmpty);
      expect(await BuyerRecommendationSignals.cartIdsFor(74), isEmpty);
    },
  );
}
