part of '../../screens/facility_details_screen.dart';

/// Presentation state for [FacilityDetailsScreen]. Django remains authoritative.
class FacilityDetailsScreenController extends CampusScreenController {
  FacilityDetailsScreenController(this._readWidget);
  final FacilityDetailsScreen Function() _readWidget;
  FacilityDetailsScreen get widget => _readWidget();
  bool _favorite = false;
  int _currentImageIndex = 0;
  bool _ratesExpanded = false;
  late FacilityItem _facility = widget.facility;
  bool _refreshing = false;
  String? _refreshError;
}

/// Presentation state for [_ExpandableDetailText]. Django remains authoritative.
class _ExpandableDetailTextController extends CampusScreenController {
  _ExpandableDetailTextController(this._readWidget);
  final _ExpandableDetailText Function() _readWidget;
  _ExpandableDetailText get widget => _readWidget();
  bool expanded = false;
}
