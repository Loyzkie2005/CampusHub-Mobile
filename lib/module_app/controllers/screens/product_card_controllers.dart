part of '../../widgets/marketplace/product_card.dart';

/// Presentation state for [ProductCard]. Django remains authoritative.
class ProductCardController extends CampusScreenController {
  ProductCardController(this._readWidget);
  final ProductCard Function() _readWidget;
  ProductCard get widget => _readWidget();

  /// True while the add-to-cart request runs (the button shows a spinner).
  bool _adding = false;
}
