part of '../../screens/cart_screen.dart';

/// Presentation state for [_CartBulkCheckoutScreen]. Django remains authoritative.
class _CartBulkCheckoutScreenController extends CampusScreenController {
  _CartBulkCheckoutScreenController(this._readWidget);
  final _CartBulkCheckoutScreen Function() _readWidget;
  _CartBulkCheckoutScreen get widget => _readWidget();
  bool _showPlacedOrders = false;
  bool _showUncertain = false;
  bool _keysMayHaveOrders = false;
  String? _submitError;
  final Map<int, Map<String, dynamic>> _placedOrders = {};
  bool _isPlacing = false;
  String _fulfillmentMethod = 'pickup';
  String _deliveryDestination = '';
  String _meetupMessage = '';
  bool _chatNoticeNeeded = false;
  final Map<int, String> _requestKeys = {};
  final Map<int, Map<String, dynamic>> _submittedOrders = {};
  final Set<int> _confirmedOrders = {};
  late final List<CartItem> _items = List.of(widget.items);
}
