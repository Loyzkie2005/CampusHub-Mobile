import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/session_controller.dart';
import '../models/product_notification_target.dart';
import '../services/notification_inbox_api.dart';
import '../services/order_service.dart';
import '../services/facility_booking_service.dart';
import '../services/seller_application_service.dart';
import '../theme/app_typography.dart';
import '../widgets/navigation/seller_drawer.dart';
import 'notification_product_page.dart';
import 'profile_details_pages.dart';
import 'facilities/facility_booking_status_screen.dart';
import 'seller_application_form.dart';
import 'seller_dashboard_page.dart';

Route<void> notificationInboxRoute(Widget page) => PageRouteBuilder<void>(
  settings: const RouteSettings(name: '/notifications'),
  pageBuilder: (_, _, _) => page,
  transitionDuration: const Duration(milliseconds: 300),
  reverseTransitionDuration: const Duration(milliseconds: 300),
  transitionsBuilder: (context, animation, _, child) =>
      MediaQuery.disableAnimationsOf(context)
      ? child
      : SlideTransition(
          position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(
            CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            ),
          ),
          child: child,
        ),
);

Future<void> openNotificationInbox(BuildContext context) => Navigator.of(
  context,
).push(notificationInboxRoute(const NotificationInboxPage()));

class NotificationInboxPage extends StatefulWidget {
  const NotificationInboxPage({
    super.key,
    this.api = const NotificationInboxApi(),
    this.captureSession = InboxSession.capture,
    this.openDestination,
  });
  final NotificationInboxApi api;
  final Future<InboxSession> Function() captureSession;
  final Future<void> Function(BuildContext, InboxSession, InboxNotice)?
  openDestination;

  @override
  State<NotificationInboxPage> createState() => _NotificationInboxPageState();
}

enum _InboxFilter { all, unread, orders, bookings }

