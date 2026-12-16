import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../session/session_service.dart';

class OrderSubmission {
  const OrderSubmission({
    this.confirmed = false,
    this.uncertain = false,
    this.message = '',
    this.order,
  });
  final bool confirmed, uncertain;
  final String message;
  final Map<String, dynamic>? order;
}

class CartSubmission {
  const CartSubmission({
    this.orders = const [],
    this.uncertain = false,
    this.message = '',
  });

  final List<Map<String, dynamic>> orders;
  final bool uncertain;
  final String message;
}

/// Stock metadata is optional; an error without it never invents availability.
class CheckoutQuoteFailure implements Exception {
  const CheckoutQuoteFailure(this.message, this.availableQuantities);
  final String message;
  final Map<int, int> availableQuantities;
  @override
  String toString() => message;
}

class OrderService {
  OrderService._();

  static const String _historyKey = 'campushub_order_history';
  static String requestKey() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  static Future<bool> placeOrder({
    required Map<String, dynamic> order,
    String? operationKey,
  }) async {
    return (await submitOrder(
      order: order,
      operationKey: operationKey,
    )).confirmed;
  }

  static Future<List<Map<String, dynamic>>> quote(
    List<Map<String, dynamic>> items,
  ) async {
    final token = await SessionService.loadChatToken();
    if (token == null || token.isEmpty) {
      throw Exception('Sign in before checkout.');
    }
    final response = await http
        .post(
          Uri.parse('${ApiConfig.effectiveBaseUrl}/api/orders/quote/'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({'items': items}),
        )
        .timeout(const Duration(seconds: 10));
    final data = jsonDecode(response.body);
    if (response.statusCode != 200 || data is! Map || data['items'] is! List) {
      final available = <int, int>{};
      void readStock(Map row, [int? fallback]) {
        final id = int.tryParse('${row['product_id']}') ?? fallback;
        final stock = int.tryParse('${row['available']}');
        if (id != null && stock != null && stock >= 0) {
          // A product-level error cannot distinguish that product's variants.
          if (items
                  .where((item) => int.tryParse('${item['product_id']}') == id)
                  .length !=
              1) {
            return;
          }
          available[id] = stock;
        }
      }

      if (data is Map) {
        readStock(
          data,
          items.length == 1
              ? int.tryParse('${items.single['product_id']}')
              : null,
        );
        if (data['items'] is List) {
          for (final row in (data['items'] as List).whereType<Map>()) {
            readStock(row);
          }
        }
      }
      throw CheckoutQuoteFailure(
        data is Map
            ? '${data['error'] ?? 'Unable to check checkout.'}'
            : 'Unable to check checkout.',
        available,
      );
    }
    final rows = (data['items'] as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
    if (rows.length != items.length) {
      throw Exception('Incomplete checkout pricing. Retry.');
    }
    for (var i = 0; i < rows.length; i++) {
      final price = double.tryParse('${rows[i]['unit_price']}');
      final total = double.tryParse('${rows[i]['total']}');
      final subtotal = double.tryParse('${rows[i]['subtotal']}');
      if (rows[i]['product_id'] != items[i]['product_id'] ||
          rows[i]['quantity'] != items[i]['quantity'] ||
          price == null ||
          !price.isFinite ||
          price < 0 ||
          total == null ||
          !total.isFinite ||
          total < 0 ||
          subtotal == null ||
          !subtotal.isFinite ||
          subtotal < 0 ||
          (subtotal - price * (items[i]['quantity'] as int)).abs() > .005 ||
          (total - subtotal).abs() > .005 ||
          double.tryParse('${rows[i]['delivery_fee']}') != 0) {
        throw Exception('Unable to verify the final payable amount.');
      }
    }
    return rows;
  }

  /// Slow campus Wi-Fi/servers can take ~10 s; only give up after this.
  static const Duration submitTimeout = Duration(seconds: 20);

  static const String uncertainMessage =
      'Your connection was interrupted. The order may already be placed, '
      'so check before trying again.';

  static const OrderSubmission _uncertain = OrderSubmission(
    uncertain: true,
    message: uncertainMessage,
  );

  /// Decodes JSON only when the server says it is JSON. A missing header is
  /// still tried (test doubles omit it); anything else is a FormatException.
  static Object? _decodeJson(http.Response response) {
    final type = response.headers['content-type'];
    if (type != null && !type.toLowerCase().contains('json')) {
      throw FormatException('Expected JSON but received "$type".');
    }
    return jsonDecode(response.body);
  }

  static String _bodyPreview(http.Response response) {
    final body = response.body;
    return body.length > 300 ? body.substring(0, 300) : body;
  }

  /// Place the entire cart in one transaction. Retry uncertainty with the
  /// original payload and key so every returned order belongs to that checkout.
  static Future<CartSubmission> submitCart({
    required List<Map<String, dynamic>> items,
    required String operationKey,
  }) async {
    final token = await SessionService.loadChatToken();
    final baseUrl = ApiConfig.effectiveBaseUrl;
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/orders/checkout/'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Idempotency-Key': operationKey,
              if (token != null && token.isNotEmpty)
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'items': items}),
          )
          .timeout(submitTimeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = _decodeJson(response);
        final orders = data is Map ? data['orders'] : null;
        if (data is! Map ||
            data['checkout_id'] == null ||
            orders is! List ||
            orders.length != items.length ||
            orders.any((order) => order is! Map || order['id'] == null)) {
          return const CartSubmission(
            uncertain: true,
            message: 'The server could not confirm all checkout orders.',
          );
        }
        final saved = orders
            .map((order) => Map<String, dynamic>.from(order as Map))
            .toList();
        ApiConfig.recordWorkingBaseUrl(baseUrl);
        for (final order in saved) {
          try {
            await saveOrderHistory(order);
          } catch (_) {
            // The server already confirmed the checkout.
          }
        }
        return CartSubmission(orders: saved);
      }
      final uncertain =
          response.statusCode >= 500 ||
          response.statusCode == 408 ||
          response.statusCode == 429;
      try {
        final data = _decodeJson(response);
        return CartSubmission(
          uncertain: uncertain,
          message: data is Map
              ? '${data['error'] ?? 'Unable to place this checkout.'}'
              : 'Unable to place this checkout.',
        );
      } on FormatException {
        return CartSubmission(
          uncertain: uncertain,
          message:
              'Unable to place this checkout (HTTP ${response.statusCode}).',
        );
      }
    } catch (_) {
      return const CartSubmission(
        uncertain: true,
        message:
            'Checkout could not be confirmed. Try again to check the same submission.',
      );
    }
  }

  /// Retry an uncertain result ONLY with the same [operationKey]: the backend
  /// returns the existing order for a repeated buyer + key.
  static Future<OrderSubmission> submitOrder({
    required Map<String, dynamic> order,
    String? operationKey,
  }) async {
    final key = operationKey ?? requestKey();
    final token = await SessionService.loadChatToken();
    final baseUrl = ApiConfig.effectiveBaseUrl;
    http.Response? response;
    try {
      response = await http
          .post(
            Uri.parse('$baseUrl/api/orders/'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Idempotency-Key': key,
              if (token != null && token.isNotEmpty)
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(order),
          )
          .timeout(submitTimeout);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = _decodeJson(response);
        if (decoded is! Map ||
            decoded['order'] is! Map ||
            decoded['order']['id'] == null) {
          // 2xx means the order may exist; only a same-key retry is safe.
          return const OrderSubmission(
            uncertain: true,
            message: 'Server returned 2xx without order details.',
          );
        }
        ApiConfig.recordWorkingBaseUrl(baseUrl);
        final saved = Map<String, dynamic>.from(decoded['order'] as Map);
        try {
          await saveOrderHistory(saved);
        } catch (_) {
          /* API already confirmed creation. */
        }
        return OrderSubmission(confirmed: true, order: saved);
      }
      final data = _decodeJson(response);
      return OrderSubmission(
        uncertain:
            response.statusCode >= 500 ||
            response.statusCode == 408 ||
            response.statusCode == 429,
        message: data is Map
            ? '${data['error'] ?? 'Unable to place this order.'}'
            : 'Unable to place this order.',
      );
    } on TimeoutException catch (error) {
      // The request may have reached the server and committed.
      debugPrint('Order submit timed out ($baseUrl/api/orders/): $error');
      return OrderSubmission(
        uncertain: true,
        message: 'Timed out waiting for $baseUrl/api/orders/.',
      );
    } on http.ClientException catch (error) {
      // http >= 1.1 throws socket failures as a ClientException that also
      // implements SocketException, so this covers both without dart:io (web).
      debugPrint(
        'Order submit connection error ($baseUrl/api/orders/): $error',
      );
      return OrderSubmission(
        uncertain: true,
        message: 'Connection error ($baseUrl): $error',
      );
    } on FormatException catch (error, stack) {
      final failed = response;
      if (failed == null) {
        debugPrint('Order submit failed before sending: $error\n$stack');
        return _uncertain;
      }
      debugPrint(
        'Order submit: non-JSON response (HTTP ${failed.statusCode}): '
        '${_bodyPreview(failed)}',
      );
      if (failed.statusCode >= 200 && failed.statusCode < 300) {
        return _uncertain;
      }
      return OrderSubmission(
        message: 'Server error (${failed.statusCode}). Try again later.',
      );
    } catch (error, stack) {
      debugPrint('Order submit failed: $error\n$stack');
      return OrderSubmission(uncertain: true, message: 'Order error: $error');
    }
  }

  static Future<void> saveOrderHistory(Map<String, dynamic> order) async {
    final prefs = await SharedPreferences.getInstance();
    final history = await loadOrderHistory();
    history.insert(0, {
      ...order,
      'created_at': DateTime.now().toIso8601String(),
    });
    await prefs.setString(_historyKey, jsonEncode(history.take(30).toList()));
  }

  static Future<List<Map<String, dynamic>>> loadOrderHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_historyKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((row) => row.map((key, value) => MapEntry('$key', value)))
          .toList(growable: false);
    } catch (_) {
      return [];
    }
  }

  /// Fetches all orders strictly for the currently authenticated buyer
  /// from GET /api/orders/, ordered newest first.
  static Future<List<Map<String, dynamic>>> fetchOrders({
    http.Client? client,
    List<String>? baseUrls,
    Duration preferredTimeout = const Duration(seconds: 3),
    Duration fallbackTimeout = const Duration(seconds: 5),
  }) async {
    final user = await SessionService.loadUser();
    final token = await SessionService.loadChatToken();
    if (user == null || token == null || token.isEmpty) {
      return const [];
    }
    final urls = baseUrls ?? ApiConfig.serverBaseUrls;
    final connection = client ?? http.Client();

    Future<List<Map<String, dynamic>>> load(
      String baseUrl,
      Duration timeout,
    ) async {
      final response = await connection
          .get(
            Uri.parse('$baseUrl/api/orders/'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(timeout);
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const FormatException(
          'Please sign in again to view your orders.',
        );
      }
      if (response.statusCode != 200) {
        throw Exception('Server returned HTTP ${response.statusCode}');
      }
      final decoded = _decodeJson(response);
      if (decoded is! Map || decoded['orders'] is! List) {
        throw const FormatException('Invalid orders response');
      }
      final rows = (decoded['orders'] as List)
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .where((row) {
            final buyerId = int.tryParse('${row['buyer_user_id'] ?? ''}');
            return buyerId == null || buyerId == user.id;
          })
          .toList();
      rows.sort((a, b) {
        final da = DateTime.tryParse('${a['created_at'] ?? ''}');
        final db = DateTime.tryParse('${b['created_at'] ?? ''}');
        if (da != null && db != null) {
          final cmp = db.compareTo(da);
          if (cmp != 0) return cmp;
        } else if (db != null) {
          return 1;
        } else if (da != null) {
          return -1;
        }
        final ia = int.tryParse('${a['id'] ?? ''}') ?? 0;
        final ib = int.tryParse('${b['id'] ?? ''}') ?? 0;
        return ib.compareTo(ia);
      });
      return List.unmodifiable(rows);
    }

    try {
      if (urls.isNotEmpty) {
        try {
          final orders = await load(urls.first, preferredTimeout);
          ApiConfig.recordWorkingBaseUrl(urls.first);
          return orders;
        } on FormatException catch (error) {
          throw Exception(error.message);
        } catch (_) {
          // Try remaining known server hosts before failing.
        }
      }
      final remaining = urls.skip(1).toList(growable: false);
      if (remaining.isEmpty) {
        throw Exception('Unable to load your purchases.');
      }
      final result = Completer<List<Map<String, dynamic>>>();
      var failures = 0;
      for (final baseUrl in remaining) {
        load(baseUrl, fallbackTimeout).then(
          (orders) {
            if (!result.isCompleted) {
              ApiConfig.recordWorkingBaseUrl(baseUrl);
              result.complete(orders);
            }
          },
          onError: (Object error, StackTrace stack) {
            if (error is FormatException && !result.isCompleted) {
              result.completeError(Exception(error.message));
              return;
            }
            failures++;
            if (failures == remaining.length && !result.isCompleted) {
              result.completeError(Exception('Unable to load your purchases.'));
            }
          },
        );
      }
      return await result.future;
    } finally {
      if (client == null) connection.close();
    }
  }

  /// Buyer confirms receipt via `POST /api/orders/<id>/received/` (photo optional).
  static Future<Map<String, dynamic>> markReceived(
    int orderId, {
    List<int>? photo,
  }) async {
    final token = await SessionService.loadChatToken();
    if (token == null || token.isEmpty) {
      throw Exception('Please log in again to confirm this order.');
    }
    final request =
        http.MultipartRequest(
            'POST',
            Uri.parse(
              '${ApiConfig.effectiveBaseUrl}/api/orders/$orderId/received/',
            ),
          )
          ..headers['Authorization'] = 'Bearer $token'
          ..headers['Accept'] = 'application/json';
    if (photo != null) {
      request.files.add(
        http.MultipartFile.fromBytes('photo', photo, filename: 'received.jpg'),
      );
    }
    final client = http.Client();
    try {
      final response = await (() async => http.Response.fromStream(
        await client.send(request),
      ))().timeout(const Duration(seconds: 40));
      final decoded = _decodeJson(response);
      if (response.statusCode == 200 &&
          decoded is Map &&
          decoded['order'] is Map) {
        return Map<String, dynamic>.from(decoded['order'] as Map);
      }
      throw Exception(
        decoded is Map
            ? '${decoded['error'] ?? 'Unable to confirm this order.'}'
            : 'Unable to confirm this order.',
      );
    } finally {
      client.close();
    }
  }

  /// Buyer rates a received order via `POST /api/orders/<id>/rate/`.
  static Future<void> rateOrder(int orderId, int stars, String comment) async {
    final token = await SessionService.loadChatToken();
    if (token == null || token.isEmpty) {
      throw Exception('Please log in again to rate this order.');
    }
    final response = await http
        .post(
          Uri.parse('${ApiConfig.effectiveBaseUrl}/api/orders/$orderId/rate/'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({'stars': stars, 'comment': comment}),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode == 200) return;
    final decoded = _decodeJson(response);
    throw Exception(
      decoded is Map
          ? '${decoded['error'] ?? 'Unable to save your rating.'}'
          : 'Unable to save your rating.',
    );
  }

  /// Cancels a buyer's own pending order via `POST /api/orders/<id>/cancel/`.
  static Future<Map<String, dynamic>> cancelOrder(
    int orderId, {
    String? reason,
    http.Client? client,
    String? baseUrl,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final token = await SessionService.loadChatToken();
    if (token == null || token.isEmpty) {
      throw Exception('Please log in again to cancel this order.');
    }
    final connection = client ?? http.Client();
    final targetBase = baseUrl ?? ApiConfig.effectiveBaseUrl;
    final trimmed = reason?.trim() ?? '';
    try {
      final response = await connection
          .post(
            Uri.parse('$targetBase/api/orders/$orderId/cancel/'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              if (trimmed.isNotEmpty) 'cancellation_reason': trimmed,
            }),
          )
          .timeout(timeout);
      final decoded = _decodeJson(response);
      if (response.statusCode == 200 &&
          decoded is Map &&
          decoded['order'] is Map) {
        ApiConfig.recordWorkingBaseUrl(targetBase);
        return Map<String, dynamic>.from(decoded['order'] as Map);
      }
      final message = decoded is Map
          ? '${decoded['error'] ?? 'Unable to cancel order.'}'
          : 'Unable to cancel order.';
      throw Exception(message);
    } finally {
      if (client == null) connection.close();
    }
  }

  /// Fetches completed orders strictly for the currently authenticated buyer
  /// from GET /api/orders/; returns empty when signed out or unavailable.
  static Future<List<Map<String, dynamic>>> fetchCompletedOrders({
    http.Client? client,
    List<String>? baseUrls,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final user = await SessionService.loadUser();
    final token = await SessionService.loadChatToken();
    if (user == null || token == null || token.isEmpty) {
      return const [];
    }
    final connection = client ?? http.Client();
    try {
      for (final baseUrl in baseUrls ?? ApiConfig.serverBaseUrls) {
        try {
          final response = await connection
              .get(
                Uri.parse('$baseUrl/api/orders/'),
                headers: {
                  'Accept': 'application/json',
                  'Authorization': 'Bearer $token',
                },
              )
              .timeout(timeout);
          if (response.statusCode != 200) continue;
          final decoded = _decodeJson(response);
          if (decoded is! Map || decoded['orders'] is! List) continue;
          ApiConfig.recordWorkingBaseUrl(baseUrl);
          final rows = (decoded['orders'] as List).whereType<Map>();
          return rows
              .map((row) => Map<String, dynamic>.from(row))
              .where((row) {
                final status = '${row['status'] ?? ''}'.trim().toLowerCase();
                if (status != 'completed') return false;
                final buyerId = int.tryParse('${row['buyer_user_id'] ?? ''}');
                return buyerId == null || buyerId == user.id;
              })
              .toList(growable: false);
        } catch (_) {
          // Optional personalization signal: never block search on failure.
        }
      }
    } finally {
      if (client == null) connection.close();
    }
    return const [];
  }
}
