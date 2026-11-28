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
import '../profile/profile_widgets.dart';

abstract final class _DrawerStyle {
  static const primaryIconSize = 20.0;
  static const secondaryIconSize = 17.0;
  static const chevronSize = 16.0;
  static const navy = HomeAppColors.navy;
  static const ink = Color(0xFF17172A);
  static const gold = Color(0xFFFCB316);
  static const paleGoldBg = Color(0xFFFEF3D6);
  static const paleGoldInk = Color(0xFF4A3300);
  static const border = Color(0xFFE2E8F0);
  static const activeSurface = Color(0xFFEEF0F8);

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
  });

  final AuthUser? user;
  final bool sellerApproved;
  final SellerDestination? selected;
  final ValueChanged<SellerDestination> onSelected;
  final VoidCallback? onProfile;
  final String? sellerStatus;

  static const sellerDestinations = [
    SellerDestination.overview,
    SellerDestination.products,
    SellerDestination.inventory,
    SellerDestination.orders,
    SellerDestination.bundles,
    SellerDestination.analytics,
  ];

  // Sections: MAIN (labeled MENU), MY SHOP (approved sellers only), MORE.
  List<SellerDestination> get destinations => [
    SellerDestination.home,
    SellerDestination.purchases,
    SellerDestination.bookings,
    SellerDestination.messages,
    if (sellerApproved) ...[
      SellerDestination.overview,
      SellerDestination.products,
      SellerDestination.inventory,
      SellerDestination.orders,
      SellerDestination.bundles,
      SellerDestination.recommendations,
      SellerDestination.analytics,
    ],
    SellerDestination.help,
  ];

  Future<void> _logout(BuildContext context) async {
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log Out'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !navigator.mounted) return;
    // Same existing logout sequence as Profile; no new authentication behavior.
    await ChatController.instance.disconnect();
    await SessionController.instance.clearUser();
    if (navigator.mounted) {
      navigator.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
    }
  }

  Widget _applyToSellCard() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
    child: Material(
      color: _DrawerStyle.paleGoldBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: const ValueKey('drawer-apply-to-sell'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => onSelected(SellerDestination.applyToSell),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
          child: Row(
            children: [
              const ExcludeSemantics(
                child: Icon(
                  Iconsax.shop_copy,
                  size: _DrawerStyle.primaryIconSize,
                  color: _DrawerStyle.navy,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sellerStatus == 'pending'
                          ? 'Seller application'
                          : 'Apply to Sell',
                      style: _DrawerStyle.text(
                        13.5,
                        _DrawerStyle.navy,
                        weight: 600,
                      ),
                    ),
                    Text(
                      switch (sellerStatus) {
                        'pending' => 'Waiting for admin review',
                        'rejected' => 'Not approved yet. You can reapply.',
                        _ => 'Sell your products on campus',
                      },
                      style: _DrawerStyle.text(
                        11.5,
                        _DrawerStyle.paleGoldInk,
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
    final secondary = item.section == 'MORE';
    return Semantics(
      selected: active,
      child: Material(
        key: active ? ValueKey('seller-menu-active-${item.name}') : null,
        color: active ? _DrawerStyle.activeSurface : Colors.transparent,
        child: InkWell(
          key: ValueKey('seller-menu-${item.name}'),
          onTap: () => onSelected(item),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 16,
              vertical: secondary ? 8 : 10,
            ),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Icon(
                    item.icon,
                    size: secondary
                        ? _DrawerStyle.secondaryIconSize
                        : _DrawerStyle.primaryIconSize,
                    color: _DrawerStyle.navy,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.label,
                    softWrap: true,
                    style: _DrawerStyle.text(
                      secondary ? 13 : 14,
                      _DrawerStyle.navy,
                      weight: active ? 600 : (secondary ? 400 : 500),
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
                          backgroundColor: _DrawerStyle.gold,
                          textColor: _DrawerStyle.navy,
                          label: Text(unread > 99 ? '99+' : '$unread'),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _logoutEntry(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      key: const ValueKey('campushub-drawer-logout'),
      onTap: () => _logout(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            const ExcludeSemantics(
              child: Icon(
                Iconsax.logout_copy,
                color: _DrawerStyle.navy,
                size: _DrawerStyle.secondaryIconSize,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Log Out',
                style: _DrawerStyle.text(13, _DrawerStyle.navy, weight: 400),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  static const _sectionLabels = {
    'MAIN': 'MENU',
    'MY SHOP': 'MY SHOP',
    'MORE': 'MORE',
  };

  Widget _sectionHeading(String section) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Semantics(
      header: true,
      child: Text(
        _sectionLabels[section] ?? section,
        style: _DrawerStyle.text(
          10.5,
          _DrawerStyle.navy.withValues(alpha: 0.75),
          weight: 600,
        ).copyWith(letterSpacing: 0.4),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    // The sidebar surface is pure white.
    const navy = _DrawerStyle.navy;
    const ink = _DrawerStyle.ink;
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
                    Tooltip(
                      message: 'Open Profile',
                      child: InkWell(
                        onTap: onProfile,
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
                                          style: ProfileStyle.identityText(
                                            18,
                                            color: navy,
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
                                      style: ProfileStyle.identityText(
                                        15,
                                        color: navy,
                                        weight: 600,
                                      ),
                                    ),
                                    if (academic.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        academic,
                                        style: ProfileStyle.identityText(
                                          12,
                                          color: ink,
                                          weight: 400,
                                        ),
                                      ),
                                    ],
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
                    const Divider(
                      key: ValueKey('seller-profile-divider'),
                      height: 1,
                      thickness: 0.5,
                      color: _DrawerStyle.border,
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
                      if (section == 'MORE') _logoutEntry(context),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'CampusHub v1.0 \u00b7 USTP Oroquieta',
                    style: _DrawerStyle.text(
                      10.5,
                      navy.withValues(alpha: 0.75),
                      weight: 400,
                    ),
                  ),
                ),
              ),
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
  });
  final AuthUser user;
  final SellerDestination selected;
  final ValueChanged<SellerDestination> onSelected;
  final VoidCallback? onBackToCampusHub, onProfile;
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
    onSelected: (destination) {
      if (destination == SellerDestination.home && onBackToCampusHub != null) {
        Navigator.pop(context);
        onBackToCampusHub!();
      } else {
        onSelected(destination);
      }
    },
    onProfile: onProfile,
  );
}
