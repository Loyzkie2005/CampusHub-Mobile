part of '../../widgets/seller/seller_bundle_card.dart';

/// Presentation state for [SellerBundleCard]. Django remains authoritative.
class SellerBundleCardController extends CampusScreenController {
  SellerBundleCardController(this._readWidget);
  final SellerBundleCard Function() _readWidget;
  SellerBundleCard get widget => _readWidget();
  bool _busy = false;
}
