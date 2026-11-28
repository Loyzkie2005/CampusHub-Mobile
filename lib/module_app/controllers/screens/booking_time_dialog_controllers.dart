part of '../../widgets/facilities/booking_time_dialog.dart';

/// Presentation state for [BookingTimeDialog]. Django remains authoritative.
class BookingTimeDialogController extends CampusScreenController {
  BookingTimeDialogController(this._readWidget);
  final BookingTimeDialog Function() _readWidget;
  BookingTimeDialog get widget => _readWidget();
  late int _hourIndex = (widget.initialTime.hour + 11) % 12;
  late int _minuteIndex = widget.initialTime.minute;
  late int _periodIndex = widget.initialTime.period == DayPeriod.am ? 0 : 1;
}
