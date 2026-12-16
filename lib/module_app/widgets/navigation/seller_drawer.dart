import 'package:get/get.dart' show GetBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../routes/app_routes.dart';
import '../../theme/app_typography.dart';
import '../../services/auth_service.dart';
import '../../controllers/chat_controller.dart';
import '../../controllers/session_controller.dart';
import '../home/home_preview_cards.dart';
import '../profile/profile_widgets.dart' show showLogoutConfirmation;

abstract final class _DrawerStyle {
  static const primaryIconSize = 20.0;
  static const chevronSize = 16.0;
  static const navy = HomeAppColors.navy;
  static const interaction = Color(0x141A1851);
  static const paleGoldBg = Color(0xFFFEF3D6);
  static const paleGoldInk = Color(0xFF4A3300);
  static const activeSurface = Color(0xFFEEF0F8);
  static const muted = Color(0xFF626579);
  static const destructive = Color(0xFFB42318);
  static const radius = 8.0;

  static TextStyle text(double size, Color color, {int weight = 500}) =>
      InterTypography.sized(size, weight: weight, color: color);
}

// Keep workspace destinations intact: Home still links to saved suggestions.
// Visible labels and section headers match the straight-list drawer.
enum SellerDestination {
  home('Home', 'MAIN', Iconsax.home_2_copy),
  overview('Dashboard', 'MY SHOP', Iconsax.element_3_copy),
  purchases('My Purchases', 'MAIN', Iconsax.bag_2_copy),
  bookings('My Bookings', 'MAIN', Iconsax.calendar_tick_copy),
  products('Products', 'MY SHOP', Iconsax.box_copy),
  inventory('Inventory', 'MY SHOP', Iconsax.layer_copy),
  orders('Orders', 'MY SHOP', Iconsax.shopping_cart_copy),
  bundles('Bundles', 'MY SHOP', Iconsax.box_add_copy),
  analytics('Sales', 'MY SHOP', Iconsax.chart_21_copy),
  recommendations('Bundle Suggestions', 'MY SHOP', Iconsax.lamp_on_copy),
  messages('Messages', 'MAIN', Iconsax.message_copy),
  applyToSell('Apply to Sell', 'MORE', Iconsax.shop_copy),
  profile('Profile', 'ACCOUNT', LucideIcons.user),
  settings('Settings', 'MORE', LucideIcons.settings),
  help('Help & Support', 'MORE', Iconsax.message_question_copy);

  const SellerDestination(this.label, this.section, this.icon);
  final String label, section;
  final IconData icon;
}

/// One drawer for both roles. Approval is supplied by the existing API check.
class CampusHubDrawer extends StatelessWidget {
  const CampusHubDrawer({
    super.key,
    required this.user,
    required this.sellerApproved,
    required this.onSelected,
    this.selected,
    this.onProfile,
    this.sellerStatus,
    this.pendingOrders = 0,
  });

  final AuthUser? user;
  final bool sellerApproved;
  final SellerDestination? selected;
  final ValueChanged<SellerDestination> onSelected;
  final VoidCallback? onProfile;
  final String? sellerStatus;
  final int pendingOrders;

  static const sellerDestinations = [
    SellerDestination.overview,
    SellerDestination.products,
    SellerDestination.inventory,
    SellerDestination.orders,
    SellerDestination.bundles,
    SellerDestination.analytics,
  ];

  // Sections: MAIN (labeled MENU), MY SHOP (approved sellers only), MORE (labeled ACCOUNT).
  List<SellerDestination> get destinations => [
    SellerDestination.home,
    SellerDestination.purchases,
    SellerDestination.bookings,
    SellerDestination.messages,
    if (sellerApproved) ...[
      SellerDestination.overview,
      SellerDestination.orders,
      SellerDestination.products,
      SellerDestination.inventory,
      SellerDestination.recommendations,
      SellerDestination.analytics,
    ],
    SellerDestination.settings,
  ];

  Future<void> _logout(BuildContext context) async {
    final navigator = Navigator.of(context);
    final confirmed = await showLogoutConfirmation(context);
    if (confirmed != true || !navigator.mounted) return;
    // Same existing logout sequence as Profile; no new authentication behavior.
    await ChatController.instance.disconnect();
    await SessionController.instance.clearUser();
    if (navigator.mounted) {
      navigator.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
    }
  }

  // The access flag, not a status label, controls seller-only navigation.
  (String, String, IconData) get _applicationPresentation =>
      switch (sellerStatus) {
        'pending' => (
          'Application Pending',
          'View your application status',
          LucideIcons.clock,
        ),
        'needs_revision' => (
          'Application Needs Revision',
          'Review the requested changes',
          LucideIcons.fileEdit,
        ),
        'rejected' => (
          'Application Unsuccessful',
          'View details or reapply',
          LucideIcons.alertCircle,
        ),
        'suspended' => (
          'Seller Access Suspended',
          'View your seller access details',
          LucideIcons.alertCircle,
        ),
        'surrendered' => (
          'Apply to Sell Again',
          'Reapply to sell on campus',
          Iconsax.shop_copy,
        ),
        'approved' => (
          'Seller Application',
          'View your seller access details',
          Iconsax.shop_copy,
        ),
        _ => ('Apply to Sell', 'Start selling on campus', Iconsax.shop_copy),
      };

