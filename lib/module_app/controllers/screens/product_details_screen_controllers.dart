part of '../../screens/product_details_screen.dart';

/// Presentation state for [ProductDetailsScreen]. Django remains authoritative.
class ProductDetailsScreenController extends CampusScreenController {
  ProductDetailsScreenController(this._readWidget);
  final ProductDetailsScreen Function() _readWidget;
  ProductDetailsScreen get widget => _readWidget();
  int? _viewerId;
  int _ownershipVersion = 0;
  bool? _ownsProduct;
  List<ProductItem> _relatedProducts = const [];
  String _relatedMode = "none";
  bool _sellerOnline = false;
  int _selectedImageIndex = 0;
  bool _isAddingToCart = false;
  bool _addedToCart = false;
  final Map<String, Set<String>> _selectedOptions = {};

  /// Required group currently showing "Choose one to continue" (2 seconds).
  String? _missingGroup;
  String? _limitGroup;
}
