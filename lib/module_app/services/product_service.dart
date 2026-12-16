import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'seller_application_service.dart';
import '../models/product_item.dart';
import '../session/session_service.dart';
import '../controllers/favorites_controller.dart';
import 'search_history_service.dart';
import 'buyer_recommendation_signals.dart';

class ProductLoadException implements Exception {
  const ProductLoadException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Optional Home feed with the server's recommendation source.
class RecommendedFeed {
  const RecommendedFeed({
    required this.products,
    required this.personalized,
    this.mode = "none",
  });

  final List<ProductItem> products;
  final bool personalized;
  final String mode;
}

/// Category name and expiry flag supplied by the shared Django registry.
class ProductCategory {
  const ProductCategory(this.name, {required this.perishable});
  final String name;
  final bool perishable;
}

/// ML product recommendations and interaction tracking.
class ProductService {
  ProductService._();

  static List<String> get _baseUrls => ApiConfig.serverBaseUrls;

  static const List<ProductCategory> fallbackCategories = [
    ProductCategory('Meals', perishable: true),
    ProductCategory('Snacks', perishable: true),
    ProductCategory('Desserts', perishable: true),
    ProductCategory('Beverages', perishable: true),
    ProductCategory('School Supplies', perishable: false),
    ProductCategory('Books and Reviewers', perishable: false),
    ProductCategory('Clothing and Merch', perishable: false),
    ProductCategory('Accessories', perishable: false),
    ProductCategory('Others', perishable: false),
  ];

  /// Public category registry. Offline and older servers retain the same nine.
  static Future<List<ProductCategory>> fetchCategories({
    http.Client? client,
    List<String>? baseUrls,
    Duration timeout = const Duration(seconds: 3),
  }) async {
    final connection = client ?? http.Client();
    try {
      for (final baseUrl in baseUrls ?? _baseUrls) {
        try {
          final response = await connection
              .get(
                Uri.parse('$baseUrl/api/products/categories/'),
                headers: const {'Accept': 'application/json'},
              )
              .timeout(timeout);
          if (response.statusCode != 200) continue;
          final body = jsonDecode(response.body);
          if (body is! List || body.isEmpty) continue;
          final categories = <ProductCategory>[];
          for (final row in body) {
            if (row is! Map ||
                row['name'] is! String ||
                (row['name'] as String).trim().isEmpty ||
                row['perishable'] is! bool) {
              throw const FormatException('Unreadable category definition');
            }
            categories.add(
              ProductCategory(
                (row['name'] as String).trim(),
                perishable: row['perishable'] as bool,
              ),
            );
          }
          ProductItem.updatePerishableCategories(
            categories
                .where((category) => category.perishable)
                .map((e) => e.name),
          );
          ApiConfig.recordWorkingBaseUrl(baseUrl);
          return List.unmodifiable(categories);
        } catch (_) {
          // Read-only fallback: an unavailable address never blocks the catalog.
        }
      }
      ProductItem.updatePerishableCategories(
        fallbackCategories.where((e) => e.perishable).map((e) => e.name),
      );
      return fallbackCategories;
    } finally {
      if (client == null) connection.close();
    }
  }

