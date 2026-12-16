part of '../../screens/cart_screen.dart';

/// Presentation state for [_CartBulkCheckoutScreen]. Django remains authoritative.
class _CartBulkCheckoutScreenController extends CampusScreenController {
  _CartBulkCheckoutScreenController(this._readWidget);
  final _CartBulkCheckoutScreen Function() _readWidget;
  _CartBulkCheckoutScreen get widget => _readWidget();
  bool _showPlacedOrders = false;
  bool _showUncertain = false;
  String? _submitError;
  final Map<int, Map<String, dynamic>> _placedOrders = {};
  bool _isPlacing = false;
  String _fulfillmentMethod = 'pickup';
  String _deliveryDestination = '';
  String _meetupMessage = '';
  bool _chatNoticeNeeded = false;
  String _checkoutKey = OrderService.requestKey();
  final Map<int, Map<String, dynamic>> _submittedOrders = {};
  late final List<CartItem> _items = List.of(widget.items);
}
