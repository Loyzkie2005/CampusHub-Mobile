part of '../../widgets/seller/product_inventory_fields.dart';

/// Presentation state for [ProductInventorySelector]. Django remains authoritative.
class ProductInventorySelectorController extends CampusScreenController {
  ProductInventorySelectorController(this._readWidget);
  final ProductInventorySelector Function() _readWidget;
  ProductInventorySelector get widget => _readWidget();
  late bool _showMore = widget.value == 'fifo';
}
