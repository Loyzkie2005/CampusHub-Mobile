part of '../../screens/services_screen.dart';

/// Presentation state for [ServicesPage]. Django remains authoritative.
class ServicesPageController extends CampusScreenController {
  ServicesPageController(this._readWidget);
  final ServicesPage Function() _readWidget;
  ServicesPage get widget => _readWidget();
  List<ServiceItem> _services = [];
  bool _loading = true;
  String? _error;
}
