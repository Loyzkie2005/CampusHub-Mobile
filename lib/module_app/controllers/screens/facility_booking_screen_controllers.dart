part of '../../screens/facilities/facility_booking_screen.dart';

/// Presentation state for [FacilityBookingScreen]. Django remains authoritative.
class FacilityBookingScreenController extends CampusScreenController {
  FacilityBookingScreenController(this._readWidget);
  final FacilityBookingScreen Function() _readWidget;
  FacilityBookingScreen get widget => _readWidget();
  final _requirements = <String>{};
  List<Map<String, dynamic>> _itemFees = [];
  late List<String> _requirementOptions;
  Map<String, dynamic>? _submittedPayload;
  final _requestKey = FacilityBookingService.newRequestKey();
  DateTime? _date;
  late DateTime _month;
  Map<DateTime, List<Map<String, dynamic>>> _days = {};
  int _monthVersion = 0;
  bool _calendarLoading = true;
  String? _calendarError;
  List<Map<String, dynamic>> _slots = [];
  Map<String, dynamic>? _slot, _window, _quote, _booking;
  String? _customStart, _customEnd;
  bool _hasExplicitTimeSelection = false;
  String? _error;
  String _genderPreference = '';
  int _step = 0;
  int _loadVersion = 0;
  bool _loading = false, _busy = false;
  bool _openingChairs = false;
  bool _refreshing = false, _pickingTime = false, _wasCurrent = true;
}
