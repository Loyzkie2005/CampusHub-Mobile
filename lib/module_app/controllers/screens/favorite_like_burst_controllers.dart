part of '../../widgets/marketplace/favorite_like_burst.dart';

/// Presentation state for [FavoriteLikeBurst]. Django remains authoritative.
class FavoriteLikeBurstController extends CampusScreenController {
  FavoriteLikeBurstController(this._readWidget);
  final FavoriteLikeBurst Function() _readWidget;
  FavoriteLikeBurst get widget => _readWidget();
  bool _showAnimation = false;
}
