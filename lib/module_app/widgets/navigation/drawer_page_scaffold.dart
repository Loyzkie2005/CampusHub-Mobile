import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../../screens/profile_page.dart';
import '../../services/auth_service.dart';
import '../../theme/app_typography.dart';
import '../home/home_preview_cards.dart';
import 'header_profile_button.dart';
import 'header_search_button.dart';

/// Shared identity header for pages entered through a CampusHub drawer.
class DrawerPageScaffold extends StatelessWidget {
  const DrawerPageScaffold({
    super.key,
    required this.title,
    required this.body,
    required this.user,
    this.onProfile,
    this.onSearch,
    this.onNotifications,
    this.leading,
    this.extraActions = const [],
    this.drawer,
  });

  final String title;
  final Widget body;
  final AuthUser user;
  final VoidCallback? onProfile, onSearch, onNotifications;
  final Widget? leading, drawer;
  final List<Widget> extraActions;

  static const titleStyle = TextStyle(
    fontFamily: AppTypography.family,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: HomeAppColors.navy,
  );

  /// Seller pages supply their menu, profile keys and product-search action.
  static AppBar appBar(
    BuildContext context, {
    required AuthUser user,
    VoidCallback? onProfile,
    String? profileActionLabel,
    VoidCallback? onSearch,
    VoidCallback? onNotifications,
    bool showLeading = true,
    Widget? leading,
    List<Widget> extraActions = const [],
    Key? avatarKey,
    Key? nameKey,
  }) => AppBar(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.white,
    foregroundColor: HomeAppColors.navy,
    elevation: 0,
    scrolledUnderElevation: 0,
    automaticallyImplyLeading: showLeading,
    titleSpacing: showLeading ? 0 : 14, // 14 = Home header left inset
    leading: showLeading
        ? (leading ??
            BackButton(
              color: HomeAppColors.navy,
              onPressed: () => Navigator.of(context).maybePop(),
            ))
        : null,
    toolbarHeight: math.max(
      kToolbarHeight,
      MediaQuery.textScalerOf(context).scale(14) * 3 + 8,
    ),
    title: HeaderProfileButton(
      user: user,
      actionLabel: profileActionLabel,
      onPressed:
          onProfile ??
          () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: const Text('Profile')),
                  body: const ProfilePage(),
                ),
              ),
            );
          },
      outlinedAvatar: true,
      avatarKey: avatarKey,
      nameKey: nameKey,
    ),
    actions: [
      ...extraActions,
      if (onSearch != null) HeaderSearchButton(onPressed: onSearch),
      IconButton(
        tooltip: 'Notifications',
        icon: const Icon(Iconsax.notification_copy, color: HomeAppColors.navy),
        onPressed: onNotifications,
      ),
      const SizedBox(width: 4),
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    drawer: drawer,
    appBar: appBar(
      context,
      user: user,
      onProfile: onProfile,
      onSearch: onSearch,
      onNotifications: onNotifications,
      leading: leading,
      extraActions: extraActions,
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
          child: Semantics(header: true, child: Text(title, style: titleStyle)),
        ),
        const SizedBox(height: 12),
        Expanded(child: body),
      ],
    ),
  );
}
