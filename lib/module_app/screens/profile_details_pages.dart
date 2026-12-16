import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../widgets/notification_permission_sheet.dart';
import '../services/auth_service.dart';
import '../services/order_service.dart';
import '../services/product_service.dart';
import '../controllers/chat_controller.dart';
import '../controllers/theme_controller.dart';
import '../controllers/session_controller.dart';
import '../models/product_item.dart';
import '../theme/app_typography.dart';
import '../widgets/home/home_preview_cards.dart';
import '../widgets/product_image.dart';
import '../widgets/profile/profile_widgets.dart';
import '../widgets/navigation/drawer_page_scaffold.dart';
import '../widgets/navigation/drawer_route.dart';
import '../widgets/navigation/header_search_button.dart';
import '../widgets/navigation/scoped_search_page.dart';
import '../widgets/orders/order_proof_dialog.dart';
import '../widgets/orders/order_rate_dialog.dart';
import 'components/account_recovery_dialog.dart';
import 'messages_screen.dart';
import 'profile_setup_screen.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/profile_details_pages_controllers.dart';

class ProfileInformationPage extends StatelessWidget {
  const ProfileInformationPage({
    super.key,
    required this.title,
    required this.paragraphs,
  });
  final String title;
  final List<String> paragraphs;
  @override
  Widget build(BuildContext context) => ProfileDetailScaffold(
    title: title,
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        for (final text in paragraphs)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: SelectableText(text, style: ProfileStyle.text(14)),
          ),
      ],
    ),
  );
}

class PersonalInformationPage extends StatefulWidget {
  const PersonalInformationPage({super.key, required this.user});
  final AuthUser user;
  @override
  State<PersonalInformationPage> createState() =>
      _PersonalInformationPageState();
}

class _PersonalInformationPageState extends State<PersonalInformationPage> {
  late final PersonalInformationPageController _screen =
      PersonalInformationPageController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<PersonalInformationPageController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );
  @override
  void dispose() {
    _screen.onDelete();
    super.dispose();
  }

  static final _phMobilePattern = RegExp(
    r'^(?:\+?63|0)?(9\d{2})(\d{3})(\d{4})$',
  );

  static String _displayPhoneNumber(String raw) {
    final value = raw.trim();
    final match = _phMobilePattern.firstMatch(
      value.replaceAll(RegExp(r'[\s().-]'), ''),
    );
    return match == null ? value : '+63 ${match[1]} ${match[2]} ${match[3]}';
  }

  Future<void> _verifyEmail() async {
    final user = _screen._user;
    final token = await SessionController.instance.loadChatToken();
    if (!mounted || token == null || token.isEmpty) return;
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ProfileTheme(
        child: AccountRecoveryDialog(
          initialEmail: user.email,
          initialPhone: user.contactNumber,
          verificationToken: token,
        ),
      ),
    );
    final refreshed = await SessionController.instance.loadUser();
    if (mounted && refreshed != null) {
      _screen.change(() => _screen._user = refreshed);
    }
  }

  Widget _informationSection(String title, List<Widget> rows) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: Text(title, style: ProfileStyle.text(15, weight: 600)),
      ),
      const SizedBox(height: 4),
      for (var index = 0; index < rows.length; index++) ...[
        if (index > 0)
          const Divider(height: 1, thickness: 1, color: ProfileStyle.border),
        rows[index],
      ],
    ],
  );

  Widget _fieldRow({
    required String label,
    required String value,
    String? detail,
    Widget? action,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: ProfileStyle.text(12, color: ProfileStyle.secondary),
              ),
              const SizedBox(height: 2),
              SelectableText(
                value.isEmpty ? 'Not provided' : value,
                style: ProfileStyle.text(
                  14,
                  weight: 500,
                  color: value.isEmpty
                      ? ProfileStyle.secondary
                      : HomeAppColors.primaryText,
                ),
              ),
              if (detail != null) ...[
                const SizedBox(height: 2),
                SelectableText(
                  detail,
                  style: ProfileStyle.text(12, color: ProfileStyle.secondary),
                ),
              ],
            ],
          ),
        ),
        if (action != null) ...[const SizedBox(width: 12), action],
      ],
    ),
  );

  Widget _buildView(BuildContext context) {
    final user = _screen._user;
    final isStudent = user.userType == 'student';
    final showStudentId = isStudent || user.profileStudentId.isNotEmpty;
    final institutionalId = user.institutionalId.isEmpty
        ? null
        : 'Institutional ID: ${user.institutionalId}';
    final email = user.email.trim();
    final hasEmail = email.isNotEmpty;
    final identityRows = [
      _fieldRow(label: 'Full name', value: user.fullName),
      _fieldRow(
        label: 'Username',
        value: user.studentId,
        detail: showStudentId ? null : institutionalId,
      ),
      if (showStudentId)
        _fieldRow(
          label: 'Student ID',
          value: user.profileStudentId,
          detail: institutionalId,
        ),
      _fieldRow(label: 'Account type', value: profileAccountType(user)),
      _fieldRow(
        label: 'Email address',
        value: email,
        detail: hasEmail
            ? (user.emailVerified ? 'Verified' : 'Unverified')
            : null,
        action: hasEmail && !user.emailVerified
            ? Tooltip(
                message: 'Verify email address',
                child: TextButton(
                  onPressed: _verifyEmail,
                  style: TextButton.styleFrom(
                    foregroundColor: ProfileStyle.navy,
                    textStyle: ProfileStyle.text(13, weight: 600),
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  child: const Text('Verify'),
                ),
              )
            : null,
      ),
      _fieldRow(
        label: 'Phone number',
        value: _displayPhoneNumber(user.contactNumber),
      ),
    ];
    final academicRows = [
      if (user.program.isNotEmpty || isStudent)
        _fieldRow(
          label: 'Program',
          value: user.program.isEmpty ? 'Unassigned' : user.program,
          detail: user.program.isNotEmpty && user.major.isNotEmpty
              ? 'Major: ${user.major}'
              : null,
        ),
      if (isStudent)
        _fieldRow(label: 'Year & section', value: user.yearSection),
    ];

    return ProfileDetailScaffold(
      title: 'Personal Information',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          _informationSection('Identity', identityRows),
          if (academicRows.isNotEmpty) ...[
            const SizedBox(height: 24),
            _informationSection('Academic information', academicRows),
          ],
          const SizedBox(height: 24),
          ExpansionTile(
            title: Text(
              'About account verification',
              style: ProfileStyle.text(13, weight: 600),
            ),
            minTileHeight: 48,
            iconColor: ProfileStyle.secondary,
            collapsedIconColor: ProfileStyle.secondary,
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 12),
            shape: const Border(),
            collapsedShape: const Border(),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'CampusHub uses six-digit codes to verify your email address and help you recover your account. You can also request a recovery code by SMS using your Philippine mobile number.',
                style: ProfileStyle.text(12, color: ProfileStyle.secondary),
              ),
              const SizedBox(height: 8),
              Text(
                'Your name and email are managed through your account. Use Edit Profile to update your academic information and phone number.',
                style: ProfileStyle.text(12, color: ProfileStyle.secondary),
              ),
            ],
          ),
          const Divider(height: 1, thickness: 1, color: ProfileStyle.border),
          TextButton(
            onPressed: () async {
              final saved = await Navigator.of(context).push<AuthUser>(
                MaterialPageRoute(
                  builder: (_) => ProfileTheme(
                    child: ProfileSetupScreen(editingUser: user),
                  ),
                ),
              );
              if (saved != null && mounted) {
                _screen.change(() => _screen._user = saved);
              }
            },
            style: TextButton.styleFrom(
              foregroundColor: ProfileStyle.navy,
              textStyle: ProfileStyle.text(13, weight: 600),
              alignment: AlignmentDirectional.centerStart,
              minimumSize: const Size(48, 48),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            child: const Text('Edit Profile'),
          ),
        ],
      ),
    );
  }
}