  /// Prefer the configured/last working server, then race read-only fallbacks.
  /// One failed host cannot hold the spinner for every old address in sequence.
  static Future<List<ProductItem>> fetchApproved({
    http.Client? client,
    List<String>? baseUrls,
    bool includeOutOfStock = false,
    Duration preferredTimeout = const Duration(seconds: 2),
    Duration fallbackTimeout = const Duration(seconds: 5),
  }) async {
    final urls = baseUrls ?? _baseUrls;
    final connection = client ?? http.Client();
    Future<List<ProductItem>> load(String baseUrl, Duration timeout) async {
      final response = await connection
          .get(
            Uri.parse('$baseUrl/api/products/approved/').replace(
              queryParameters: includeOutOfStock
                  ? {'include_out_of_stock': '1'}
                  : null,
            ),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw const ProductLoadException(
          'The product server returned an error.',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['products'] is! List) {
        throw const FormatException('Invalid product response');
      }
      final products = (decoded['products'] as List)
          .map((row) {
            if (row is! Map) throw const FormatException('Invalid product row');
            return ProductItem.fromJson(Map<String, dynamic>.from(row));
          })
          .toList(growable: false);
      return products;
    }

    try {
      if (urls.isNotEmpty) {
        try {
          final products = await load(urls.first, preferredTimeout);
          ApiConfig.recordWorkingBaseUrl(urls.first);
          return products;
        } catch (_) {
          // A stale cached address must not prevent recovery on another host.
        }
      }
      final remaining = urls.skip(1).toList(growable: false);
      if (remaining.isEmpty) {
        throw const ProductLoadException(connectionMessage);
      }
      final result = Completer<List<ProductItem>>();
      var failures = 0;
      for (final baseUrl in remaining) {
        load(baseUrl, fallbackTimeout).then(
          (products) {
            if (!result.isCompleted) {
              ApiConfig.recordWorkingBaseUrl(baseUrl);
              result.complete(products);
            }
          },
          onError: (Object error, StackTrace stack) {
            failures++;
            if (failures == remaining.length && !result.isCompleted) {
              result.completeError(
                const ProductLoadException(connectionMessage),
              );
            }
          },
        );
      }
      return await result.future;
    } finally {
      // Close this call's client to cancel requests to losing/unreachable hosts.
      if (client == null) connection.close();
    }
  }

  static const connectionMessage = ApiConfig.usesPublicServer
      ? 'Cannot reach CampusHub online. Check your internet connection and retry.'
      : 'Cannot reach the product server. Check that your phone and PC are on '
            'the same Wi-Fi, Django is running on 0.0.0.0:8000, and the app uses '
            'your PC\'s current IP address. Then retry.';

  /// Existing interaction endpoint validates buyer intent without recording it.
  static Future<void> ensureBuyerIntent(int? productId, String intent) async {
    final user = await SessionService.loadUser();
    final token = await SessionService.loadChatToken();
    if (productId == null || user == null || token == null || token.isEmpty) {
      throw const ProductLoadException(
        'Sign in to interact with this product.',
      );
    }
    final response = await http
        .post(
          Uri.parse('${ApiConfig.effectiveBaseUrl}/api/products/interaction/'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'user_id': user.id,
            'product_id': productId,
            'intent': intent,
          }),
        )
        .timeout(const Duration(seconds: 8));
    final data = jsonDecode(response.body);
    if (response.statusCode != 200 ||
        data is! Map ||
        data['allowed'] != true ||
        data['product_id'] != productId) {
      throw ProductLoadException(
        data is Map
            ? '${data['error'] ?? 'Unable to verify this product.'}'
            : 'Unable to verify this product.',
      );
    }
  }

  static Future<http.Response> _recommendationRequest(
    Uri uri,
    Map<String, String> headers,
    int? userId, {
    required bool useBehavior,
  }) async {
    if (useBehavior &&
        userId != null &&
        headers.containsKey('Authorization') &&
        (await SessionService.loadUser())?.id == userId) {
      final searches = await SearchHistoryService.instance.searchesFor(userId);
      final carts = await BuyerRecommendationSignals.cartIdsFor(userId);
      if (searches.isNotEmpty || carts.isNotEmpty) {
        return http
            .post(
              uri,
              headers: {...headers, 'Content-Type': 'application/json'},
              body: jsonEncode({'search_terms': searches, 'cart_ids': carts}),
            )
            .timeout(const Duration(seconds: 6));
      }
    }
    return http.get(uri, headers: headers).timeout(const Duration(seconds: 6));
  }

