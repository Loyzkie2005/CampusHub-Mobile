part of '../../screens/service_details_screen.dart';

/// Presentation state for [ServiceDetailsScreen]. Django remains authoritative.
class ServiceDetailsScreenController extends CampusScreenController {
  ServiceDetailsScreenController(this._readWidget);
  final ServiceDetailsScreen Function() _readWidget;
  ServiceDetailsScreen get widget => _readWidget();
  late Future<ServiceItem> _details;
}
