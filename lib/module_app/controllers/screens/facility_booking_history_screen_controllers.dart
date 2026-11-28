part of '../../screens/facilities/facility_booking_history_screen.dart';

/// Presentation state for [FacilityBookingHistoryScreen]. Django remains authoritative.
class FacilityBookingHistoryScreenController extends CampusScreenController {
  FacilityBookingHistoryScreenController(this._readWidget);
  final FacilityBookingHistoryScreen Function() _readWidget;
  FacilityBookingHistoryScreen get widget => _readWidget();
  late Future<Map<String, dynamic>> _future;
}
