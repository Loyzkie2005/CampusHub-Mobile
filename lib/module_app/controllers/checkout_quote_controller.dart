import 'package:get/get.dart';
import 'session_controller.dart';
import '../services/order_service.dart';

/// A quote never reserves stock. Django checks again inside the order transaction.
class CheckoutQuoteController extends GetxController {
  bool loading = true;
  String? error;
  Map<int, int> availableQuantities = {};
  List<Map<String, dynamic>> quotes = [];
  int _generation = 0;
  bool _disposed = false;
  bool get ready => !loading && error == null && quotes.isNotEmpty;
  bool get deliverySupported =>
      ready && quotes.every((row) => row['delivery_supported'] == true);
  double get subtotal =>
      quotes.fold(0, (sum, row) => sum + double.parse('${row['subtotal']}'));

  Future<void> refreshQuotes(List<Map<String, dynamic>> items) async {
    final generation = ++_generation;
    loading = true;
    error = null;
    availableQuantities = {};
    update();
    try {
      if (await SessionController.instance.loadUser() == null) {
        throw Exception('Sign in before checkout.');
      }
      final result = await OrderService.quote(items);
      if (_disposed || generation != _generation) return;
      quotes = result;
    } catch (failure) {
      if (_disposed || generation != _generation) return;
      error = failure.toString().replaceFirst('Exception: ', '');
      if (failure is CheckoutQuoteFailure) {
        availableQuantities = failure.availableQuantities;
      }
      quotes = [];
    }
    if (_disposed || generation != _generation) return;
    loading = false;
    update();
  }

  static bool validLocation(String value) =>
      value.trim().length >= 5 &&
      value.trim().length <= 500 &&
      RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(value);
  bool canSubmit(String method, String location) =>
      ready &&
      (method == 'pickup' ||
          (method == 'seller_delivery' &&
              deliverySupported &&
              validLocation(location)));

  @override
  void onClose() {
    _disposed = true;
    super.onClose();
  }

  @override
  void dispose() {
    onDelete();
    super.dispose();
  }
}
