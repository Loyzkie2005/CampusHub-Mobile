import '../../theme/refresh_indicator_colors.dart';
import 'package:flutter/material.dart';
import 'job_order_screen.dart';
import 'booking_slip_pdf_screen.dart';
import '../../models/facility_item.dart';
import '../../services/facility_booking_service.dart';
import '../../widgets/facilities/booking_widgets.dart';
import 'package:get/get.dart' show GetBuilder;
import '../../controllers/screen_controller.dart';

part '../../controllers/screens/facility_booking_status_screen_controllers.dart';

class FacilityBookingStatusScreen extends StatefulWidget {
  const FacilityBookingStatusScreen({
    super.key,
    required this.booking,
    this.service = const FacilityBookingService(),
  });
  final Map<String, dynamic> booking;
  final FacilityBookingService service;
  @override
  State<FacilityBookingStatusScreen> createState() =>
      _FacilityBookingStatusScreenState();
}

class _FacilityBookingStatusScreenState
    extends State<FacilityBookingStatusScreen>
    with WidgetsBindingObserver {
  late final FacilityBookingStatusScreenController _screen =
      FacilityBookingStatusScreenController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<FacilityBookingStatusScreenController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );

  @override
  void initState() {
    super.initState();
    _screen._booking = widget.booking;
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    _screen.onDelete();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    try {
      final result = await widget.service.request(
        'bookings/${_screen._booking['id']}/',
      );
      if (mounted) {
        _screen.change(() {
          _screen._booking = Map<String, dynamic>.from(result['booking']);
          _screen._error = null;
        });
      }
    } catch (error) {
      if (mounted) _screen.change(() => _screen._error = '$error');
    }
  }

  Future<void> _cancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'Cancel this request?',
          style: TextStyle(fontWeight: FontWeight.w700, color: bookingNavy),
        ),
        content: Text(
          (num.tryParse('${_screen._booking['paid_amount']}') ?? 0) > 0
              ? 'Your selected schedule will be released. Recorded payments will be kept. Any refund must be handled separately.'
              : 'Your selected schedule will be released.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep Request'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: bookingRed),
            child: const Text('Cancel Request'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _screen.change(() => _screen._busy = true);
    try {
      final result = await widget.service.request(
        'bookings/${_screen._booking['id']}/cancel/',
        body: {},
      );
      if (mounted) {
        _screen.change(() {
          _screen._booking = Map<String, dynamic>.from(result['booking']);
          _screen._error = null;
        });
      }
    } catch (error) {
      if (mounted) _screen.change(() => _screen._error = '$error');
    } finally {
      if (mounted) _screen.change(() => _screen._busy = false);
    }
  }

  Widget _buildView(BuildContext context) {
    final status = '${_screen._booking['status']}';
    final approved = ['approved', 'completed'].contains(status);
    final paid = _screen._booking['payment_status'] == 'paid';
    final terminal = ['rejected', 'cancelled'].contains(status);
    final canCancel = _screen._booking['can_cancel'] == true;
    final facility = _screen._booking['facility'] is Map
        ? FacilityItem.fromJson(
            Map<String, dynamic>.from(_screen._booking['facility']),
          )
        : null;

    final facilityName =
        facility?.name ?? _screen._booking['facility']?['name'] ?? 'Facility';

    return BookingScaffold(
      title: 'Booking Details',
      flatAppBar: true,
      leading: const BackButton(),
      bottom: approved
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_screen._booking['can_view_job_order'] == true) ...[
                  BookingButton(
                    label: 'View Job Order Request',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => JobOrderScreen(
                          bookingId: '${_screen._booking['id']}',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (_screen._booking['can_view_slip'] == true) ...[
                  BookingButton(
                    label: 'View Booking Slip',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        // Official slip PDF: same template and signatures as admin.
                        builder: (_) => BookingSlipPdfScreen(
                          bookingId: '${_screen._booking['id']}',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (facility != null)
                  BookingButton(
                    label: 'Message Admin',
                    outlined: true,
                    onPressed: () =>
                        messageFacilitiesAdmin(context, facility.id),
                  ),
              ],
            )
          : canCancel
          ? Row(
              children: [
                if (facility != null) ...[
                  Expanded(
                    child: BookingButton(
                      label: 'Message Admin',
                      outlined: true,
                      onPressed: () =>
                          messageFacilitiesAdmin(context, facility.id),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: BookingButton(
                    label: _screen._busy ? 'Cancelling...' : 'Cancel Request',
                    outlined: true,
                    danger: true,
                    onPressed: _screen._busy ? null : _cancel,
                  ),
                ),
              ],
            )
          : (facility != null
                ? BookingButton(
                    label: 'Message Admin',
                    outlined: true,
                    onPressed: () =>
                        messageFacilitiesAdmin(context, facility.id),
                  )
                : null),
      child: RefreshIndicator(
        color: RefreshIndicatorColors.foreground,
        backgroundColor: RefreshIndicatorColors.background,
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (_screen._error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: bookingRedBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _screen._error!,
                    style: const TextStyle(
                      color: bookingRed,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Booking ID',
                        style: TextStyle(fontSize: 12, color: bookingMuted),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        '${_screen._booking['reference'] ?? _screen._booking['id']}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: bookingNavy,
                        ),
                      ),
                    ],
                  ),
                ),
                BookingStatusBadge(
                  status,
                  label: _screen._booking['status_label']?.toString(),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              approved
                  ? 'Approved on ${bookingDate(_screen._booking['created_at'])}'
                  : 'Requested on ${bookingDate(_screen._booking['created_at'])}',
              style: const TextStyle(fontSize: 12, color: bookingMuted),
            ),
            const SizedBox(height: 24),
            BookingSection(
              'Booking Progress',
              child: Column(
                children: [
                  _ProgressRow(
                    'Request Submitted',
                    'Your booking request has been submitted.',
                    timestamp: bookingDate(_screen._booking['created_at']),
                    done: true,
                  ),
                  if (terminal)
                    _ProgressRow(
                      bookingStatus(status),
                      'This booking request is closed.',
                      done: true,
                      last: true,
                    )
                  else ...[
                    _ProgressRow(
                      'Under Review',
                      approved
                          ? 'The admin has reviewed your request.'
                          : 'Waiting for the admin to review your request.',
                      timestamp: approved
                          ? bookingDate(_screen._booking['created_at'])
                          : null,
                      done: approved,
                      current: !approved,
                    ),
                    _ProgressRow(
                      'Approved',
                      approved
                          ? 'This booking has been approved by the admin.'
                          : 'Waiting for approval.',
                      timestamp: approved
                          ? bookingDate(_screen._booking['created_at'])
                          : null,
                      done: approved,
                    ),
                    _ProgressRow(
                      'Payment Recorded',
                      paid
                          ? 'Payment has been recorded.'
                          : 'Waiting for payment confirmation.',
                      done: paid,
                      current: approved && !paid,
                    ),
                    _ProgressRow(
                      'Reserved',
                      approved
                          ? 'Your facility is reserved on the selected schedule.'
                          : 'Waiting for an approved reservation.',
                      done: approved,
                      last: true,
                    ),
                  ],
                ],
              ),
            ),
            BookingSection(
              'Booking Information',
              child: BookingCard(
                child: Column(
                  children: [
                    BookingValue('Facility', facilityName),
                    BookingValue(
                      'Date',
                      bookingDate(_screen._booking['date'], withWeekday: true),
                    ),
                    BookingValue(
                      'Time',
                      '${bookingTime(_screen._booking['start'])} - ${bookingTime(_screen._booking['end'])}',
                    ),
                    BookingValue(
                      'Total Amount',
                      bookingMoney(_screen._booking['total_amount']),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Payment Status',
                              style: TextStyle(
                                fontSize: 12,
                                color: bookingMuted,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          BookingStatusBadge(
                            '${_screen._booking['payment_status']}',
                          ),
                        ],
                      ),
                    ),
                    if (paid ||
                        (double.tryParse(
                                  '${_screen._booking['paid_amount']}',
                                ) ??
                                0) >
                            0)
                      BookingValue(
                        'Amount Paid',
                        bookingMoney(_screen._booking['paid_amount']),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow(
    this.title,
    this.description, {
    this.timestamp,
    this.done = false,
    this.current = false,
    this.last = false,
  });
  final String title, description;
  final String? timestamp;
  final bool done, current, last;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 28,
          child: Column(
            children: [
              Icon(
                done
                    ? Icons.check_circle
                    : current
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                size: 20,
                color: done
                    ? bookingNavy
                    : current
                    ? bookingGold
                    : bookingOutline,
              ),
              if (!last)
                Expanded(
                  child: VerticalDivider(
                    color: done ? bookingNavy : bookingOutline,
                    thickness: 1.5,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: bookingNavy,
                  ),
                ),
                if (timestamp != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    timestamp!,
                    style: const TextStyle(fontSize: 11, color: bookingMuted),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: bookingMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
