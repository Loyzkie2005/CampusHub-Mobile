import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/auth_service.dart';
import '../../theme/app_typography.dart';
import '../common/menu_icon.dart';
import '../home/home_preview_cards.dart';
import 'campushub_brand.dart';
import 'header_search_button.dart';

/// One top row for navy Home tabs and white drawer/seller pages.
class CampusHubHeader extends StatelessWidget {
  const CampusHubHeader({
    super.key,
    this.onProfile,
    this.user,
    this.onNavy = false,
    this.title = 'CampusHub',
    this.onMenu,
    this.menuAnchor,
    this.leading,
    this.onSearch,
    this.onNotifications,
    this.extraActions = const [],
    this.avatarKey,
  });

  static const accent = Color(0xFFFCB316);
  static const titleStyle = TextStyle(
    fontFamily: AppTypography.family,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: HomeAppColors.navy,
  );

  final AuthUser? user;
  final bool onNavy;
  final String title;
  final VoidCallback? onProfile;
  final VoidCallback? onMenu, onSearch, onNotifications;
  final LayerLink? menuAnchor;
  final Widget? leading;
  final List<Widget> extraActions;
  final Key? avatarKey;

  @override
  Widget build(BuildContext context) {
    final color = onNavy ? Colors.white : HomeAppColors.navy;
    Widget? navigation = leading;
    if (onMenu != null) {
      navigation = IconButton(
        key: const ValueKey('drawer-menu-button'),
        tooltip: 'Open menu',
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        icon: MenuIcon(color: color),
        onPressed: onMenu,
      );
      if (menuAnchor != null) {
        navigation = CompositedTransformTarget(
          link: menuAnchor!,
          child: navigation,
        );
      }
    }
    return Padding(
      padding: const EdgeInsets.only(left: 14, right: 8),
      child: Row(
        children: [
          if (navigation != null) ...[navigation, const SizedBox(width: 8)],
          Expanded(
            child: onNavy
                ? const CampusHubBrand(
                    onNavy: true,
                    accentColor: accent,
                    logoKey: ValueKey('home-brand-logo'),
                    wordmarkKey: ValueKey('home-brand-wordmark'),
                  )
                : Semantics(
                    header: true,
                    child: Text(
                      title,
                      key: const ValueKey('drawer-page-title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: titleStyle,
                    ),
                  ),
          ),
          SizedBox(width: onNavy ? 8 : 0),
          ...extraActions,
          if (onSearch != null) HeaderSearchButton(onPressed: onSearch),
          IconButton(
            tooltip: 'Notifications',
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            icon: Icon(Iconsax.notification_copy, color: color),
            onPressed: onNotifications,
          ),
        ],
      ),
    );
  }
}

/// Inner routes retain a Back action instead of gaining another drawer.
class HeaderBackButton extends StatelessWidget {
  const HeaderBackButton({super.key, this.onPressed});
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Back',
    constraints: const BoxConstraints.tightFor(width: 48, height: 48),
    icon: const Icon(LucideIcons.chevronLeft, color: HomeAppColors.navy),
    onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
  );
}
