part of '../../screens/products_screen.dart';

/// Presentation state for [ProductsScreen]. Django remains authoritative.
class ProductsScreenController extends CampusScreenController {
  ProductsScreenController(this._readWidget);
  final ProductsScreen Function() _readWidget;
  ProductsScreen get widget => _readWidget();
  bool _isLoadingProducts = true;
  String? _productsError;
  List<ProductItem> _approvedProducts = const [];
  int? _currentUserId;
  bool _quietLoading = false;
  String _productSignature = '';
}

/// Presentation state for [_ProductCard]. Django remains authoritative.
class _ProductCardController extends CampusScreenController {
  _ProductCardController(this._readWidget);
  final _ProductCard Function() _readWidget;
  _ProductCard get widget => _readWidget();

  /// True while the add-to-cart request runs (the button shows a spinner).
  bool _adding = false;
}
