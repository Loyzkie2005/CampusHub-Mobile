part of '../../screens/seller_workspace_content.dart';

/// Presentation state for [SellerWorkspaceContent]. Django remains authoritative.
class SellerWorkspaceContentController extends CampusScreenController {
  SellerWorkspaceContentController(this._readWidget);
  final SellerWorkspaceContent Function() _readWidget;
  SellerWorkspaceContent get widget => _readWidget();
  bool _showBundleHistory = false;
  bool _showEarlierShares = false;
  bool _savingDelivery = false;
  bool? _savedDelivery;
  String _productSearch = '';
  String _productFilter = 'all';
  String _inventorySearch = '';
  String _inventoryFilter = 'all';
  String _orderSearch = '';
  String _orderFilter = 'all';
  bool _orderActionPending = false;
}
