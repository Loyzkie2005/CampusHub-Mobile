part of '../../screens/checkout_screen.dart';

/// Presentation state for [CheckoutScreen]. Django remains authoritative.
class CheckoutScreenController extends CampusScreenController {
  CheckoutScreenController(this._readWidget);
  final CheckoutScreen Function() _readWidget;
  CheckoutScreen get widget => _readWidget();
  bool _showPlacedOrders = false;
  bool _showUncertain = false;
  bool _keyMayHaveOrder = false;
  String? _submitError;
  Map<String, dynamic>? _placedOrder;
  bool _isPlacing = false;
  String _fulfillmentMethod = 'pickup';
  String _deliveryDestination = '';
  String _meetupMessage = '';
  bool _chatNoticeNeeded = false;
  String _requestKey = OrderService.requestKey();
  Map<String, dynamic>? _submittedOrder;
  late int _quantity = widget.selection.quantity;
  late int? _maxQuantity = widget.selection.maxQuantity;
  late List<OrderSummaryLineItem> _lineItems = [
    OrderSummaryLineItem(
      productName: widget.productName,
      sellerName: widget.sellerName,
      sellerRef: widget.sellerRef,
      pickupSpot: widget.pickupSpot,
      imageUrl: widget.imageUrl,
      quantity: _quantity,
      unitPrice: widget.selection.unitPrice,
      selections: widget.selection.selections,
      maxQuantity: _maxQuantity,
      addonGroups: widget.selection.addonGroups,
    ),
  ];
}
