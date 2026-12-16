part of '../../screens/home_page.dart';

/// Presentation state for [HomePage]. Django remains authoritative.
class HomePageController extends CampusScreenController {
  HomePageController(this._readWidget);
  final HomePage Function() _readWidget;
  HomePage get widget => _readWidget();
  late Future<List<ProductItem>> _products;
  late Future<RecommendedFeed>? _recommended;
  late Future<List<FacilityItem>> _facilities;
  late Future<List<ServiceItem>> _services;
  bool _quietLoading = false;
  bool _hasLoadedProducts = false;
  String _productSignature = '';
  List<ProductItem>? _cachedProducts;
  Set<int> _knownIds = {};
  Set<int> _recommendedIds = {};
}
