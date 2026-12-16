part of '../../screens/facilities/facility_booking_history_screen.dart';

/// Presentation state for [FacilityBookingHistoryScreen]. Django remains authoritative.
class FacilityBookingHistoryScreenController extends CampusScreenController {
  FacilityBookingHistoryScreenController(this._readWidget);
  final FacilityBookingHistoryScreen Function() _readWidget;
  FacilityBookingHistoryScreen get widget => _readWidget();
  late Future<Map<String, dynamic>> _future;
  List<Map<String, dynamic>> _loadedBookings = const [];
  final ValueNotifier<int> _searchRevision = ValueNotifier<int>(0);
  String _statusFilter = 'all';
  String? _cancellingId;

  @override
  void onClose() {
    _searchRevision.dispose();
    super.onClose();
  }

  void setStatusFilter(String value) {
    if (_statusFilter == value) return;
    change(() => _statusFilter = value);
  }

  void setCancellingId(String? bookingId) {
    if (_cancellingId == bookingId) return;
    change(() => _cancellingId = bookingId);
  }
}
