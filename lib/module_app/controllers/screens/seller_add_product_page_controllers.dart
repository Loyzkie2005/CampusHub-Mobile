part of '../../screens/seller_add_product_page.dart';

/// Presentation state for [SellerAddProductPage]. Django remains authoritative.
class SellerAddProductPageController extends CampusScreenController {
  SellerAddProductPageController(this._readWidget);
  final SellerAddProductPage Function() _readWidget;
  SellerAddProductPage get widget => _readWidget();
  int _step = 0;
  String? _category, _imageError, _submitError;
  String _inventoryMethod = 'simple';
  String? _methodNote;
  final _batches = <ProductBatchDraft>[ProductBatchDraft()];
  final _removedBatches = <ProductBatchDraft>[];
  final _optionGroups = <ProductOptionGroupDraft>[];
  final _removedOptionGroups = <ProductOptionGroupDraft>[];
  int? _primaryImage;
  final List<String?> _selectedImages = List.filled(
    _SellerAddProductPageState._maxImages,
    null,
  );
  DateTime? _expiry;
  Map<String, dynamic>? _submittedProduct;
  DateTime? _submittedAt;
  int _reviewPolls = 0;
  bool _checkingReview = false;
  bool _leavingConfirmation = false;
  bool _submitting = false, _picking = false, _submitted = false;
  bool _agreed = false;
  bool _agreeError = false;

  /// This product's own pickup spot; blank = follow the seller default.
  String _pickupSpot = '';
  late String _defaultPickupSpot = widget.defaultPickupSpot.trim();
}
