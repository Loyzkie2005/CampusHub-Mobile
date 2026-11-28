part of '../../screens/facility_screen.dart';

/// Presentation state for [FacilitiesPage]. Django remains authoritative.
class FacilitiesPageController extends CampusScreenController {
  FacilitiesPageController(this._readWidget);
  final FacilitiesPage Function() _readWidget;
  FacilitiesPage get widget => _readWidget();
  List<FacilityItem> _facilities = const [];
  bool _isLoading = true;
  String? _errorMessage;
}
