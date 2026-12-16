part of '../../screens/profile_details_pages.dart';

class ProfileOrdersPageController extends CampusScreenController {
  ProfileOrdersPageController(this._readWidget);
  final ProfileOrdersPage Function() _readWidget;
  ProfileOrdersPage get widget => _readWidget();

  late Future<List<Map<String, dynamic>>> _orders = _fetch();
  List<Map<String, dynamic>> _loadedOrders = const [];
  final ValueNotifier<int> _searchRevision = ValueNotifier<int>(0);
  String _statusFilter = 'all';
  int? _cancellingOrderId;

  @override
  void onClose() {
    _searchRevision.dispose();
    super.onClose();
  }

  Future<List<Map<String, dynamic>>> _fetch() async {
    final orders = await (widget.loadOrders ?? OrderService.fetchOrders)();
    _loadedOrders = orders;
    _searchRevision.value++;
    return orders;
  }

  Future<void> reloadOrders() {
    final future = _fetch();
    change(() => _orders = future);
    return future;
  }

  void setCancellingOrder(int? orderId) {
    if (_cancellingOrderId == orderId) return;
    change(() => _cancellingOrderId = orderId);
  }

  void applyUpdatedOrder(Map<String, dynamic> updated) {
    final updatedId = updated['id'];
    _loadedOrders = _loadedOrders
        .map((row) => row['id'] == updatedId ? updated : row)
        .toList(growable: false);
    _searchRevision.value++;
    _orders = _orders.then(
      (list) => list
          .map((row) => row['id'] == updatedId ? updated : row)
          .toList(growable: false),
    );
    change(() {});
  }

  void setStatusFilter(String value) {
    if (_statusFilter == value) return;
    change(() => _statusFilter = value);
  }

  void clearFilters() {
    if (_statusFilter == 'all') return;
    change(() {
      _statusFilter = 'all';
    });
  }
}

class ProfileProblemPageController extends CampusScreenController {
  String? _category;
}

/// Presentation state for [PersonalInformationPage]. Django remains authoritative.
class PersonalInformationPageController extends CampusScreenController {
  PersonalInformationPageController(this._readWidget);
  final PersonalInformationPage Function() _readWidget;
  PersonalInformationPage get widget => _readWidget();
  late AuthUser _user = widget.user;
}

/// Presentation state for [AccountSecurityPage]. Django remains authoritative.
class AccountSecurityPageController extends CampusScreenController {
  AccountSecurityPageController(this._readWidget);
  final AccountSecurityPage Function() _readWidget;
  AccountSecurityPage get widget => _readWidget();
  late AuthUser _user = widget.user;
}
