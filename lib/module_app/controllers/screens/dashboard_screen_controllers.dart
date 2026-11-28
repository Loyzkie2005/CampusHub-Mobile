part of '../../screens/dashboard_screen.dart';

/// Presentation state for [DashboardScreen]. Django remains authoritative.
class DashboardScreenController extends CampusScreenController {
  DashboardScreenController(this._readWidget);
  final DashboardScreen Function() _readWidget;
  DashboardScreen get widget => _readWidget();
  int _currentIndex = 0;
  String _firstName = '';
  AuthUser? _user;
  bool _sellerApproved = false;
  String _sellerStatus = 'none';
  String? _accessError;
  int _accessRequest = 0;
  int _sellerRefreshRevision = 0;
  final _sellerRecommendationSources = <String, String>{};
  bool _openingProduct = false;
  String? _preferredCategory;
  int _categorySelectionRevision = 0;
  String? _profileInitialSection;
  bool _profileOpenSellerFlow = false;
  int _profileSectionRequest = 0;
  int? _drawerHintCheckedForUser;
}

/// Presentation state for [_MarketplacePage]. Django remains authoritative.
class _MarketplacePageController extends CampusScreenController {
  _MarketplacePageController(this._readWidget);
  final _MarketplacePage Function() _readWidget;
  _MarketplacePage get widget => _readWidget();
  bool _quietLoading = false;
  String _productSignature = '';
  bool _isLoading = true;
  String? _error;
  List<ProductItem> _products = const [];
  MarketplaceFilterState _filters = MarketplaceFilterState.defaults;
  List<ProductCategory> _categoryEntries = ProductService.fallbackCategories;
}