  /// GET /api/products/recommended/ — scikit-learn TF-IDF recommendations.
  static Future<List<Map<String, dynamic>>> fetchRecommended({
    int? userId,
    int limit = 8,
    int? seedProductId,
    bool personalizedOnly = false,
  }) async {
    final favoriteIds = userId == null || seedProductId != null
        ? <int>[]
        : await FavoritesController.instance.productIdsFor(userId);
    final token = await SessionService.loadChatToken();
    final headers = {
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
    for (final baseUrl in _baseUrls) {
      try {
        final query = <String, String>{
          'limit': '$limit',
          if (userId != null) 'user_id': '$userId',
          if (seedProductId != null) 'product_id': '$seedProductId',
          if (personalizedOnly) 'personalized_only': '1',
          if (favoriteIds.isNotEmpty) 'favorite_ids': favoriteIds.join(','),
        };
        final uri = Uri.parse(
          '$baseUrl/api/products/recommended/',
        ).replace(queryParameters: query);

        final response = await _recommendationRequest(
          uri,
          headers,
          userId,
          useBehavior: seedProductId == null,
        );

        if (response.statusCode >= 200 && response.statusCode < 300) {
          ApiConfig.recordWorkingBaseUrl(baseUrl);
          final decoded = jsonDecode(response.body) as Map<String, dynamic>;
          // An older server may ignore the new flag and return general items.
          if (personalizedOnly &&
              (decoded['personalized_only'] != true ||
                  decoded['personalized'] != true)) {
            return [];
          }
          final rows = decoded['products'] as List<dynamic>? ?? [];
          return rows
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      } catch (_) {}
    }
    return [];
  }

  /// Home can distinguish personal recommendations from popular discovery.
  static Future<RecommendedFeed> fetchRecommendedFeed({
    required int? userId,
    int limit = 8,
    int? seedProductId,
    String feed = 'default',
    bool personalizedOnly = false,
  }) async {
    final favoriteIds =
        userId == null || seedProductId != null || feed != 'default'
        ? <int>[]
        : await FavoritesController.instance.productIdsFor(userId);
    final token = await SessionService.loadChatToken();
    final headers = {
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
    for (final baseUrl in _baseUrls) {
      try {
        final uri = Uri.parse('$baseUrl/api/products/recommended/').replace(
          queryParameters: {
            'limit': '$limit',
            if (userId != null) 'user_id': '$userId',
            if (seedProductId != null) 'product_id': '$seedProductId',
            if (feed != 'default') 'feed': feed,
            if (personalizedOnly) 'personalized_only': '1',
            if (favoriteIds.isNotEmpty) 'favorite_ids': favoriteIds.join(','),
          },
        );
        final response = await _recommendationRequest(
          uri,
          headers,
          userId,
          useBehavior: seedProductId == null && feed == 'default',
        );
        if (response.statusCode < 200 || response.statusCode >= 300) continue;
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        if (personalizedOnly &&
            (decoded['personalized_only'] != true ||
                decoded['personalized'] != true)) {
          return const RecommendedFeed(products: [], personalized: false);
        }
        if (feed != 'default' &&
            (decoded['feed'] != feed || decoded['mode'] != feed)) {
          return const RecommendedFeed(products: [], personalized: false);
        }
        final rows = decoded['products'] as List;
        final result = RecommendedFeed(
          products: rows
              .map(
                (row) =>
                    ProductItem.fromJson(Map<String, dynamic>.from(row as Map)),
              )
              .toList(growable: false),
          personalized: decoded['personalized'] == true,
          mode: decoded['mode'] is String ? decoded['mode'] as String : 'none',
        );
        ApiConfig.recordWorkingBaseUrl(baseUrl);
        return result;
      } catch (_) {
        // Optional data: try the next configured host before hiding the section.
      }
    }
    return const RecommendedFeed(products: [], personalized: false);
  }

  /// No general-catalog fallback: only the existing account's interaction seeds.
  static Future<List<ProductItem>> fetchSearchRecommendations() async {
    final user = await SessionService.loadUser();
    if (user == null) return [];
    final rows = await fetchRecommended(
      userId: user.id,
      personalizedOnly: true,
    );
    return rows.map(ProductItem.fromJson).toList(growable: false);
  }

  /// POST /api/products/interaction/ — record view/click for ML training.
  static Future<void> trackInteraction({
    required int userId,
    required int productId,
    String interactionType = 'view',
  }) async {
    final token = await SessionService.loadChatToken();
    if (token == null || token.isEmpty) return;
    for (final baseUrl in _baseUrls) {
      try {
        final response = await http
            .post(
              Uri.parse('$baseUrl/api/products/interaction/'),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode({
                'user_id': userId,
                'product_id': productId,
                'interaction_type': interactionType,
              }),
            )
            .timeout(const Duration(seconds: 4));
        if (response.statusCode >= 200 && response.statusCode < 300) {
          BuyerRecommendationSignals.changed(userId);
          return;
        }
        if (response.statusCode >= 400 && response.statusCode < 500) return;
      } catch (_) {}
    }
  }

  /// POST /api/seller/products/submit/ — seller listing with optional expiry, threshold, and tags.
  static Future<Map<String, dynamic>> submitProduct({
    required String name,
    required String price,
    required String category,
    required int stock,
    String inventoryMethod = 'simple',
    List<Map<String, dynamic>>? initialBatches,
    List<Map<String, dynamic>> customizationOptions = const [],
    int? lowStockThreshold,
    String? tags,
    String description = '',
    String? expiryDate,
    String imageUrl = '',
    List<String> images = const [],
    // Blank = follow the seller's default pickup spot.
    String pickupSpot = '',
  }) async {
    final result = await const SellerApplicationService().createProduct({
      'name': name,
      'price': price,
      'category': category,
      'stock': stock,
      'inventory_method': inventoryMethod,
      'customization_enabled': customizationOptions.isNotEmpty,
      'customization_options': customizationOptions,
      'pickup_spot': pickupSpot,
      'initial_batches': ?initialBatches,
      'low_stock_threshold': ?lowStockThreshold,
      if (tags != null && tags.trim().isNotEmpty) 'tags': tags.trim(),
      'description': description,
      'expiry_date': ?expiryDate,
      if (images.isNotEmpty)
        'images': images
      else if (imageUrl.isNotEmpty)
        'image_url': imageUrl,
    });
    final product = result['product'];
    if (initialBatches != null &&
        result['initial_batches_saved'] != initialBatches.length) {
      throw const SellerApplicationException(
        'The server did not confirm the batch records. Check My Products before trying again.',
      );
    }
    if (product is! Map<String, dynamic>) {
      throw const SellerApplicationException(
        'Unable to confirm submission. Check My Products before trying again.',
      );
    }
    return product;
  }
}
