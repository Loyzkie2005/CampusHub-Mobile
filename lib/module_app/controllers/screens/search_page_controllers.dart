part of '../../screens/search_page.dart';

/// Presentation state for [SearchPage]. Django remains authoritative.
class SearchPageController extends CampusScreenController {
  SearchPageController(this._readWidget);
  final SearchPage Function() _readWidget;
  SearchPage get widget => _readWidget();
  late Future<List<ProductItem>> _products;
  late Future<List<FacilityItem>> _facilities;
  late Future<List<ServiceItem>> _services;
  late Future<List<ProductItem>> _recommendations;
  late Future<List<Map<String, dynamic>>> _orders;
  late Future<_SearchIdleData> _idleCatalog;
  bool _submitted = false;
  List<String> _history = const [];
  List<int> _viewedIds = const [];
  String _live = '';
}
