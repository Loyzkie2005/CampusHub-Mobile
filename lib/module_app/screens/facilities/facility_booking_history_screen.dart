import '../../theme/refresh_indicator_colors.dart';
import 'package:flutter/material.dart';
import '../../services/facility_booking_service.dart';
import '../../services/auth_service.dart';
import '../../widgets/facilities/booking_widgets.dart';
import '../../widgets/navigation/drawer_page_scaffold.dart';
import 'facility_booking_status_screen.dart';
import 'package:get/get.dart' show GetBuilder;
import '../../controllers/screen_controller.dart';

part '../../controllers/screens/facility_booking_history_screen_controllers.dart';

class FacilityBookingHistoryScreen extends StatefulWidget {
  const FacilityBookingHistoryScreen({
    super.key,
    this.service = const FacilityBookingService(),
    this.fromDrawer = false,
    this.user,
    this.onProfile,
    this.onSearch,
    this.onNotifications,
    this.drawer,
  });
  final FacilityBookingService service;
  final bool fromDrawer;
  final AuthUser? user;
  final VoidCallback? onProfile, onSearch, onNotifications;
  final Widget? drawer;
  @override
  State<FacilityBookingHistoryScreen> createState() =>
      _FacilityBookingHistoryScreenState();
}

class _FacilityBookingHistoryScreenState
    extends State<FacilityBookingHistoryScreen>
    with WidgetsBindingObserver {
  late final FacilityBookingHistoryScreenController _screen =
      FacilityBookingHistoryScreenController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<FacilityBookingHistoryScreenController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _screen._future = widget.service.request('bookings/');
  }

  @override
  void dispose() {
    _screen.onDelete();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        (ModalRoute.of(context)?.isCurrent ?? true)) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    _screen.change(() {
      _screen._future = widget.service.request('bookings/');
    });
    try {
      await _screen._future;
    } catch (_) {
      // FutureBuilder presents the retry state.
    }
  }

  Widget _buildView(BuildContext context) {
    final fromDrawer = widget.fromDrawer && widget.user != null;
    final content = BookingScaffold(
      embedded: fromDrawer,
      title: 'My Bookings',
      child: FutureBuilder<Map<String, dynamic>>(
        future: _screen._future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${snapshot.error}'),
                    const SizedBox(height: 10),
                    BookingButton(
                      label: 'Retry',
                      outlined: true,
                      onPressed: _refresh,
                    ),
                  ],
                ),
              ),
            );
          }
          final bookings = (snapshot.data?['bookings'] ?? []) as List;
          return RefreshIndicator(
            color: RefreshIndicatorColors.foreground,
            backgroundColor: RefreshIndicatorColors.background,
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (bookings.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: Text(
                        'No booking requests yet.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: bookingMuted),
                      ),
                    ),
                  ),
                for (final booking in bookings)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => FacilityBookingStatusScreen(
                              booking: Map<String, dynamic>.from(booking),
                              service: widget.service,
                            ),
                          ),
                        );
                        if (mounted) _refresh();
                      },
                      child: BookingCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.event_note_outlined,
                                color: bookingNavy,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${booking['facility']?['name'] ?? 'Facility'}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      color: bookingNavy,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    bookingDate(booking['date']),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: bookingMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            BookingStatusBadge('${booking['status']}'),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.chevron_right,
                              color: bookingMuted,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
    if (!fromDrawer) return content;
    return DrawerPageScaffold(
      title: 'My Bookings',
      user: widget.user!,
      onProfile: widget.onProfile,
      onSearch: widget.onSearch,
      onNotifications: widget.onNotifications,
      drawer: widget.drawer,
      body: content,
    );
  }
}