  bool get _applicationError =>
      sellerStatus == 'rejected' || sellerStatus == 'suspended';

  bool get _applicationAttention =>
      sellerStatus == 'pending' || sellerStatus == 'needs_revision';

  Color get _applicationSurface => _applicationError
      ? const Color(0xFFFDECEC)
      : _applicationAttention
      ? _DrawerStyle.paleGoldBg
      : _DrawerStyle.activeSurface;

  Color get _applicationForeground => _applicationError
      ? _DrawerStyle.destructive
      : _applicationAttention
      ? _DrawerStyle.paleGoldInk
      : _DrawerStyle.navy;

  Widget _applyToSellCard() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
    child: Material(
      color: _applicationSurface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: const ValueKey('drawer-apply-to-sell'),
        borderRadius: BorderRadius.circular(12),
        splashColor: _DrawerStyle.interaction,
        highlightColor: _DrawerStyle.interaction,
        hoverColor: _DrawerStyle.interaction,
        focusColor: _DrawerStyle.interaction,
        onTap: () => onSelected(SellerDestination.applyToSell),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Icon(
                  _applicationPresentation.$3,
                  size: _DrawerStyle.primaryIconSize,
                  color: _applicationForeground,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _applicationPresentation.$1,
                      style: _DrawerStyle.text(
                        14,
                        _applicationForeground,
                        weight: 600,
                      ),
                    ),
                    Text(
                      _applicationPresentation.$2,
                      style: _DrawerStyle.text(
                        12,
                        _applicationError || _applicationAttention
                            ? _applicationForeground
                            : _DrawerStyle.muted,
                        weight: 400,
                      ),
                    ),
                  ],
                ),
              ),
              const ExcludeSemantics(
                child: Icon(
                  LucideIcons.chevronRight,
                  size: _DrawerStyle.chevronSize,
                  color: _DrawerStyle.navy,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _entry(BuildContext context, SellerDestination item) {
    final active = selected == item;
    final radius = BorderRadius.circular(_DrawerStyle.radius);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Semantics(
        selected: active,
        child: Material(
          key: active ? ValueKey('seller-menu-active-${item.name}') : null,
          color: active ? _DrawerStyle.activeSurface : Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            borderRadius: radius,
            key: ValueKey('seller-menu-${item.name}'),
            onTap: () => onSelected(item),
            splashColor: _DrawerStyle.interaction,
            highlightColor: _DrawerStyle.interaction,
            hoverColor: _DrawerStyle.interaction,
            focusColor: _DrawerStyle.interaction,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      item.icon,
                      size: _DrawerStyle.primaryIconSize,
                      color: _DrawerStyle.navy,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.label,
                      softWrap: true,
                      style: _DrawerStyle.text(
                        14,
                        _DrawerStyle.navy,
                        weight: active ? 600 : 500,
                      ),
                    ),
                  ),
                  if (item == SellerDestination.messages)
                    GetBuilder<ChatController>(
                      init: ChatController.instance,
                      global: false,
                      autoRemove: false,
                      builder: (controller) {
                        final unread = ChatController.instance.conversations
                            .fold<int>(0, (sum, row) => sum + row.unreadCount);
                        if (unread <= 0) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Badge(
                            backgroundColor: _DrawerStyle.activeSurface,
                            textColor: _DrawerStyle.navy,
                            label: Text(unread > 99 ? '99+' : '$unread'),
                          ),
                        );
                      },
                    ),
                  if (item == SellerDestination.orders && pendingOrders > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Badge(
                        key: const ValueKey('seller-menu-orders-badge'),
                        backgroundColor: _DrawerStyle.activeSurface,
                        textColor: _DrawerStyle.navy,
                        label: Text(
                          pendingOrders > 99 ? '99+' : '$pendingOrders',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _logoutEntry(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(_DrawerStyle.radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('campushub-drawer-logout'),
        borderRadius: BorderRadius.circular(_DrawerStyle.radius),
        splashColor: _DrawerStyle.interaction,
        highlightColor: _DrawerStyle.interaction,
        hoverColor: _DrawerStyle.interaction,
        focusColor: _DrawerStyle.interaction,
        onTap: () => _logout(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Row(
            children: [
              const ExcludeSemantics(
                child: Icon(
                  Iconsax.logout_copy,
                  color: _DrawerStyle.destructive,
                  size: _DrawerStyle.primaryIconSize,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Log Out',
                  style: _DrawerStyle.text(
                    14,
                    _DrawerStyle.destructive,
                    weight: 500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  static const _sectionLabels = {
    'MAIN': 'MENU',
    'MY SHOP': 'MY SHOP',
    'MORE': 'ACCOUNT',
  };

  Widget _sectionHeading(String section) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 12, 22, 4),
    child: Semantics(
      header: true,
      child: Text(
        _sectionLabels[section] ?? section,
        style: _DrawerStyle.text(
          11,
          _DrawerStyle.muted,
          weight: 600,
        ).copyWith(letterSpacing: 0.4),
      ),
    ),
  );

  // Keep the seller tooltip unchanged; non-sellers have a visible profile
  // action and accessible tap semantics without a transient tooltip.
  Widget _profileTarget(Widget child) => sellerApproved
      ? Tooltip(message: 'Open Profile', child: child)
      : Semantics(button: onProfile != null, child: child);

  @override
  Widget build(BuildContext context) {
    // The sidebar surface is pure white.
    const navy = _DrawerStyle.navy;
    const surface = Colors.white;
    final fullName = user?.fullName.trim() ?? '';
    final parts = [
      user?.firstName.trim() ?? '',
      user?.lastName.trim() ?? '',
    ].where((part) => part.isNotEmpty).join(' ');
    final name = fullName.isNotEmpty
        ? fullName
        : parts.isNotEmpty
        ? parts
        : user?.studentId.trim().isNotEmpty == true
        ? user!.studentId.trim()
        : 'Your account';
    final academic = [
      user?.program.trim() ?? '',
      user?.yearSection.trim() ?? '',
    ].where((part) => part.isNotEmpty).join(' ');
    final photo = user?.resolvedProfilePhotoUrl ?? '';
    final entries = destinations;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: surface,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
      child: Drawer(
        semanticLabel: 'CampusHub navigation',
        width: (MediaQuery.sizeOf(context).width * .90).clamp(0.0, 360.0),
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                // Vertically scrollable menu for smaller screens.
                child: ListView(
                  key: const ValueKey('seller-navigation-list'),
                  padding: const EdgeInsets.only(bottom: 8),
                  children: [
                    _profileTarget(
                      InkWell(
                        key: sellerApproved
                            ? null
                            : const ValueKey('regular-drawer-profile'),
                        onTap: onProfile,
                        splashColor: _DrawerStyle.interaction,
                        highlightColor: _DrawerStyle.interaction,
                        hoverColor: _DrawerStyle.interaction,
                        focusColor: _DrawerStyle.interaction,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Semantics(
                                label: 'Profile avatar for $name',
                                image: true,
                                excludeSemantics: true,
                                child: CircleAvatar(
                                  key: const ValueKey('seller-profile-avatar'),
                                  radius: 24,
                                  backgroundColor: const Color(0xFFF1F5F9),
                                  foregroundColor: navy,
                                  foregroundImage: photo.isEmpty
                                      ? null
                                      : NetworkImage(photo),
                                  onForegroundImageError: photo.isEmpty
                                      ? null
                                      : (_, _) {},
                                  child: photo.isEmpty
                                      ? const Icon(
                                          Iconsax.user_copy,
                                          size: 24,
                                          color: navy,
                                        )
                                      : Text(
                                          name.characters.first.toUpperCase(),
                                          style: _DrawerStyle.text(
                                            18,
                                            navy,
                                            weight: 600,
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: _DrawerStyle.text(
                                        15,
                                        navy,
                                        weight: 600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    if (academic.isNotEmpty)
                                      Text(
                                        academic,
                                        style: _DrawerStyle.text(
                                          12,
                                          _DrawerStyle.muted,
                                          weight: 400,
                                        ),
                                      ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'View Profile',
                                      style: _DrawerStyle.text(
                                        12,
                                        navy,
                                        weight: 500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const ExcludeSemantics(
                                child: Icon(
                                  LucideIcons.chevronRight,
                                  size: 18,
                                  color: navy,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    for (final section
                        in entries.map((item) => item.section).toSet()) ...[
                      _sectionHeading(section),
                      for (final item in entries.where(
                        (item) => item.section == section,
                      ))
                        _entry(context, item),
                      if (section == 'MAIN' && !sellerApproved)
                        _applyToSellCard(),
                    ],
                  ],
                ),
              ),
              _logoutEntry(context),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compatibility wrapper used by the approved seller workspace.
class SellerDrawer extends StatelessWidget {
  const SellerDrawer({
    super.key,
    required this.user,
    required this.selected,
    required this.onSelected,
    this.onBackToCampusHub,
    this.onProfile,
    this.pendingOrders = 0,
  });
  final AuthUser user;
  final SellerDestination selected;
  final ValueChanged<SellerDestination> onSelected;
  final VoidCallback? onBackToCampusHub, onProfile;
  final int pendingOrders;
  static const drawerDestinations = [
    ...CampusHubDrawer.sellerDestinations,
    SellerDestination.messages,
    SellerDestination.profile,
  ];
  @override
  Widget build(BuildContext context) => CampusHubDrawer(
    user: user,
    sellerApproved: true,
    selected: selected,
    pendingOrders: pendingOrders,
    onSelected: (destination) {
      if (Scaffold.maybeOf(context)?.isDrawerOpen == true) {
        Navigator.pop(context);
      }
      if (destination == selected) return;
      if (destination == SellerDestination.home && onBackToCampusHub != null) {
        onBackToCampusHub!();
      } else {
        onSelected(destination);
      }
    },
    onProfile: onProfile,
  );
}
