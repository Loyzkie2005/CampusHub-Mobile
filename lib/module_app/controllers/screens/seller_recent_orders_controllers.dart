part of '../../widgets/seller/seller_recent_orders.dart';

/// Presentation state for [SellerRecentOrders]. Django remains authoritative.
class SellerRecentOrdersController extends CampusScreenController {
  SellerRecentOrdersController(this._readWidget);
  final SellerRecentOrders Function() _readWidget;
  SellerRecentOrders get widget => _readWidget();
  int _page = 0;
}
