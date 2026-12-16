part of '../../screens/seller_workspace_content.dart';

/// Presentation state for [SellerWorkspaceContent]. Django remains authoritative.
class SellerWorkspaceContentController extends CampusScreenController {
  SellerWorkspaceContentController(this._readWidget);
  final SellerWorkspaceContent Function() _readWidget;
  SellerWorkspaceContent get widget => _readWidget();
  bool _showBundleHistory = false;
  bool _showEarlierShares = false;
  String _bundleProduct = '';

  String _productSearch = '';
  String _productType = 'all';
  String _productStatusFilter = 'all';
  String _productSort = 'newest';
  String? _inventoryProductId;
  String _inventorySearch = '';
  String _inventoryFilter = 'all';
  String _orderSearch = '';
  String _orderFilter = 'all';
  bool _orderActionPending = false;
}
