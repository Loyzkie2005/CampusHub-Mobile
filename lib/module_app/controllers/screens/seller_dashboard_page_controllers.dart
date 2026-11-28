part of '../../screens/seller_dashboard_page.dart';

/// Presentation state for [SellerDashboardPage]. Django remains authoritative.
class SellerDashboardPageController extends CampusScreenController {
  SellerDashboardPageController(this._readWidget);
  final SellerDashboardPage Function() _readWidget;
  SellerDashboardPage get widget => _readWidget();
  SellerDestination _selected = SellerDestination.overview;
  bool _loading = true, _approved = false;
  String? _error;
  bool _salesLoading = false;
  String? _salesError;
  int _salesRequest = 0;
  String _period = '7';
  bool _productSearchOpen = false;
  int _ordersPage = 1, _request = 0;
  Map<String, dynamic> _data = {};
  AuthUser? _profileUser;
  bool _recommendationsLoading = false;
  int _recommendationRequest = 0;
  final _sectionRequests = <String, int>{};
  final _sectionLoading = <String>{};
}
