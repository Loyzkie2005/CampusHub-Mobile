part of '../../screens/profile_details_pages.dart';

class ProfileOrdersPageController extends CampusScreenController {
  final _orders = OrderService.loadOrderHistory();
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