class AccountSecurityPage extends StatefulWidget {
  const AccountSecurityPage({
    super.key,
    required this.user,
    this.embedded = false,
  });
  final AuthUser user;
  final bool embedded;
  @override
  State<AccountSecurityPage> createState() => _AccountSecurityPageState();
}

class _AccountSecurityPageState extends State<AccountSecurityPage> {
  late final AccountSecurityPageController _screen =
      AccountSecurityPageController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<AccountSecurityPageController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );
  @override
  void dispose() {
    _screen.onDelete();
    super.dispose();
  }

  Future<void> _recover() async {
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ProfileTheme(
        child: AccountRecoveryDialog(
          initialEmail: _screen._user.email,
          initialPhone: _screen._user.contactNumber,
          allowUsernameRecovery: false,
        ),
      ),
    );
    final saved = await SessionController.instance.loadUser();
    if (mounted && saved != null) _screen.change(() => _screen._user = saved);
  }

  Widget _buildView(BuildContext context) => ProfileDetailScaffold(
    title: 'Account & Security',
    embedded: widget.embedded,
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(_screen._user.email, style: ProfileStyle.text(14, weight: 600)),
        ProfileSection(
          title: 'SECURITY',
          children: [
            ProfileNavRow(
              icon: Icons.lock_outline_rounded,
              title: 'Reset Password',
              subtitle:
                  'Verify via email or SMS before creating a new password',
              onTap: () => _recover(),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          'If CampusHub says your login has expired, log out and sign in again.',
          style: ProfileStyle.text(13, color: ProfileStyle.secondary),
        ),
      ],
    ),
  );
}

typedef OrderListLoader = Future<List<Map<String, dynamic>>> Function();
typedef OrderCancelHandler =
    Future<Map<String, dynamic>> Function(int orderId, {String? reason});
typedef ProductCatalogLoader = Future<List<ProductItem>> Function();

class ProfileOrdersPage extends StatefulWidget {
  const ProfileOrdersPage({
    super.key,
    this.fromDrawer = false,
    this.user,
    this.onProfile,
    this.onSearch,
    this.onNotifications,
    this.onBrowseProducts,
    this.loadOrders,
    this.cancelOrder,
    this.loadProducts,
    this.drawer,
  });
  final bool fromDrawer;
  final AuthUser? user;
  final VoidCallback? onProfile, onSearch, onNotifications, onBrowseProducts;
  final OrderListLoader? loadOrders;
  final OrderCancelHandler? cancelOrder;
  final ProductCatalogLoader? loadProducts;
  final Widget? drawer;
  @override
  State<ProfileOrdersPage> createState() => _ProfileOrdersPageState();
}

class _ProfileOrdersPageState extends State<ProfileOrdersPage> {
  static const _statusOptions = <(String label, String value)>[
    ('All', 'all'),
    ('Pending', 'pending'),
    ('Processing', 'processing'),
    ('Ready', 'ready_for_pickup'),
    ('Completed', 'completed'),
    ('Cancelled', 'cancelled'),
  ];

  late final ProfileOrdersPageController _screen = ProfileOrdersPageController(
    () => widget,
  );

