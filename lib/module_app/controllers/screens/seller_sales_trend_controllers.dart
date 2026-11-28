part of '../../widgets/seller/seller_sales_trend.dart';

/// Presentation state for [SellerSalesTrend]. Django remains authoritative.
class SellerSalesTrendController extends CampusScreenController {
  SellerSalesTrendController(this._readWidget);
  final SellerSalesTrend Function() _readWidget;
  SellerSalesTrend get widget => _readWidget();
  int _selected = 0;
}
