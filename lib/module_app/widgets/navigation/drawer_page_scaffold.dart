import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../screens/profile_page.dart';
import '../../services/auth_service.dart';
import 'campushub_header.dart';

/// Shared white page header; drawer roots use Menu and inner routes use Back.
class DrawerPageScaffold extends StatelessWidget {
  const DrawerPageScaffold({
    super.key,
    required this.title,
    required this.body,
    required this.user,
    this.onProfile,
    this.onSearch,
    this.onNotifications,
    this.onMenu,
    this.leading,
    this.extraActions = const [],
    this.drawer,
  });

  final String title;
  final Widget body;
  final AuthUser user;
  final VoidCallback? onProfile, onSearch, onNotifications, onMenu;
  final Widget? leading, drawer;
  final List<Widget> extraActions;

  static const titleStyle = CampusHubHeader.titleStyle;

  static AppBar appBar(
    BuildContext context, {
    required AuthUser? user,
    String title = 'CampusHub',
    VoidCallback? onProfile,
    VoidCallback? onSearch,
    VoidCallback? onNotifications,
    VoidCallback? onMenu,
    bool showLeading = true,
    Widget? leading,
    List<Widget> extraActions = const [],
    Key? avatarKey,
  }) => AppBar(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.white,
    foregroundColor: const Color(0xFF1A1851),
    elevation: 0,
    scrolledUnderElevation: 0,
    automaticallyImplyLeading: false,
    titleSpacing: 0,
    toolbarHeight: math.max(
      kToolbarHeight,
      MediaQuery.textScalerOf(context).scale(18) * 1.2 + 16,
    ),
    title: CampusHubHeader(
      title: title,
      user: user,
      onMenu: onMenu,
      leading: showLeading ? (leading ?? const HeaderBackButton()) : null,
      onProfile:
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
      onSearch: onSearch,
      onNotifications: onNotifications,
      extraActions: extraActions,
      avatarKey: avatarKey ?? const ValueKey('drawer-header-profile-avatar'),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final scaffoldKey = GlobalKey<ScaffoldState>();
    return Scaffold(
      key: scaffoldKey,
      backgroundColor: Colors.white,
      drawer: drawer,
      appBar: appBar(
        context,
        title: title,
        user: user,
        onProfile: onProfile,
        onSearch: onSearch,
        onNotifications: onNotifications,
        onMenu:
            onMenu ??
            (drawer == null
                ? null
                : () => scaffoldKey.currentState?.openDrawer()),
        leading: leading,
        extraActions: extraActions,
      ),
      body: body,
    );
  }
}
