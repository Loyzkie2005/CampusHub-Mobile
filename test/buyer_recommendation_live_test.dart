// Opt-in real HTTP integration against Django's isolated live server.
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'package:campushub/module_app/config/api_config.dart';
import 'package:campushub/module_app/services/product_service.dart';
import 'package:campushub/module_app/services/search_history_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _IsolatedClient extends http.BaseClient {
  _IsolatedClient(this.origin);
  final String origin;
  final _client = IOClient(HttpClient());
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (request.url.origin != origin) {
      throw StateError('Only isolated live server requests permitted');
    }
    return _client.send(request);
  }

  @override
  void close() => _client.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // This opt-in test uses real loopback HTTP, not Flutter mock HTTP.
  HttpOverrides.global = null;
  final raw = Platform.environment['CAMPUSHUB_ISOLATED_RECOMMENDATION_FIXTURE'];
  test(
    'two actual Flutter clients receive different live personalized feeds',
    () async {
      final cfg = jsonDecode(raw!) as Map<String, dynamic>;
      final base = cfg['base'] as String;
      expect(Uri.parse(base).host, 'localhost');
      ApiConfig.recordWorkingBaseUrl(base);
      for (final key in ['a', 'b']) {
        final buyer = cfg[key] as Map<String, dynamic>;
        final id = buyer['id'] as int;
        final term = key == 'a' ? 'chocolate' : 'siomai';
        SharedPreferences.setMockInitialValues({
          'campushub_logged_user': jsonEncode({'id': id, 'role': 'User'}),
          'campushub_chat_token': buyer['token'],
          'campushub_search_history_$id': [term],
        });
        await http.runWithClient(() async {
          final personal = await ProductService.fetchRecommendedFeed(
            userId: id,
          );
          expect(personal.personalized, isTrue);
          expect(
            personal.products.map((p) => p.id),
            contains(buyer['related']),
          );
          final repeat = await ProductService.fetchRecommendedFeed(
            userId: id,
            feed: 'buy_again',
          );
          expect(repeat.products.map((p) => p.id), [buyer['seed']]);
          final before = personal.products.map((p) => p.name).toList();
          await SearchHistoryService.instance.clearSearches();
          final after = await ProductService.fetchRecommendedFeed(userId: id);
          expect(after.personalized, isTrue);
          expect(after.products.first.id, buyer['related']);
          developer.log(
            'Buyer $key live search feed: ${before.join(', ')}; '
            'paid-only after clear: ${after.products.map((p) => p.name).join(', ')}',
            name: 'campushub.recommendation.integration',
          );
        }, () => _IsolatedClient(base));
      }
    },
    skip: raw == null ? 'Requires isolated Django live-server fixture' : false,
  );
}
