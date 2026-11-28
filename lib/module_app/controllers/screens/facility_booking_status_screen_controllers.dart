part of '../../screens/facilities/facility_booking_status_screen.dart';

/// Presentation state for [FacilityBookingStatusScreen]. Django remains authoritative.
class FacilityBookingStatusScreenController extends CampusScreenController {
  FacilityBookingStatusScreenController(this._readWidget);
  final FacilityBookingStatusScreen Function() _readWidget;
  FacilityBookingStatusScreen get widget => _readWidget();
  late Map<String, dynamic> _booking;
  bool _busy = false;
  String? _error;
}
