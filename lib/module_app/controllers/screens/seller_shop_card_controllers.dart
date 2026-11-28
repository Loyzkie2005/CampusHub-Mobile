part of '../../widgets/seller/seller_shop_card.dart';

/// Presentation state for [SellerShopCard]. Django remains authoritative.
class SellerShopCardController extends CampusScreenController {
  SellerShopCardController(this._readWidget);
  final SellerShopCard Function() _readWidget;
  SellerShopCard get widget => _readWidget();
  int _request = 0;
  bool _loading = true;
  bool _error = false;
  int _pendingOrders = 0;
  String _revenue = '0.00';
  String _label = 'Last 30 days';
}
