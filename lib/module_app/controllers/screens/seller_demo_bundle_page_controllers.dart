part of '../../screens/seller_demo_bundle_page.dart';

/// Presentation state for [SellerDemoBundlePage]. Django remains authoritative.
class SellerDemoBundlePageController extends CampusScreenController {
  SellerDemoBundlePageController(this._readWidget);
  final SellerDemoBundlePage Function() _readWidget;
  SellerDemoBundlePage get widget => _readWidget();
  late List<int> _quantities = widget.saved == null
      ? [1, 1]
      : List<int>.from(widget.saved!['quantities']);
  late Map<String, dynamic>? _saved = widget.saved;
  late _Stage _stage = widget.saved == null ? _Stage.form : _Stage.view;
  bool _busy = false;
  String? _error;
}

/// Presentation state for [SellerDemoBundleList]. Django remains authoritative.
class SellerDemoBundleListController extends CampusScreenController {
  SellerDemoBundleListController(this._readWidget);
  final SellerDemoBundleList Function() _readWidget;
  SellerDemoBundleList get widget => _readWidget();
  late Future<List<Map<String, dynamic>>> _records = widget.store.list();
}
