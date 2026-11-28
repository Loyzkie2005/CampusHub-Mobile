part of '../../screens/facilities/job_order_screen.dart';

/// Presentation state for [JobOrderScreen]. Django remains authoritative.
class JobOrderScreenController extends CampusScreenController {
  JobOrderScreenController(this._readWidget);
  final JobOrderScreen Function() _readWidget;
  JobOrderScreen get widget => _readWidget();
  String? _error;
  bool _loading = true;
}
