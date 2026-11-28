part of '../../widgets/marketplace/marketplace_category_bar.dart';

/// Presentation state for [MarketplaceCategoryBar]. Django remains authoritative.
class MarketplaceCategoryBarController extends CampusScreenController {
  MarketplaceCategoryBarController(this._readWidget);
  final MarketplaceCategoryBar Function() _readWidget;
  MarketplaceCategoryBar get widget => _readWidget();
  bool _showStartFade = false;
}
