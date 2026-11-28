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
          return _uncertain;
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
    } on TimeoutException {
      // The request may have reached the server and committed.
      return _uncertain;
    } on http.ClientException {
      // http >= 1.1 throws socket failures as a ClientException that also
      // implements SocketException, so this covers both without dart:io (web).
      return _uncertain;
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
      return _uncertain;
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