class _NotificationInboxPageState extends State<NotificationInboxPage>
    with WidgetsBindingObserver {
  static const navy = Color(0xFF1A1851);
  static const ink = Color(0xFF17172A);
  static const bodyUnread = Color(0xFF344054);
  static const muted = Color(0xFF667085);
  static const surface = Color(0xFFF5F6FA);
  static const border = Color(0xFFE2E5EC);
  static const iconSurface = Color(0xFFF2F4F8);
  InboxSession? _session;
  List<InboxNotice> _rows = [];
  int _unreadCount = 0, _latestId = 0, _generation = 0;
  int? _nextBefore;
  _InboxFilter _filter = _InboxFilter.all;
  bool _loading = true, _busy = false, _selecting = false;
  final Set<int> _selectedIds = <int>{};
  String? _error;

  bool get _unread => _filter == _InboxFilter.unread;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    _generation++;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy) _load();
  }

  Future<void> _load({bool append = false}) async {
    final generation = ++_generation;
    final cursor = append ? _nextBefore : null;
    setState(() {
      _loading = true;
      _error = null;
      if (!append) {
        _rows = [];
        _nextBefore = null;
      }
    });
    try {
      final session = _session ?? await widget.captureSession();
      if (!mounted || generation != _generation) return;
      _session = session;
      final data = await widget.api.load(
        session,
        unread: _unread,
        before: cursor,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _rows = [..._rows, ...data.notices];
        _unreadCount = data.unreadCount;
        _latestId = data.latestId;
        _nextBefore = data.nextBefore;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _rows = [];
        _nextBefore = null;
        _unreadCount = 0;
        _latestId = 0;
        _error = error is InboxException
            ? error.message
            : 'Unable to load notifications. Try again.';
        _loading = false;
      });
    }
  }

  Future<void> _read({InboxNotice? notice}) async {
    final session = _session;
    if (_busy || _loading || session == null) return;
    setState(() => _busy = true);
    try {
      if (notice == null) {
        if (_latestId > 0) await widget.api.markAll(session, _latestId);
      } else {
        if (!notice.read) await widget.api.markRead(session, notice.id);
        if (!mounted) return;
        await (widget.openDestination ?? _openDestination)(
          context,
          session,
          notice,
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is InboxException
                  ? error.message
                  : 'This item is unavailable. Try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _load();
      }
    }
  }

  Future<void> _openDestination(
    BuildContext context,
    InboxSession session,
    InboxNotice notice,
  ) async {
    await session.verify();
    Widget page;
    final kind = notice.kind;
    final id = notice.targetId;
    if (kind == 'order_new') {
      final status = await const SellerApplicationService().status();
      if (status['is_approved_seller'] != true) {
        throw const InboxException('Active seller access is required.');
      }
      final user = SessionController.instance.user;
      if (user == null || user.id != session.userId) {
        throw const InboxException('Sign in again.');
      }
      page = SellerDashboardPage(
        user: user,
        initialDestination: SellerDestination.orders,
        onNotifications: () {
          if (mounted) openNotificationInbox(this.context);
        },
      );
    } else if (kind.startsWith('order_')) {
      final rows = await OrderService.fetchOrders();
      final matching = rows.where(
        (row) =>
            '${row['id']}' == id &&
            '${row['buyer_user_id']}' == '${session.userId}',
      );
      if (matching.isEmpty) {
        throw const InboxException('This order is no longer available.');
      }
      page = OrderDetailsPage(order: matching.first);
    } else if (kind.startsWith('booking_')) {
      final result = await const FacilityBookingService().request(
        'bookings/${Uri.encodeComponent(id)}/',
      );
      page = FacilityBookingStatusScreen(
        booking: Map<String, dynamic>.from(result['booking'] as Map),
      );
    } else if (kind.startsWith('seller_application_')) {
      final user = SessionController.instance.user;
      if (user == null || user.id != session.userId) {
        throw const InboxException('Sign in again.');
      }
      page = SellerApplicationForm(user: user);
    } else if (kind == 'product_approved' || kind == 'product_rejected') {
      final productId = int.tryParse(id);
      if (productId == null || productId <= 0) {
        throw const InboxException('This product is unavailable.');
      }
      page = NotificationProductPage(
        target: ProductNotificationTarget(
          productId: productId,
          recipientId: session.userId,
          type: kind,
          deliveryId: 'inbox-${notice.id}',
        ),
      );
    } else {
      throw const InboxException(
        'This notification has no available destination.',
      );
    }
    await session.verify();
    if (!context.mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  TextStyle _text(double size, {int weight = 400, Color color = navy}) =>
      InterTypography.sized(size, weight: weight, color: color);

  String _day(DateTime date) {
    final local = date.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    if (day == today) return 'Today';
    if (day == yesterday) return 'Yesterday';
    return 'Earlier';
  }

  Future<void> _markSingleReadOnly(InboxNotice notice) async {
    final session = _session;
    if (_busy || _loading || session == null || notice.read) return;
    setState(() => _busy = true);
    try {
      await widget.api.markRead(session, notice.id);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is InboxException
                  ? error.message
                  : 'Unable to update notification. Try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _load();
      }
    }
  }

  List<InboxNotice> get _visibleRows {
    switch (_filter) {
      case _InboxFilter.orders:
        return _rows
            .where(
              (n) => n.kind.startsWith('order_') || n.kind.startsWith('product_'),
            )
            .toList(growable: false);
      case _InboxFilter.bookings:
        return _rows
            .where((n) => n.kind.startsWith('booking_'))
            .toList(growable: false);
      case _InboxFilter.all:
      case _InboxFilter.unread:
        return _rows;
    }
  }

  void _selectFilter(_InboxFilter next) {
    if (_busy || _filter == next) return;
    final reloadNeeded =
        (_filter == _InboxFilter.unread) != (next == _InboxFilter.unread);
    setState(() => _filter = next);
    if (reloadNeeded) _load();
  }

  String _emptyTitle() {
    switch (_filter) {
      case _InboxFilter.unread:
        return 'No unread notifications';
      case _InboxFilter.orders:
        return 'No order notifications';
      case _InboxFilter.bookings:
        return 'No booking notifications';
      case _InboxFilter.all:
        return 'No notifications yet';
    }
  }

  String _emptySubtitle() {
    switch (_filter) {
      case _InboxFilter.unread:
        return 'You are all caught up.';
      case _InboxFilter.orders:
        return 'Marketplace order and product updates will appear here.';
      case _InboxFilter.bookings:
        return 'Facility reservation updates will appear here.';
      case _InboxFilter.all:
        return 'Order, booking and seller updates will appear here.';
    }
  }

  String _timeLabel(BuildContext context, DateTime date) {
    final local = date.toLocal();
    final now = DateTime.now();
    final loc = MaterialLocalizations.of(context);
    final bucket = _day(date);
    if (bucket == 'Today') {
      final diff = now.difference(local);
      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
    }
    if (bucket == 'Earlier') {
      return loc.formatShortDate(local);
    }
    return loc.formatTimeOfDay(TimeOfDay.fromDateTime(local));
  }

  IconData _icon(String kind) {
    if (kind.startsWith('booking_')) return Icons.calendar_today_outlined;
    if (kind.startsWith('seller_application_')) {
      return Icons.storefront_outlined;
    }
    if (kind.startsWith('product_')) return Icons.inventory_2_outlined;
    return Icons.shopping_bag_outlined;
  }

  Widget _fallbackIcon(String kind) =>
      Center(child: Icon(_icon(kind), size: 21, color: navy));

  Widget _leadingMedia(InboxNotice item) {
    final url = item.imageUrl;
    final hasImage = url != null && url.isNotEmpty;
    final box = Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: iconSurface,
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: hasImage
          ? Image.network(
              url,
              key: ValueKey('notification-thumb-${item.id}'),
              width: 48,
              height: 48,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _fallbackIcon(item.kind),
            )
          : _fallbackIcon(item.kind),
    );
    if (!hasImage) return box;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        box,
        Positioned(
          right: -3,
          bottom: -3,
          child: Container(
            width: 19,
            height: 19,
            decoration: BoxDecoration(
              color: navy,
              shape: BoxShape.circle,
              border: Border.all(
                color: item.read ? Colors.white : surface,
                width: 1.5,
              ),
            ),
            child: Icon(_icon(item.kind), size: 10, color: Colors.white),
          ),
        ),
      ],
    );
  }

  static final RegExp _legacyNewOrderPattern = RegExp(
    r'^(.+?)\s+ordered\s+(.+?)\s+x(\d+)\.?$',
    caseSensitive: false,
  );

  ({String title, String body}) _displayCopy(InboxNotice item) {
    if (item.kind == 'order_new' &&
        item.title.trim().toLowerCase() == 'new order') {
      final match = _legacyNewOrderPattern.firstMatch(item.body.trim());
      if (match != null) {
        final buyer = match.group(1)!.trim();
        final product = match.group(2)!.trim();
        final qty = match.group(3)!.trim();
        return (
          title: 'New order · $product ×$qty',
          body: 'Ordered by $buyer',
        );
      }
    }
    return (title: item.title, body: item.body);
  }

  Future<bool> _deleteNotice(InboxNotice notice, {bool reload = false}) async {
    final session = _session;
    if (_busy || _loading || session == null) return false;
    setState(() => _busy = true);
    var deleted = false;
    try {
      await widget.api.deleteNotice(session, notice.id);
      deleted = true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is InboxException
                  ? error.message
                  : 'Unable to delete notification. Try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          if (deleted && reload) {
            _rows = _rows.where((row) => row.id != notice.id).toList();
            if (!notice.read && _unreadCount > 0) _unreadCount--;
          }
        });
      }
    }
    return deleted;
  }

  Future<void> _showNoticeActions(InboxNotice item) async {
    if (_busy) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!item.read)
                ListTile(
                  leading: const Icon(Icons.done_rounded, color: navy),
                  title: Text('Mark as read', style: _text(14, weight: 500)),
                  onTap: () => Navigator.of(sheetContext).pop('read'),
                ),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: Color(0xFFB42318),
                ),
                title: Text(
                  'Delete notification',
                  style: _text(14, weight: 500, color: const Color(0xFFB42318)),
                ),
                onTap: () => Navigator.of(sheetContext).pop('delete'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'read') {
      await _markSingleReadOnly(item);
    } else if (choice == 'delete') {
      await _deleteNotice(item, reload: true);
    }
  }

  void _enterSelection({int? initialId}) {
    if (_busy || _loading) return;
    setState(() {
      _selecting = true;
      _selectedIds.clear();
      if (initialId != null) _selectedIds.add(initialId);
    });
  }

  void _exitSelection() {
    setState(() {
      _selecting = false;
      _selectedIds.clear();
    });
  }

  void _toggleSelected(int id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _toggleSelectAll() {
    final visibleIds = _visibleRows.map((row) => row.id).toSet();
    final allSelected =
        visibleIds.isNotEmpty && visibleIds.every(_selectedIds.contains);
    setState(() {
      if (allSelected) {
        _selectedIds.removeAll(visibleIds);
      } else {
        _selectedIds.addAll(visibleIds);
      }
    });
  }

  Future<void> _markSelectedRead() async {
    final session = _session;
    final ids = _rows
        .where((r) => _selectedIds.contains(r.id) && !r.read)
        .map((r) => r.id)
        .toList();
    if (_busy || _loading || session == null || ids.isEmpty) return;
    setState(() => _busy = true);
    try {
      await widget.api.markManyRead(session, ids);
      if (mounted) {
        setState(() {
          _selecting = false;
          _selectedIds.clear();
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is InboxException
                  ? error.message
                  : 'Unable to update notifications. Try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _load();
      }
    }
  }

  Future<void> _deleteSelected() async {
    final session = _session;
    final ids = _selectedIds.toList();
    if (_busy || _loading || session == null || ids.isEmpty) return;
    setState(() => _busy = true);
    try {
      await widget.api.deleteMany(session, ids);
      if (mounted) {
        setState(() {
          _selecting = false;
          _selectedIds.clear();
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is InboxException
                  ? error.message
                  : 'Unable to delete notifications. Try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _load();
      }
    }
  }

  Widget _notice(InboxNotice item) {
    final copy = _displayCopy(item);
    final isSelected = _selecting && _selectedIds.contains(item.id);
    final tile = Material(
      color: isSelected
          ? const Color(0xFFECEFF8)
          : (item.read ? Colors.white : surface),
      child: InkWell(
        key: ValueKey('notification-${item.id}'),
        onTap: _busy
            ? null
            : () => _selecting ? _toggleSelected(item.id) : _read(notice: item),
        onLongPress: _busy || _selecting
            ? null
            : () => _showNoticeActions(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (_selecting) ...[
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: isSelected ? navy : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? navy : const Color(0xFFCBD2DF),
                      width: 1.5,
                    ),
                  ),
                  child: isSelected
                      ? const Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: Colors.white,
                        )
                      : null,
                ),
                const SizedBox(width: 12),
              ],
              _leadingMedia(item),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            copy.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _text(
                              14,
                              weight: item.read ? 500 : 600,
                              color: item.read ? ink : navy,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _timeLabel(context, item.createdAt),
                          style: _text(11.5, color: muted).copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (!item.read) ...[
                          const SizedBox(width: 6),
                          Semantics(
                            label: 'Unread',
                            child: Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: navy,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      copy.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _text(13, color: item.read ? muted : bodyUnread),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (_selecting) return tile;
    return Dismissible(
      key: ValueKey('notification-swipe-${item.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _deleteNotice(item),
      onDismissed: (_) {
        if (!mounted) return;
        setState(() {
          _rows = _rows.where((row) => row.id != item.id).toList();
          if (!item.read && _unreadCount > 0) _unreadCount--;
        });
      },
      background: Container(
        color: const Color(0xFFFEF3F2),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: Color(0xFFB42318),
            ),
            const SizedBox(width: 6),
            Text(
              'Delete',
              style: _text(13, weight: 600, color: const Color(0xFFB42318)),
            ),
          ],
        ),
      ),
      child: tile,
    );
  }

  Widget _content() {
    if (_loading && _rows.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: navy));
    }
    if (_error != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: _text(14, color: muted),
              ),
              TextButton(onPressed: _load, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }
    final visible = _visibleRows;
    return RefreshIndicator(
      color: navy,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 4, bottom: 16),
        children: [
          if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 72),
              child: Column(
                children: [
                  const Icon(
                    Icons.notifications_none_rounded,
                    size: 44,
                    color: muted,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _emptyTitle(),
                    style: _text(16, weight: 600),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _emptySubtitle(),
                    style: _text(13, color: muted),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          for (var i = 0; i < visible.length; i++) ...[
            if (i == 0 ||
                _day(visible[i].createdAt) != _day(visible[i - 1].createdAt))
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Text(
                  _day(visible[i].createdAt),
                  style: _text(12, weight: 600, color: muted),
                ),
              ),
            _notice(visible[i]),
          ],
          if (_nextBefore != null)
            TextButton(
              onPressed: _loading || _busy ? null : () => _load(append: true),
              child: Text(_loading ? 'Loading…' : 'Load more'),
            ),
        ],
      ),
    );
  }

  Widget _filterPill(_InboxFilter value, String label) {
    final selected = _filter == value;
    return Material(
      color: selected ? navy : Colors.white,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? navy : border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _busy ? null : () => _selectFilter(value),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: selected ? Colors.transparent : surface,
        focusColor: selected ? Colors.transparent : surface,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            label,
            style: _text(
              13,
              weight: 500,
              color: selected ? Colors.white : navy,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleRows;
    final canMarkAll = !_busy && !_loading && _unreadCount > 0;
    final canSelect = !_busy && !_loading && visible.isNotEmpty;
    final allVisibleSelected =
        visible.isNotEmpty && visible.every((r) => _selectedIds.contains(r.id));
    final selectedUnreadCount = _rows
        .where((r) => _selectedIds.contains(r.id) && !r.read)
        .length;
    return Theme(
      data: InterTypography.theme(ThemeData.light()).copyWith(
        colorScheme: const ColorScheme.light(
          primary: navy,
          secondary: navy,
          surface: Colors.white,
        ),
        splashColor: const Color(0x121A1851),
        highlightColor: const Color(0x0A1A1851),
        hoverColor: const Color(0x0A1A1851),
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          systemOverlayStyle: SystemUiOverlayStyle.dark,
          backgroundColor: Colors.white,
          foregroundColor: navy,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          elevation: 0,
          titleSpacing: 0,
          leading: _selecting
              ? IconButton(
                  tooltip: 'Cancel selection',
                  icon: const Icon(Icons.close_rounded, color: navy),
                  onPressed: _busy ? null : _exitSelection,
                )
              : BackButton(
                  color: navy,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
          title: Text(
            _selecting
                ? (_selectedIds.isEmpty
                      ? 'Select'
                      : '${_selectedIds.length} selected')
                : 'Notifications',
            style: _text(20, weight: 600),
          ),
          actions: [
            if (_selecting)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: TextButton(
                  onPressed: _busy ? null : _toggleSelectAll,
                  child: Text(
                    allVisibleSelected ? 'Deselect all' : 'Select all',
                    style: _text(13, weight: 500, color: navy),
                  ),
                ),
              )
            else
              PopupMenuButton<String>(
                key: const ValueKey('notifications-menu'),
                tooltip: 'More options',
                color: Colors.white,
                surfaceTintColor: Colors.transparent,
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: border),
                ),
                icon: const Icon(Icons.more_vert_rounded, color: navy),
                onSelected: (value) {
                  if (value == 'read_all') {
                    _read();
                  } else if (value == 'select') {
                    _enterSelection();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem<String>(
                    value: 'read_all',
                    enabled: canMarkAll,
                    child: Row(
                      children: [
                        Icon(
                          Icons.done_all_rounded,
                          size: 18,
                          color: canMarkAll ? navy : muted,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Mark all as read',
                          style: _text(
                            13.5,
                            weight: 500,
                            color: canMarkAll ? ink : muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'select',
                    enabled: canSelect,
                    child: Row(
                      children: [
                        Icon(
                          Icons.checklist_rounded,
                          size: 18,
                          color: canSelect ? navy : muted,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Select',
                          style: _text(
                            13.5,
                            weight: 500,
                            color: canSelect ? ink : muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
        bottomNavigationBar: _selecting
            ? Builder(
                builder: (barContext) {
                  final mq = MediaQuery.of(barContext);
                  final bottomSafe = mq.padding.bottom > mq.viewPadding.bottom
                      ? mq.padding.bottom
                      : mq.viewPadding.bottom;
                  return Container(
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        top: BorderSide(color: Color(0xFFECEEF3)),
                      ),
                    ),
                    padding: EdgeInsets.fromLTRB(16, 12, 16, bottomSafe + 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 44,
                            child: OutlinedButton(
                              onPressed: _busy || selectedUnreadCount == 0
                                  ? null
                                  : _markSelectedRead,
                              style: OutlinedButton.styleFrom(
                                backgroundColor:
                                    _busy || selectedUnreadCount == 0
                                    ? const Color(0xFFF5F6FA)
                                    : Colors.white,
                                foregroundColor: navy,
                                disabledForegroundColor: muted,
                                side: BorderSide(
                                  color: _busy || selectedUnreadCount == 0
                                      ? border
                                      : const Color(0xFFD0D5DD),
                                ),
                                shape: const StadiumBorder(),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                              ),
                              child: Text(
                                'Mark as read',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _text(
                                  13.5,
                                  weight: 500,
                                  color: _busy || selectedUnreadCount == 0
                                      ? muted
                                      : navy,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SizedBox(
                            height: 44,
                            child: FilledButton(
                              onPressed: _busy || _selectedIds.isEmpty
                                  ? null
                                  : _deleteSelected,
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFB42318),
                                disabledBackgroundColor: const Color(
                                  0xFFF2F4F8,
                                ),
                                foregroundColor: Colors.white,
                                disabledForegroundColor: muted,
                                elevation: 0,
                                shape: const StadiumBorder(),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                              ),
                              child: Text(
                                _selectedIds.isEmpty
                                    ? 'Delete'
                                    : 'Delete (${_selectedIds.length})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _text(
                                  13.5,
                                  weight: 600,
                                  color: _busy || _selectedIds.isEmpty
                                      ? muted
                                      : Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              )
            : null,
        body: SafeArea(
          top: false,
          child: GetBuilder<SessionController>(
            init: SessionController.instance,
            global: false,
            autoRemove: false,
            builder: (controller) {
              if (_session != null &&
                  controller.user?.id != _session!.userId) {
                return Center(
                  child: Text(
                    'Your session changed. Reopen notifications.',
                    style: _text(14),
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!_selecting)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: Row(
                        children: [
                          _filterPill(_InboxFilter.all, 'All'),
                          const SizedBox(width: 8),
                          _filterPill(
                            _InboxFilter.unread,
                            'Unread ($_unreadCount)',
                          ),
                          const SizedBox(width: 8),
                          _filterPill(_InboxFilter.orders, 'Orders'),
                          const SizedBox(width: 8),
                          _filterPill(_InboxFilter.bookings, 'Bookings'),
                        ],
                      ),
                    ),
                  Expanded(child: _content()),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
