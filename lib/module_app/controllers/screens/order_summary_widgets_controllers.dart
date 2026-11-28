part of '../../widgets/order_summary_widgets.dart';

class CheckoutBuyerDetailsController extends CampusScreenController {
  late final Future<AuthUser?> buyer = SessionController.instance.loadUser();
}

/// Presentation state for [CheckoutRoundQtyButton]. Django remains authoritative.
class CheckoutRoundQtyButtonController extends CampusScreenController {
  CheckoutRoundQtyButtonController(this._readWidget);
  final CheckoutRoundQtyButton Function() _readWidget;
  CheckoutRoundQtyButton get widget => _readWidget();
  bool _hovered = false;
  bool _pressed = false;
}

/// Presentation state for [OrderSummaryCard]. Django remains authoritative.
class OrderSummaryCardController extends CampusScreenController {
  OrderSummaryCardController(this._readWidget);
  final OrderSummaryCard Function() _readWidget;
  OrderSummaryCard get widget => _readWidget();
  String _fulfillmentMethod = 'pickup';
  String _deliveryDestination = '';
  bool _itemsExpanded = false;
}
