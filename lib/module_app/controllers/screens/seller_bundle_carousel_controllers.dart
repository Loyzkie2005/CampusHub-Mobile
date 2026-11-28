part of '../../widgets/seller/seller_bundle_carousel.dart';

/// Presentation state for [SellerBundleCarousel]. Django remains authoritative.
class SellerBundleCarouselController extends CampusScreenController {
  SellerBundleCarouselController(this._readWidget);
  final SellerBundleCarousel Function() _readWidget;
  SellerBundleCarousel get widget => _readWidget();
  final _hidden = <String>{};
  int _page = 0;
  String? _busy;
}