  @override
  void dispose() {
    _screen.onDelete();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GetBuilder<ProfileOrdersPageController>(
    init: _screen,
    global: false,
    autoRemove: false,
    builder: (_) => _buildView(context),
  );

  String _normalizedStatus(Map<String, dynamic> order) =>
      '${order['status'] ?? ''}'.trim().toLowerCase().replaceAll(
        RegExp(r'[\s-]+'),
        '_',
      );

  bool _matchesStatus(Map<String, dynamic> order, String filter) {
    if (filter == 'all') return true;
    final status = _normalizedStatus(order);
    final ready = status == 'ready' || status == 'ready_for_pickup';
    // A received order is done from the buyer's side: it shows under
    // Completed (badge "Received") until the seller records the payment.
    final received = ready && _isReceived(order);
    return switch (filter) {
      'pending' => status == 'pending' || status == 'placed',
      'processing' =>
        status == 'processing' ||
            status == 'preparing' ||
            status == 'confirmed' ||
            status == 'accepted',
      'ready_for_pickup' => ready && !received,
      'completed' => status == 'completed' || status == 'delivered' || received,
      'cancelled' =>
        status == 'cancelled' ||
            status == 'canceled' ||
            status == 'declined' ||
            status == 'rejected',
      _ => status == filter,
    };
  }

  bool _matchesQuery(Map<String, dynamic> order, String rawQuery) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) return true;
    final fields = [
      '${order['product_name'] ?? ''}',
      _cardOptionText(order),
      '${order['order_code'] ?? ''}',
      '${order['code'] ?? ''}',
      '${order['seller_name'] ?? ''}',
      '${order['status'] ?? ''}',
    ];
    return fields.any((field) => field.toLowerCase().contains(query));
  }

  String _formatMoney(Object? rawValue) =>
      (double.tryParse('${rawValue ?? ''}') ?? 0).toStringAsFixed(2);

  ({String label, Color bg, Color fg, Color border}) _statusBadge(
    Map<String, dynamic> order,
  ) {
    final status = _normalizedStatus(order);
    if ((status == 'ready_for_pickup' || status == 'ready') &&
        _isReceived(order)) {
      return (
        label: 'Received',
        bg: const Color(0xFFE1F5EE),
        fg: const Color(0xFF085041),
        border: const Color(0xFFB7E4D3),
      );
    }
    return switch (status) {
      'pending' => (
        label: 'Pending',
        bg: HomeAppColors.bundlePaleGold,
        fg: HomeAppColors.bundleGoldBrown,
        border: const Color(0xFFF3D58D),
      ),
      'processing' || 'preparing' || 'confirmed' => (
        label: 'Processing',
        bg: HomeAppColors.bundleDivider,
        fg: HomeAppColors.navy,
        border: const Color(0xFFD5DAF0),
      ),
      'ready_for_pickup' || 'ready' => (
        label: 'Ready',
        bg: HomeAppColors.bundleDivider,
        fg: HomeAppColors.navy,
        border: const Color(0xFFD5DAF0),
      ),
      'completed' => (
        label: 'Completed',
        bg: HomeAppColors.successBg,
        fg: HomeAppColors.success,
        border: const Color(0xFFBBE7CB),
      ),
      'cancelled' => (
        label: 'Cancelled',
        bg: const Color(0xFFFEF2F2),
        fg: HomeAppColors.error,
        border: const Color(0xFFFECACA),
      ),
      _ => (
        label: '${order['status_label'] ?? order['status'] ?? 'Pending'}',
        bg: HomeAppColors.bundleLight,
        fg: HomeAppColors.ink,
        border: HomeAppColors.border,
      ),
    };
  }

  String _cardOptionText(Map<String, dynamic> order) {
    final hasExplicitOption =
        (order['option'] as String?)?.trim().isNotEmpty == true;
    final customization = order['customization'];
    final hasCustomization =
        customization is Map &&
        (((customization['summary'] as String?)?.trim().isNotEmpty ?? false) ||
            (customization['selections'] is List &&
                (customization['selections'] as List).isNotEmpty));
    if (!hasExplicitOption && !hasCustomization) return '';
    final resolved = _orderOption(order);
    if (resolved == 'Order' ||
        resolved.toLowerCase() == 'bundle' ||
        resolved.toLowerCase() == 'regular') {
      return '';
    }
    return resolved;
  }

  void _browseProducts() {
    if (widget.onBrowseProducts != null) {
      widget.onBrowseProducts!.call();
      return;
    }
    Navigator.of(context).maybePop();
  }

  void _clearSearchAndFilters() {
    _screen.clearFilters();
  }

  /// Buyer: rate a received order (stars + comment), then refresh the list.
  Future<void> _rateOrder(Map<String, dynamic> order) async {
    final orderId = int.tryParse('${order['id'] ?? ''}');
    if (orderId == null) return;
    final done = await showOrderRateDialog(
      context,
      productName: '${order['product_name'] ?? 'order'}',
      onSubmit: (stars, comment) =>
          OrderService.rateOrder(orderId, stars, comment),
    );
    if (!done || !mounted) return;
    await _screen.reloadOrders();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Thanks for your rating!')));
  }

  bool _isReceived(Map<String, dynamic> order) =>
      order['buyer_received_at'] != null &&
      '${order['buyer_received_at']}'.isNotEmpty;

  Widget _rateButton(Map<String, dynamic> order) => SizedBox(
    height: 36,
    child: FilledButton(
      key: ValueKey('purchase-rate-${order['id']}'),
      style: FilledButton.styleFrom(
        backgroundColor: HomeAppColors.navy,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: ProfileStyle.text(13, weight: 600, color: Colors.white),
      ),
      onPressed: () => _rateOrder(order),
      child: const Text('Rate'),
    ),
  );

  Widget _ratedStars(Map<String, dynamic> order) {
    final stars = int.tryParse('${order['rating'] ?? ''}') ?? 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            i <= stars ? Icons.star_rounded : Icons.star_border_rounded,
            size: 16,
            color: i <= stars ? HomeAppColors.gold : HomeAppColors.border,
          ),
      ],
    );
  }

  /// Buyer: "Order Received" with an optional photo, then refresh the list.
  Future<void> _confirmReceived(Map<String, dynamic> order) async {
    final orderId = int.tryParse('${order['id'] ?? ''}');
    if (orderId == null) return;
    final done = await showOrderProofDialog(
      context,
      icon: Icons.inventory_2_outlined,
      title: 'Did You Get Your Order?',
      message: 'Confirm you received your ${order['product_name'] ?? 'order'}.',
      confirmLabel: 'Yes, Received',
      photoRequired: false,
      showPhoto: false,
      onSubmit: (_) => OrderService.markReceived(orderId),
    );
    if (!done || !mounted) return;
    await _screen.reloadOrders();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Thanks! Order marked as received.')),
    );
  }

  Future<void> _confirmAndCancelOrder(Map<String, dynamic> order) async {
    final orderId = int.tryParse('${order['id'] ?? ''}');
    if (orderId == null || _screen._cancellingOrderId == orderId) return;
    final productName = '${order['product_name'] ?? 'this order'}';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel Order?'),
        content: Text(
          'Cancel "$productName"? Reserved stock will be returned.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep Order'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: HomeAppColors.navy,
              foregroundColor: HomeAppColors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Cancel Order'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _screen.setCancellingOrder(orderId);
    try {
      final cancel =
          widget.cancelOrder ??
          (id, {reason}) => OrderService.cancelOrder(id, reason: reason);
      final updated = await cancel(orderId);
      if (!mounted) return;
      _screen.applyUpdatedOrder(updated);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Order cancelled.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
      await _screen.reloadOrders();
    } finally {
      if (mounted) _screen.setCancellingOrder(null);
    }
  }

  Future<void> _messageSeller(Map<String, dynamic> order) async {
    try {
      final productId = int.tryParse('${order['product_id'] ?? ''}');
      if (productId != null) {
        await ProductService.ensureBuyerIntent(productId, 'chat');
      }
      final ready = await ChatController.instance.initialize();
      if (!ready) {
        throw const ChatException('Please log in again to use chat.');
      }
      if (!mounted) return;
      final sellerRef = '${order['seller_ref'] ?? ''}'.trim();
      if (sellerRef.isEmpty) {
        await Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const MessagesPage()));
        return;
      }
      final sellerName = '${order['seller_name'] ?? ''}'.trim();
      final productName = '${order['product_name'] ?? 'Order'}'.trim();
      final conversation = await ChatController.instance.createConversation(
        participantActorKey: sellerRef,
        participantDisplayName: sellerName.isEmpty
            ? 'CampusHub Seller'
            : sellerName,
        contextKey: productId == null
            ? 'product-name:$productName'
            : 'product:$productId',
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatConversationScreen(conversation: conversation),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _openOrderDetails(Map<String, dynamic> order) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderDetailsPage(
          order: order,
          onOrderUpdated: _screen.applyUpdatedOrder,
          cancelOrder: widget.cancelOrder,
          loadProducts: widget.loadProducts,
        ),
      ),
    );
  }

  void _openPurchasesSearch() {
    Navigator.of(context).push(
      searchZoomRoute<void>(
        ScopedSearchPage<Map<String, dynamic>>(
          searchFieldKey: const ValueKey('purchases-search-field'),
          hintText: 'Search your purchases\u2026',
          listenable: _screen._searchRevision,
          loadItems: () => _screen._loadedOrders,
          matches: _matchesQuery,
          itemBuilder: (_, order) => _orderCard(order),
          emptyStateBuilder: (_) => _emptyStateBody(filtered: false),
          noMatchesBuilder: (_, _) =>
              _emptyStateBody(filtered: true, inSearch: true),
        ),
      ),
    );
  }

  Widget _searchBar() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
    child: HeaderSearchButton(
      key: const ValueKey('purchases-search-bar'),
      asSearchBar: true,
      hint: 'Search your purchases\u2026',
      onPressed: _openPurchasesSearch,
    ),
  );

  // Chips show how many orders each filter holds (e.g. "Pending 3").
  Widget _filterChips([List<Map<String, dynamic>> orders = const []]) =>
      SingleChildScrollView(
        key: const ValueKey('purchases-filter-chips'),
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
                    key: ValueKey('purchases-chip-$value'),
                    onTap: () => _screen.setStatusFilter(value),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Text(
                        () {
                          final count = orders
                              .where((order) => _matchesStatus(order, value))
                              .length;
                          return count > 0 ? '$label $count' : label;
                        }(),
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

  Widget _emptyStateBody({required bool filtered, bool inSearch = false}) =>
      Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: HomeAppColors.bundleDivider,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Iconsax.bag_2_copy,
                  size: 30,
                  color: HomeAppColors.navy,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                filtered ? 'No Matching Purchases' : 'No Purchases Yet',
                textAlign: TextAlign.center,
                style: ProfileStyle.text(
                  17,
                  weight: 700,
                  color: HomeAppColors.navy,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                filtered
                    ? 'Try another search keyword or status filter.'
                    : 'Orders you place will show here.',
                textAlign: TextAlign.center,
                style: ProfileStyle.text(13.5, color: HomeAppColors.ink),
              ),
              const SizedBox(height: 20),
              if (filtered && !inSearch)
                OutlinedButton(
                  onPressed: _clearSearchAndFilters,
                  child: const Text('Clear Filters'),
                )
              else if (!filtered)
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: HomeAppColors.navy,
                    foregroundColor: HomeAppColors.white,
                    minimumSize: const Size(164, 46),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    textStyle: ProfileStyle.text(
                      13.5,
                      weight: 600,
                      color: HomeAppColors.white,
                    ),
                  ),
                  onPressed: _browseProducts,
                  child: const Text('Browse Products'),
                ),
            ],
          ),
        ),
      );

  Widget _emptyState({required bool filtered}) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: _emptyStateBody(filtered: filtered),
      ),
    ),
  );

  // Small button on the left of the price row.
  ButtonStyle get _compactAction => OutlinedButton.styleFrom(
    minimumSize: const Size(0, 36),
    padding: const EdgeInsets.symmetric(horizontal: 14),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    foregroundColor: HomeAppColors.navy,
    side: const BorderSide(color: HomeAppColors.navy),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    textStyle: ProfileStyle.text(13, weight: 600, color: HomeAppColors.navy),
  );

  Widget? _cardAction(Map<String, dynamic> order) {
    final status = _normalizedStatus(order);
    final orderId = int.tryParse('${order['id'] ?? ''}');
    final isCancelling =
        orderId != null && _screen._cancellingOrderId == orderId;
    if (status == 'pending') {
      return SizedBox(
        height: 36,
        child: OutlinedButton(
          style: _compactAction,
          onPressed: orderId == null || isCancelling
              ? null
              : () => _confirmAndCancelOrder(order),
          child: isCancelling
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Cancel Order'),
        ),
      );
    }
    if (status == 'ready_for_pickup' || status == 'ready') {
      final meetup = order['fulfillment_method'] == 'seller_delivery';
      if (_isReceived(order)) {
        // Received: rate it (or show the stars already given).
        return order['rating'] == null
            ? _rateButton(order)
            : _ratedStars(order);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            meetup ? 'Pay cash on meet-up' : 'Pay cash on pickup',
            style: ProfileStyle.text(11.5, color: HomeAppColors.ink),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 36,
            child: FilledButton(
              key: ValueKey('purchase-received-button-${order['id']}'),
              style: FilledButton.styleFrom(
                backgroundColor: HomeAppColors.navy,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                textStyle: ProfileStyle.text(
                  13,
                  weight: 600,
                  color: Colors.white,
                ),
              ),
              onPressed: () => _confirmReceived(order),
              child: const Text('Order Received'),
            ),
          ),
        ],
      );
    }
    if (status == 'completed' && order['rating'] == null) {
      return _rateButton(order);
    }
    if (status == 'completed') {
      return SizedBox(
        height: 36,
        child: OutlinedButton.icon(
          style: _compactAction,
          onPressed: () => _messageSeller(order),
          icon: const Icon(Iconsax.message_text_copy, size: 17),
          label: const Text('Message Seller'),
        ),
      );
    }
    return null;
  }

  Widget _orderCard(Map<String, dynamic> order) {
    final optionText = _cardOptionText(order);
    final badge = _statusBadge(order);
    final action = _cardAction(order);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: ProfileStyle.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openOrderDetails(order),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: ProductImage(
                          imageUrl: '${order['image_url'] ?? ''}',
                          fallbackIcon: Iconsax.bag_2_copy,
                          fallbackSize: 24,
                          fallbackColor: HomeAppColors.navy,
                          backgroundColor: HomeAppColors.bundleDivider,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${order['product_name'] ?? 'Product'}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: ProfileStyle.text(
                              14,
                              weight: 600,
                              color: HomeAppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'x${order['quantity'] ?? 1}',
                            style: ProfileStyle.text(
                              12,
                              color: HomeAppColors.ink,
                            ),
                          ),
                          if (optionText.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              optionText,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: ProfileStyle.text(
                                12,
                                color: ProfileStyle.secondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Status badge, price, then the action button.
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: badge.bg,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: badge.border),
                          ),
                          child: Text(
                            badge.label,
                            style: ProfileStyle.text(
                              12,
                              weight: 600,
                              color: badge.fg,
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          '\u20b1${_formatMoney(order['total_price'])}',
                          style: ProfileStyle.text(
                            15,
                            weight: 700,
                            color: HomeAppColors.navy,
                          ),
                        ),
                        // Action button under the price, right-aligned.
                        if (action != null) ...[
                          const SizedBox(height: 10),
                          action,
                        ],
                      ],
                    ),
                  ],
                ),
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
      return FutureBuilder<List<Map<String, dynamic>>>(
        future: _screen._orders,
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
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Unable to load your purchases.',
                          textAlign: TextAlign.center,
                          style: ProfileStyle.text(
                            14,
                            weight: 600,
                            color: HomeAppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: _screen.reloadOrders,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ];
          } else {
            final orders = snapshot.data ?? [];
            final filtered = orders
                .where((order) => _matchesStatus(order, _screen._statusFilter))
                .toList(growable: false);
            slivers = [
              SliverToBoxAdapter(child: _filterChips(orders)),
              if (orders.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _emptyStateBody(filtered: false),
                )
              else if (filtered.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _emptyStateBody(filtered: true),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  sliver: SliverList.builder(
                    itemCount: filtered.length,
                    itemBuilder: (_, index) => _orderCard(filtered[index]),
                  ),
                ),
            ];
          }
          return ProfileDetailScaffold(
            embedded: true,
            title: 'My Purchases',
            child: DrawerPageScaffold(
              title: 'My Purchases',
              user: widget.user,
              navyHeader: true,
              headerBottom: _searchBar(),
              onProfile: widget.onProfile,
              onSearch: widget.onSearch,
              onNotifications: widget.onNotifications,
              drawer: widget.drawer,
              scrollKey: const PageStorageKey('purchases-scroll'),
              onRefresh: _screen.reloadOrders,
              bodySlivers: slivers,
              body: const SizedBox.shrink(),
            ),
          );
        },
      );
    }
    return ProfileDetailScaffold(
      embedded: false,
      title: 'My Purchases',
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _screen._orders,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Unable to load your purchases.',
                      textAlign: TextAlign.center,
                      style: ProfileStyle.text(
                        14,
                        weight: 600,
                        color: HomeAppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _screen.reloadOrders,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }
          final orders = snapshot.data ?? [];
          final filtered = orders
              .where((order) => _matchesStatus(order, _screen._statusFilter))
              .toList(growable: false);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _filterChips(orders),
              Expanded(
                child: RefreshIndicator(
                  color: HomeAppColors.navy,
                  onRefresh: _screen.reloadOrders,
                  child: orders.isEmpty
                      ? _emptyState(filtered: false)
                      : filtered.isEmpty
                      ? _emptyState(filtered: true)
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                          itemCount: filtered.length,
                          itemBuilder: (_, index) =>
                              _orderCard(filtered[index]),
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

class OrderDetailsPage extends StatefulWidget {
  const OrderDetailsPage({
    super.key,
    required this.order,
    this.onOrderUpdated,
    this.cancelOrder,
    this.loadProducts,
  });

  final Map<String, dynamic> order;
  final ValueChanged<Map<String, dynamic>>? onOrderUpdated;
  final OrderCancelHandler? cancelOrder;
  final ProductCatalogLoader? loadProducts;

  @override
  State<OrderDetailsPage> createState() => _OrderDetailsPageState();
}

class _OrderDetailsPageState extends State<OrderDetailsPage> {
  late final Map<String, dynamic> _order = Map<String, dynamic>.from(
    widget.order,
  );
  bool _buyingAgain = false;

  String _formatMoney(Object? raw) =>
      (double.tryParse('${raw ?? ''}') ?? 0).toStringAsFixed(2);

  String _formatStamp(Object? raw) {
    final text = '${raw ?? ''}'.trim();
    if (text.isEmpty) return '';
    final dt = DateTime.tryParse(text)?.toLocal();
    if (dt == null) return text;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year} $hour12:$min $period';
  }

  String _normalizedStatus() => '${_order['status'] ?? ''}'
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[\s-]+'), '_');

  bool get _canConfirmReceived {
    final status = _normalizedStatus();
    return (status == 'ready_for_pickup' || status == 'ready') &&
        _order['buyer_received_at'] == null &&
        int.tryParse('${_order['id'] ?? ''}') != null;
  }

  Future<void> _confirmReceived() async {
    final orderId = int.parse('${_order['id']}');
    Map<String, dynamic>? updated;
    final done = await showOrderProofDialog(
      context,
      icon: Icons.inventory_2_outlined,
      title: 'Did You Get Your Order?',
      message:
          'Confirm you received your ${_order['product_name'] ?? 'order'}.',
      confirmLabel: 'Yes, Received',
      photoRequired: false,
      showPhoto: false,
      onSubmit: (_) async => updated = await OrderService.markReceived(orderId),
    );
    if (!done || !mounted) return;
    setState(() {
      _order.addAll(updated ?? {});
      _order['buyer_received_at'] ??= DateTime.now().toIso8601String();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Thanks! Order marked as received.')),
    );
  }

  List<({String title, String detail, bool done})> _timelineSteps() {
    final status = _normalizedStatus();
    final delivery =
        '${_order['fulfillment_method'] ?? ''}' == 'seller_delivery';
    final created = _formatStamp(_order['created_at']);
    if (status == 'cancelled') {
      final cancelledAt = _formatStamp(_order['cancelled_at']);
      final reason = '${_order['cancellation_reason'] ?? ''}'.trim();
      return [
        (title: 'Order Placed', detail: created, done: true),
        (
          title: 'Cancelled',
          detail: [
            if (cancelledAt.isNotEmpty) cancelledAt,
            if (reason.isNotEmpty) reason,
          ].join(' · '),
          done: true,
        ),
      ];
    }
    final isProcessing =
        status == 'processing' ||
        status == 'preparing' ||
        status == 'confirmed' ||
        status == 'ready_for_pickup' ||
        status == 'ready' ||
        status == 'completed';
    final isReady =
        status == 'ready_for_pickup' ||
        status == 'ready' ||
        status == 'completed';
    final isCompleted = status == 'completed';
    final deliveredAt = _formatStamp(_order['delivered_at']);
    final completedAt = _formatStamp(_order['completed_at']);
    final receivedAt = _formatStamp(_order['buyer_received_at']);
    return [
      (title: 'Order Placed', detail: created, done: true),
      (title: 'Processing', detail: '', done: isProcessing),
      (
        title: delivery ? 'Ready for Seller Delivery' : 'Ready for Pickup',
        detail: deliveredAt.isNotEmpty ? 'Delivered $deliveredAt' : '',
        done: isReady,
      ),
      (
        title: 'Received by You',
        detail: receivedAt,
        done: receivedAt.isNotEmpty || isCompleted,
      ),
      (title: 'Completed', detail: completedAt, done: isCompleted),
    ];
  }

  Future<void> _buyAgain() async {
    if (_buyingAgain) return;
    final productId = int.tryParse('${_order['product_id'] ?? ''}');
    if (productId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This product is currently unavailable.')),
      );
      return;
    }
    setState(() => _buyingAgain = true);
    try {
      final loader =
          widget.loadProducts ??
          () => ProductService.fetchApproved(includeOutOfStock: true);
      final products = await loader();
      ProductItem? matched;
      for (final item in products) {
        if (item.id == productId) {
          matched = item;
          break;
        }
      }
      if (!mounted) return;
      if (matched == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('This product is currently unavailable.'),
          ),
        );
        return;
      }
      await openMarketplaceProduct(context, matched);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _buyingAgain = false);
    }
  }

  Widget _sectionCard({
    required String title,
    required List<Widget> children,
  }) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: ProfileStyle.border),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: ProfileStyle.text(14, weight: 700)),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 112,
          child: Text(
            label,
            style: ProfileStyle.text(12.5, color: ProfileStyle.secondary),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: ProfileStyle.text(13, weight: 600, color: HomeAppColors.ink),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final optionText = _orderOption(_order);
    final showOption =
        optionText != 'Order' ||
        ((_order['option'] as String?)?.trim().isNotEmpty ?? false);
    final orderCode = '${_order['order_code'] ?? ''}'.trim();
    final orderNumber = orderCode.isNotEmpty
        ? '#$orderCode'
        : '#${_order['id'] ?? '—'}';
    final sellerName = '${_order['seller_name'] ?? ''}'.trim();
    final sellerContact = '${_order['seller_contact'] ?? ''}'.trim();
    final fulfillment = '${_order['fulfillment_method'] ?? ''}'.trim();
    final paymentLabel = '${_order['payment_method_label'] ?? ''}'.trim();
    final paymentStatus = '${_order['payment_status'] ?? ''}'
        .trim()
        .toLowerCase();
    final receiptNo = '${_order['official_receipt_no'] ?? ''}'.trim();
    final fulfillmentLabel = '${_order['fulfillment_label'] ?? ''}'.trim();
    final pickupLocation = '${_order['pickup_location'] ?? ''}'.trim();
    final deliveryDestination = '${_order['delivery_destination'] ?? ''}'
        .trim();
    final pickupSchedule = _formatStamp(_order['pickup_scheduled_at']);
    final timeline = _timelineSteps();

    return ProfileDetailScaffold(
      title: 'Order Details',
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _sectionCard(
            title: 'Item',
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 68,
                      height: 68,
                      child: ProductImage(
                        imageUrl: '${_order['image_url'] ?? ''}',
                        fallbackIcon: Iconsax.bag_2_copy,
                        fallbackSize: 26,
                        fallbackColor: HomeAppColors.navy,
                        backgroundColor: HomeAppColors.bundleDivider,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_order['product_name'] ?? 'Product'}',
                          style: ProfileStyle.text(
                            15,
                            weight: 600,
                            color: HomeAppColors.ink,
                          ),
                        ),
                        if (showOption && optionText.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            optionText,
                            style: ProfileStyle.text(
                              12.5,
                              color: ProfileStyle.secondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          'x${_order['quantity'] ?? 1} · \u20b1${_formatMoney(_order['unit_price'] ?? _order['total_price'])}',
                          style: ProfileStyle.text(
                            12.5,
                            color: ProfileStyle.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 24, color: ProfileStyle.border),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total',
                    style: ProfileStyle.text(13, color: ProfileStyle.secondary),
                  ),
                  Text(
                    '\u20b1${_formatMoney(_order['total_price'])}',
                    style: ProfileStyle.text(
                      16,
                      weight: 700,
                      color: HomeAppColors.navy,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          _sectionCard(
            title: 'Order Summary',
            children: [
              _detailRow('Order No.', orderNumber),
              _detailRow(
                'Seller',
                [
                  if (sellerName.isNotEmpty) sellerName else 'CampusHub Seller',
                  if (sellerContact.isNotEmpty) sellerContact,
                ].join(' · '),
              ),
              _detailRow(
                'Payment',
                [
                  if (paymentLabel.isNotEmpty)
                    paymentLabel
                  else
                    fulfillment == 'seller_delivery'
                        ? 'Cash on Delivery'
                        : 'Cash on Pickup',
                  if (paymentStatus.isNotEmpty)
                    paymentStatus == 'paid' ? 'Paid' : 'Unpaid',
                  if (receiptNo.isNotEmpty) 'OR #$receiptNo',
                ].join(' · '),
              ),
              _detailRow(
                'Pickup / Delivery',
                [
                  if (fulfillmentLabel.isNotEmpty)
                    fulfillmentLabel
                  else
                    fulfillment == 'seller_delivery'
                        ? 'Seller Delivery'
                        : 'Customer Pickup',
                  if (fulfillment == 'seller_delivery' &&
                      deliveryDestination.isNotEmpty)
                    deliveryDestination
                  else if (pickupLocation.isNotEmpty)
                    pickupLocation,
                  if (pickupSchedule.isNotEmpty) pickupSchedule,
                ].join(' · '),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _sectionCard(
            title: 'Status Timeline',
            children: [
              for (var i = 0; i < timeline.length; i++)
                Builder(
                  builder: (_) {
                    final done = timeline[i].done;
                    final current = !done && (i == 0 || timeline[i - 1].done);
                    final last = i == timeline.length - 1;
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: 24,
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
                                      ? HomeAppColors.navy
                                      : current
                                      ? HomeAppColors.gold
                                      : HomeAppColors.border,
                                ),
                                if (!last)
                                  Expanded(
                                    child: VerticalDivider(
                                      color: done
                                          ? HomeAppColors.navy
                                          : HomeAppColors.border,
                                      thickness: 1.5,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(bottom: last ? 0 : 18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    timeline[i].title,
                                    style: ProfileStyle.text(
                                      13.5,
                                      weight: done || current ? 600 : 500,
                                      color: done || current
                                          ? HomeAppColors.navy
                                          : ProfileStyle.secondary,
                                    ),
                                  ),
                                  if (timeline[i].detail.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      timeline[i].detail,
                                      style: ProfileStyle.text(
                                        12,
                                        color: ProfileStyle.secondary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 20),
          if (_canConfirmReceived) ...[
            FilledButton(
              key: const ValueKey('order-details-received'),
              style: FilledButton.styleFrom(
                backgroundColor: HomeAppColors.navy,
                foregroundColor: HomeAppColors.white,
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: _confirmReceived,
              child: const Text('Order Received'),
            ),
            const SizedBox(height: 10),
          ],
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _canConfirmReceived
                  ? HomeAppColors.white
                  : HomeAppColors.navy,
              foregroundColor: _canConfirmReceived
                  ? HomeAppColors.navy
                  : HomeAppColors.white,
              side: _canConfirmReceived
                  ? const BorderSide(color: HomeAppColors.navy)
                  : null,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: _buyingAgain ? null : _buyAgain,
            child: _buyingAgain
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: HomeAppColors.white,
                    ),
                  )
                : const Text('Buy Again'),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ProfileProblemPage(),
                ),
              ),
              child: Text(
                'Report a Problem',
                style: ProfileStyle.text(
                  12.5,
                  weight: 600,
                  color: ProfileStyle.secondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _orderOption(Map<String, dynamic> order) {
  final option = (order['option'] as String?)?.trim().replaceAll(
    RegExp(r'\+\x50(?=\d)'),
    '+\u20b1',
  );
  if (option != null && option.isNotEmpty) return option;
  final customization = order['customization'];
  if (customization is Map) {
    final summary = (customization['summary'] as String?)?.trim().replaceAll(
      RegExp(r'\+\x50(?=\d)'),
      '+\u20b1',
    );
    if (summary != null && summary.isNotEmpty) return summary;
    final selections = customization['selections'];
    if (selections is List && selections.isNotEmpty) {
      return selections
          .whereType<Map>()
          .map((item) => '${item['option'] ?? ''}')
          .where((value) => value.isNotEmpty)
          .join(', ');
    }
  }
  return 'Order';
}

class ProfileAppSettingsPage extends StatefulWidget {
  const ProfileAppSettingsPage({super.key});

  @override
  State<ProfileAppSettingsPage> createState() => _ProfileAppSettingsPageState();
}

class _ProfileAppSettingsPageState extends State<ProfileAppSettingsPage> {
  @override
  Widget build(BuildContext context) => ProfileDetailScaffold(
    title: 'App Settings',
    child: GetBuilder<ThemeController>(
      init: ThemeController.instance,
      global: false,
      autoRemove: false,
      builder: (controller) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Light theme',
              style: ProfileStyle.text(14, weight: 600),
            ),
            subtitle: Text(
              'Use the existing app theme preference',
              style: ProfileStyle.text(12, color: ProfileStyle.secondary),
            ),
            value: ThemeController.instance.isLightMode,
            onChanged: ThemeController.instance.setLightMode,
          ),
          const Divider(height: 24),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(
              Icons.notifications_none_rounded,
              color: ProfileStyle.navy,
            ),
            title: Text(
              'Push notifications',
              style: ProfileStyle.text(14, weight: 600),
            ),
            subtitle: Text(
              'Manage device permission and connection',
              style: ProfileStyle.text(12, color: ProfileStyle.secondary),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.white,
              builder: (_) => const NotificationPermissionSheet(),
            ),
          ),
        ],
      ),
    ),
  );
}

class ProfileFaqPage extends StatelessWidget {
  const ProfileFaqPage({super.key, this.title = 'Frequently Asked Questions'});

  final String title;

  static const _ink = Color(0xFF17172A);
  static const _navy = Color(0xFF1A1851);
  static const _paleGold = Color(0xFFFEF3D6);
  static const _goldInk = Color(0xFF4A3300);

  static const _faq = <String, String>{
    'How do I apply to sell?':
        'Open the menu and tap Apply to Sell, then complete the application. Seller tools appear after the CampusHub admin approves it.',
    'How do I pay for orders?':
        'All marketplace orders are paid in cash. You pay the seller when you pick up the item or at the campus meet-up spot. There is no online payment.',
    'Pickup or campus meet-up — what\'s the difference?':
        'Pickup means you go to the seller\'s pickup spot. Campus meet-up means you choose a spot on campus and the seller confirms the time.',
    'Why is my product not in the marketplace yet?':
        'New products are reviewed by the CampusHub admin first. You\'ll get a notification once it\'s approved and visible to buyers.',
    'Where are facility bookings?':
        'Open Facilities in the bottom navigation to browse facilities and booking options.',
    'How do I request a service?':
        'Open Services and select a service to read its requirements and contact-office guidance.',
    'Why was I logged out?':
        'For security, your session expires after a while. Sign in again when the app asks you to.',
  };

  @override
  Widget build(BuildContext context) => ProfileDetailScaffold(
    title: title,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final entry in _faq.entries)
          ExpansionTile(
            iconColor: _navy,
            collapsedIconColor: _navy,
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text(entry.key, style: ProfileStyle.text(14, weight: 600)),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(entry.value, style: ProfileStyle.text(13, color: _ink)),
            ],
          ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _paleGold,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(LucideIcons.lifeBuoy, size: 18, color: _goldInk),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Still need help?',
                      style: ProfileStyle.text(
                        14,
                        weight: 600,
                        color: _goldInk,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Contact the USTP Oroquieta campus office responsible for your concern.',
                      style: ProfileStyle.text(12.5, color: _goldInk),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class ProfileProblemPage extends StatefulWidget {
  const ProfileProblemPage({super.key});
  @override
  State<ProfileProblemPage> createState() => _ProfileProblemPageState();
}

class _ProfileProblemPageState extends State<ProfileProblemPage> {
  final _screen = ProfileProblemPageController();
  final _description = TextEditingController();
  final _form = GlobalKey<FormState>();
  @override
  void dispose() {
    _screen.onDelete();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      GetBuilder<ProfileProblemPageController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );

  Widget _buildView(BuildContext context) => ProfileDetailScaffold(
    title: 'Report a Problem',
    child: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Prepare a report to share with your campus support office. No report is sent from this screen.',
            style: ProfileStyle.text(13, color: ProfileStyle.secondary),
          ),
          const SizedBox(height: 24),
          DropdownButtonFormField<String>(
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Problem Category',
              hintText: 'Select a category',
            ),
            items: ['Account', 'Marketplace', 'Facilities', 'Services', 'Other']
                .map(
                  (label) => DropdownMenuItem(value: label, child: Text(label)),
                )
                .toList(),
            onChanged: (value) =>
                _screen.change(() => _screen._category = value),
            validator: (value) => value == null ? 'Select a category.' : null,
          ),
          const SizedBox(height: 20),
          TextFormField(
            controller: _description,
            minLines: 5,
            maxLines: 10,
            maxLength: 2000,
            decoration: const InputDecoration(
              labelText: 'Description',
              hintText: 'Describe what happened. Do not include your password.',
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Describe the problem.'
                : null,
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () async {
              if (!_form.currentState!.validate()) return;
              await Clipboard.setData(
                ClipboardData(
                  text:
                      'CampusHub problem report\nCategory: ${_screen._category}\n${_description.text.trim()}',
                ),
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Report copied. Share it through your official campus support channel.',
                    ),
                  ),
                );
              }
            },
            icon: const Icon(Icons.copy_outlined, size: 18),
            label: const Text('Copy Report'),
          ),
        ],
      ),
    ),
  );
}

class ProfileAboutPage extends StatelessWidget {
  const ProfileAboutPage({super.key});
  @override
  Widget build(BuildContext context) => ProfileDetailScaffold(
    title: 'About CampusHub',
    child: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: Image.asset(
            'assets/img/logo.png',
            width: 80,
            height: 80,
            semanticLabel: 'CampusHub logo',
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'CampusHub',
          textAlign: TextAlign.center,
          style: ProfileStyle.text(22, weight: 700),
        ),
        const SizedBox(height: 16),
        Text(
          'A Campus Marketplace & Facilities Booking System with Real-Time Availability Monitoring and Analytics Dashboard',
          textAlign: TextAlign.center,
          style: ProfileStyle.text(14),
        ),
        const SizedBox(height: 20),
        Text(
          'University of Science and Technology of Southern Philippines – Oroquieta Campus',
          textAlign: TextAlign.center,
          style: ProfileStyle.text(13, color: ProfileStyle.secondary),
        ),
      ],
    ),
  );
}
