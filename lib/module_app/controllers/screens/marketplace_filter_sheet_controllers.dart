part of '../../widgets/marketplace/marketplace_filter_sheet.dart';

/// Presentation state for [MarketplaceFilterSheet]. Django remains authoritative.
class MarketplaceFilterSheetController extends CampusScreenController {
  MarketplaceFilterSheetController(this._readWidget);
  final MarketplaceFilterSheet Function() _readWidget;
  MarketplaceFilterSheet get widget => _readWidget();
  late MarketplaceFilterState _draft = widget.initial;
}
