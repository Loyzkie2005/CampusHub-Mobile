import 'package:flutter/material.dart';
import 'package:get/get.dart' show GetBuilder;
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../../controllers/screen_controller.dart';
import '../../services/auth_service.dart';
import '../../services/facility_booking_service.dart';
import '../../theme/app_typography.dart';
import '../../theme/refresh_indicator_colors.dart';
import '../../widgets/facilities/booking_widgets.dart';
import '../../widgets/home/home_preview_cards.dart';
import '../../widgets/navigation/drawer_page_scaffold.dart';
import '../../widgets/navigation/drawer_route.dart';
import '../../widgets/navigation/header_search_button.dart';
import '../../widgets/navigation/scoped_search_page.dart';
import '../../widgets/product_image.dart';
import '../facility_screen.dart';
import 'facility_booking_status_screen.dart';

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
    this.onBookFacility,
    this.drawer,
  });
  final FacilityBookingService service;
  final bool fromDrawer;
  final AuthUser? user;
  final VoidCallback? onProfile, onSearch, onNotifications, onBookFacility;
  final Widget? drawer;
  @override
  State<FacilityBookingHistoryScreen> createState() =>
      _FacilityBookingHistoryScreenState();
}

class _FacilityBookingHistoryScreenState
    extends State<FacilityBookingHistoryScreen>
    with WidgetsBindingObserver {
  static const _statusOptions = <(String label, String value)>[
    ('All', 'all'),
    ('Pending', 'pending'),
    ('Approved', 'approved'),
    ('Completed', 'completed'),
    ('Rejected', 'rejected'),
    ('Cancelled', 'cancelled'),
  ];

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
    _screen._future = _loadBookings();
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

  Future<Map<String, dynamic>> _loadBookings() async {
    final data = await widget.service.request('bookings/');
    final raw = (data['bookings'] ?? []) as List;
    _screen._loadedBookings = raw
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
    _screen._searchRevision.value++;
    return data;
  }

  Future<void> _refresh() async {
    _screen.change(() {
      _screen._future = _loadBookings();
    });
    try {
      await _screen._future;
    } catch (_) {
      // FutureBuilder presents the retry state.
    }
  }

  String _normalizedStatus(Map<String, dynamic> booking) =>
      '${booking['status'] ?? ''}'.trim().toLowerCase();

  String _facilityName(Map<String, dynamic> booking) {
    final facility = booking['facility'];
    final fromFacility = facility is Map ? '${facility['name'] ?? ''}'.trim() : '';
    if (fromFacility.isNotEmpty) return fromFacility;
    final serviceName = '${booking['service_name'] ?? booking['facility_name'] ?? ''}'
        .trim();
    return serviceName.isEmpty ? 'Facility' : serviceName;
  }

  String _facilityImage(Map<String, dynamic> booking) {
    final facility = booking['facility'];
    if (facility is Map) {
      final url = '${facility['image_url'] ?? ''}'.trim();
      if (url.isNotEmpty) return url;
      final images = facility['images'];
      if (images is List && images.isNotEmpty) {
        return '${images.first}'.trim();
      }
    }
    return '${booking['image_url'] ?? ''}'.trim();
  }

  String _dateAndTime(Map<String, dynamic> booking) {
    final checkIn = '${booking['check_in_date'] ?? ''}'.trim();
    final checkOut = '${booking['check_out_date'] ?? ''}'.trim();
    final dateRaw = '${booking['date'] ?? ''}'.trim();
    final start = '${booking['start'] ?? ''}'.trim();
    final end = '${booking['end'] ?? ''}'.trim();
    if (checkIn.isNotEmpty && checkOut.isNotEmpty && start.isEmpty) {
      return '${bookingDate(checkIn)} - ${bookingDate(checkOut)}';
    }
    final datePart = bookingDate(dateRaw.isNotEmpty ? dateRaw : checkIn);
    if (start.isNotEmpty && end.isNotEmpty) {
      return '$datePart · ${bookingTime(start)} - ${bookingTime(end)}';
    }
    if (start.isNotEmpty) {
      return '$datePart · ${bookingTime(start)}';
    }
    return datePart;
  }

  bool _matchesQuery(Map<String, dynamic> booking, String rawQuery) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) return true;
    final facility = booking['facility'];
    final jobOrderService = facility is Map
        ? '${facility['job_order_service'] ?? ''}'
        : '';
    return _facilityName(booking).toLowerCase().contains(query) ||
        jobOrderService.toLowerCase().contains(query);
  }

  bool _matchesFilter(Map<String, dynamic> booking) =>
      _screen._statusFilter == 'all' ||
      _normalizedStatus(booking) == _screen._statusFilter;

  ({String label, Color bg, Color fg}) _statusBadgeStyle(String status) =>
      switch (status) {
        'pending' => (
          label: 'Pending',
          bg: const Color(0xFFEEF0F8),
          fg: const Color(0xFF1A1851),
        ),
        'approved' => (
          label: 'Approved',
          bg: const Color(0xFFFFF4D6),
          fg: const Color(0xFF7A5200),
        ),
        'completed' => (
          label: 'Completed',
          bg: const Color(0xFFE1F5EE),
          fg: const Color(0xFF085041),
        ),
        'rejected' => (
          label: 'Rejected',
          bg: const Color(0xFFEEF0F8),
          fg: const Color(0xFF17172A),
        ),
        'cancelled' => (
          label: 'Cancelled',
          bg: const Color(0xFFEEF0F8),
          fg: const Color(0xFF17172A),
        ),
        _ => (
          label: bookingStatus(status),
          bg: const Color(0xFFEEF0F8),
          fg: const Color(0xFF17172A),
        ),
      };

  void _openBookingFacilityPage() {
    if (widget.onBookFacility != null) {
      widget.onBookFacility!.call();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const BookingScaffold(
          title: 'Book a Facility',
          child: FacilitiesPage(),
        ),
      ),
    );
  }

  Future<void> _confirmAndCancelBooking(Map<String, dynamic> booking) async {
    final bookingId = '${booking['id'] ?? ''}'.trim();
    if (bookingId.isEmpty || _screen._cancellingId == bookingId) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel Booking?'),
        content: Text(
          'Cancel "${_facilityName(booking)}"? Your selected schedule will be released.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep Booking'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: HomeAppColors.navy,
              foregroundColor: HomeAppColors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Cancel Booking'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _screen.setCancellingId(bookingId);
    try {
      await widget.service.request('bookings/$bookingId/cancel/', body: {});
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Booking cancelled.')));
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$error')));
    } finally {
      if (mounted) _screen.setCancellingId(null);
    }
  }

  void _openBookingsSearch() {
    Navigator.of(context).push(
      searchZoomRoute<void>(
        ScopedSearchPage<Map<String, dynamic>>(
          searchFieldKey: const ValueKey('bookings-search-field'),
          hintText: 'Search your bookings\u2026',
          listenable: _screen._searchRevision,
          loadItems: () => _screen._loadedBookings,
          matches: _matchesQuery,
          itemBuilder: (_, booking) => _bookingCard(booking),
          emptyStateBuilder: (_) =>
              _emptyStateBody(showBookButton: false),
          noMatchesBuilder: (_, _) =>
              _emptyStateBody(showBookButton: false, forceFilteredEmpty: true),
        ),
      ),
    );
  }

  Widget _searchBar() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
    child: HeaderSearchButton(
      key: const ValueKey('bookings-search-bar'),
      asSearchBar: true,
      hint: 'Search your bookings\u2026',
      onPressed: _openBookingsSearch,
    ),
  );

  Widget _filterChips() => SingleChildScrollView(
    key: const ValueKey('bookings-filter-chips'),
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
    child: Row(
      children: [
        for (final (label, value) in _statusOptions)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Material(
              color: _screen._statusFilter == value
                  ? HomeAppColors.navy
                  : HomeAppColors.white,
              shape: StadiumBorder(
                side: BorderSide(
                  color: _screen._statusFilter == value
                      ? HomeAppColors.navy
                      : HomeAppColors.border,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey('bookings-chip-$value'),
                onTap: () => _screen.setStatusFilter(value),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: AppTypography.family,
                      fontSize: 13,
                      fontWeight: _screen._statusFilter == value
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: _screen._statusFilter == value
                          ? HomeAppColors.white
                          : HomeAppColors.navy,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _emptyStateBody({
    required bool showBookButton,
    bool forceFilteredEmpty = false,
  }) {
    final activeLabel = _statusOptions
        .firstWhere(
          (entry) => entry.$2 == _screen._statusFilter,
          orElse: () => ('All', 'all'),
        )
        .$1;
    final isAllEmpty = !forceFilteredEmpty && _screen._statusFilter == 'all';
    final title = forceFilteredEmpty
        ? 'No Matching Bookings'
        : isAllEmpty
        ? 'No Bookings Yet'
        : 'No $activeLabel Bookings';
    final hint = isAllEmpty
        ? 'Facility and service bookings will show here.'
        : 'Nothing here right now.';

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: Color(0xFFEEF0F8),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Iconsax.calendar_copy,
                size: 20,
                color: HomeAppColors.navy,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: AppTypography.family,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: HomeAppColors.navy,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: AppTypography.family,
                fontSize: 12,
                color: HomeAppColors.ink,
              ),
            ),
            if (isAllEmpty && showBookButton) ...[
              const SizedBox(height: 18),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: HomeAppColors.navy,
                  foregroundColor: HomeAppColors.white,
                  minimumSize: const Size(156, 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: AppTypography.family,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: _openBookingFacilityPage,
                child: const Text('Book a Facility'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _emptyState({required bool showBookButton}) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: _emptyStateBody(showBookButton: showBookButton),
      ),
    ),
  );

  Widget _bookingCard(Map<String, dynamic> booking) {
    final status = _normalizedStatus(booking);
    final badge = _statusBadgeStyle(status);
    final bookingId = '${booking['id'] ?? ''}'.trim();
    final isCancelling =
        bookingId.isNotEmpty && _screen._cancellingId == bookingId;
    final canCancel =
        status == 'pending' && booking['can_cancel'] != false;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => FacilityBookingStatusScreen(
                  booking: Map<String, dynamic>.from(booking),
                  service: widget.service,
                ),
              ),
            );
            if (mounted) _refresh();
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: 56,
                        height: 56,
                        child: ProductImage(
                          imageUrl: _facilityImage(booking),
                          fallbackIcon: Icons.event_note_outlined,
                          fallbackSize: 22,
                          fallbackColor: HomeAppColors.navy,
                          backgroundColor: const Color(0xFFEEF0F8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  _facilityName(booking),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: AppTypography.family,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: HomeAppColors.navy,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                key: ValueKey('booking-status-pill-$bookingId'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: badge.bg,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  badge.label,
                                  style: TextStyle(
                                    fontFamily: AppTypography.family,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: badge.fg,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _dateAndTime(booking),
                            style: const TextStyle(
                              fontFamily: AppTypography.family,
                              fontSize: 12,
                              color: HomeAppColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (canCancel) ...[
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: isCancelling
                        ? null
                        : () => _confirmAndCancelBooking(booking),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: HomeAppColors.navy,
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      minimumSize: const Size(double.infinity, 40),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: isCancelling
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Cancel Booking'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildView(BuildContext context) {
    final fromDrawer =
        widget.fromDrawer && (widget.user != null || widget.drawer != null);
    if (fromDrawer) {
      return FutureBuilder<Map<String, dynamic>>(
        future: _screen._future,
        builder: (context, snapshot) {
          final List<Widget> slivers;
          if (snapshot.connectionState != ConnectionState.done) {
            slivers = const [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              ),
            ];
          } else if (snapshot.hasError) {
            slivers = [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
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
                ),
              ),
            ];
          } else {
            final rawBookings = (snapshot.data?['bookings'] ?? []) as List;
            final bookings = rawBookings
                .whereType<Map>()
                .map((row) => Map<String, dynamic>.from(row))
                .toList(growable: false);
            final filtered = bookings
                .where(_matchesFilter)
                .toList(growable: false);
            slivers = [
              SliverToBoxAdapter(child: _filterChips()),
              if (filtered.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _emptyStateBody(showBookButton: bookings.isEmpty),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  sliver: SliverList.builder(
                    itemCount: filtered.length,
                    itemBuilder: (_, index) => _bookingCard(filtered[index]),
                  ),
                ),
            ];
          }
          return BookingScaffold(
            embedded: true,
            title: 'My Bookings',
            child: DrawerPageScaffold(
              title: 'My Bookings',
              user: widget.user,
              navyHeader: true,
              headerBottom: _searchBar(),
              onProfile: widget.onProfile,
              onSearch: widget.onSearch,
              onNotifications: widget.onNotifications,
              drawer: widget.drawer,
              scrollKey: const PageStorageKey('bookings-scroll'),
              onRefresh: _refresh,
              bodySlivers: slivers,
              body: const SizedBox.shrink(),
            ),
          );
        },
      );
    }
    return BookingScaffold(
      embedded: false,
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
          final rawBookings = (snapshot.data?['bookings'] ?? []) as List;
          final bookings = rawBookings
              .whereType<Map>()
              .map((row) => Map<String, dynamic>.from(row))
              .toList(growable: false);
          final filtered = bookings
              .where(_matchesFilter)
              .toList(growable: false);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _filterChips(),
              Expanded(
                child: RefreshIndicator(
                  color: RefreshIndicatorColors.foreground,
                  backgroundColor: RefreshIndicatorColors.background,
                  onRefresh: _refresh,
                  child: filtered.isEmpty
                      ? _emptyState(showBookButton: bookings.isEmpty)
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                          itemCount: filtered.length,
                          itemBuilder: (_, index) =>
                              _bookingCard(filtered[index]),
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
