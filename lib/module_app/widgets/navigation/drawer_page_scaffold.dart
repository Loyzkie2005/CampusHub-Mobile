import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../../screens/profile_page.dart';
import '../../services/auth_service.dart';
import '../../theme/refresh_indicator_colors.dart';
import '../common/menu_icon.dart';
import '../home/home_preview_cards.dart';
import 'campushub_header.dart';

/// Height of the pinned navy search header strip at the current text scale.
double navySearchHeaderHeight(
  BuildContext context, {
  double bottomPadding = 16,
}) {
  final textHeight = MediaQuery.textScalerOf(context).scale(14) * 1.45;
  final fieldHeight = math.max(48.0, textHeight + 24.0);
  return fieldHeight + 4.0 + bottomPadding;
}

/// Pinned navy SliverPersistentHeader delegate for Home, Purchases, Bookings, and Messages.
class NavySearchHeaderDelegate extends SliverPersistentHeaderDelegate {
  const NavySearchHeaderDelegate({
    required this.height,
    required this.child,
    this.decorationKey,
    this.bottomRadius = 18,
  });

  final double height;
  final Widget child;
  final Key? decorationKey;
  final double bottomRadius;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => SizedBox.expand(
    child: DecoratedBox(
      key: decorationKey,
      decoration: BoxDecoration(
        color: HomeAppColors.navy,
        // Center the web banner's gold edge under this full-width bar.
        boxShadow: const [
          BoxShadow(color: HomeAppColors.gold, offset: Offset(0, 4)),
        ],
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(bottomRadius),
        ),
      ),
      child: child,
    ),
  );

  @override
  bool shouldRebuild(covariant NavySearchHeaderDelegate oldDelegate) =>
      oldDelegate.height != height ||
      oldDelegate.child != child ||
      oldDelegate.decorationKey != decorationKey ||
      oldDelegate.bottomRadius != bottomRadius;
}

/// Shared page scaffold for drawer destinations; defaults to the white header.
class DrawerPageScaffold extends StatelessWidget {
  const DrawerPageScaffold({
    super.key,
    required this.title,
    required this.body,
    this.user,
    this.onProfile,
    this.onSearch,
    this.onNotifications,
    this.onMenu,
    this.leading,
    this.extraActions = const [],
    this.drawer,
    this.navyHeader = false,
    this.headerBottom,
    this.bodySlivers,
    this.onRefresh,
    this.scrollKey,
  });

  final String title;
  final Widget body;
  final AuthUser? user;
  final VoidCallback? onProfile, onSearch, onNotifications, onMenu;
  final Widget? leading, drawer, headerBottom;
  final List<Widget> extraActions;
  final bool navyHeader;
  final List<Widget>? bodySlivers;
  final Future<void> Function()? onRefresh;
  final Key? scrollKey;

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
                builder: (_) => const ProfileScaffold(
                  child: ProfilePage(),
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
    if (!navyHeader) {
      final scaffoldKey = GlobalKey<ScaffoldState>();
      final resolvedOnMenu =
          onMenu ??
          (drawer == null ? null : () => scaffoldKey.currentState?.openDrawer());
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
          onMenu: resolvedOnMenu,
          leading: leading,
          extraActions: extraActions,
        ),
        body: body,
      );
    }

    final Widget navigation = onMenu != null
        ? IconButton(
            key: const ValueKey('drawer-menu-button'),
            tooltip: 'Open menu',
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            icon: const MenuIcon(color: Colors.white),
            onPressed: onMenu,
          )
        : drawer != null
        ? Builder(
            builder: (scaffoldContext) => IconButton(
              key: const ValueKey('drawer-menu-button'),
              tooltip: 'Open menu',
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              icon: const MenuIcon(color: Colors.white),
              onPressed: () => Scaffold.of(scaffoldContext).openDrawer(),
            ),
          )
        : (leading ?? const HeaderBackButton(color: Colors.white));

    final overlayStyle = SystemUiOverlayStyle.light.copyWith(
      statusBarColor: HomeAppColors.navy,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    );

    if (bodySlivers != null) {
      final topPadding = MediaQuery.paddingOf(context).top;
      final toolbarHeight = math.max(
        kToolbarHeight,
        MediaQuery.textScalerOf(context).scale(18) * 1.2 + 16,
      );
      Widget scrollView = CustomScrollView(
        key: scrollKey,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverAppBar(
            primary: false,
            systemOverlayStyle: overlayStyle,
            backgroundColor: HomeAppColors.navy,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            automaticallyImplyLeading: false,
            titleSpacing: 0,
            floating: true,
            snap: true,
            pinned: false,
            toolbarHeight: toolbarHeight,
            title: Padding(
              padding: const EdgeInsets.only(left: 14, right: 8),
              child: Row(
                children: [
                  navigation,
                  const SizedBox(width: 8),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        key: const ValueKey('drawer-page-title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: titleStyle.copyWith(color: Colors.white),
                      ),
                    ),
                  ),
                  ...extraActions,
                  IconButton(
                    tooltip: 'Notifications',
                    constraints: const BoxConstraints.tightFor(
                      width: 48,
                      height: 48,
                    ),
                    icon: const Icon(
                      Iconsax.notification_copy,
                      color: Colors.white,
                    ),
                    onPressed: onNotifications,
                  ),
                ],
              ),
            ),
          ),
          if (headerBottom != null)
            SliverPersistentHeader(
              pinned: true,
              delegate: NavySearchHeaderDelegate(
                decorationKey: const ValueKey('drawer-navy-header'),
                height: navySearchHeaderHeight(context),
                child: headerBottom!,
              ),
            ),
          ...bodySlivers!,
        ],
      );
      if (onRefresh != null) {
        scrollView = RefreshIndicator(
          color: RefreshIndicatorColors.foreground,
          backgroundColor: RefreshIndicatorColors.background,
          notificationPredicate: (n) =>
              n.metrics.axis == Axis.vertical && n.depth == 0,
          onRefresh: onRefresh!,
          child: scrollView,
        );
      }
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle,
        child: Scaffold(
          backgroundColor: Colors.white,
          drawer: drawer,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (topPadding > 0)
                Container(height: topPadding, color: HomeAppColors.navy),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: scrollView,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: Colors.white,
        drawer: drawer,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              key: const ValueKey('drawer-navy-header'),
              decoration: const BoxDecoration(
                color: HomeAppColors.navy,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(18),
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(
                        top: 4,
                        bottom: 8,
                        left: 14,
                        right: 8,
                      ),
                      child: Row(
                        children: [
                          navigation,
                          const SizedBox(width: 8),
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(
                                title,
                                key: const ValueKey('drawer-page-title'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: titleStyle.copyWith(color: Colors.white),
                              ),
                            ),
                          ),
                          ...extraActions,
                          IconButton(
                            tooltip: 'Notifications',
                            constraints: const BoxConstraints.tightFor(
                              width: 48,
                              height: 48,
                            ),
                            icon: const Icon(
                              Iconsax.notification_copy,
                              color: Colors.white,
                            ),
                            onPressed: onNotifications,
                          ),
                        ],
                      ),
                    ),
                    ?headerBottom,
                  ],
                ),
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
