import '../theme/refresh_indicator_colors.dart';
import '../widgets/marketplace/product_card.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../widgets/cart_icon_button.dart';
import 'products_screen.dart';
import 'facility_screen.dart';
import 'services_screen.dart';
import 'messages_screen.dart';
import 'profile_page.dart';
import 'profile_details_pages.dart';
import 'settings_page.dart';
import 'help_support_page.dart';
import 'facilities/facility_booking_history_screen.dart';
import 'seller_dashboard_page.dart';
import '../services/auth_service.dart';
import '../services/profile_photo_service.dart';
import '../services/seller_application_service.dart';
import '../widgets/navigation/seller_drawer.dart';
import '../widgets/navigation/drawer_page_scaffold.dart';
import '../widgets/navigation/drawer_route.dart';
import '../config/api_config.dart';
import '../models/product_item.dart';
import '../services/facility_service.dart';
import '../controllers/chat_controller.dart';
import 'home_page.dart';
import '../services/service_catalog.dart';
import '../services/product_service.dart';
import '../controllers/session_controller.dart';
import '../widgets/home/home_preview_cards.dart';
import '../widgets/seller/seller_shop_card.dart';
import '../widgets/marketplace/marketplace_category_bar.dart';
import '../widgets/marketplace/marketplace_filter_sheet.dart';
import '../widgets/marketplace/marketplace_filter_state.dart';
import '../widgets/navigation/floating_bottom_navbar.dart';
import '../widgets/navigation/retained_tab.dart';
import '../widgets/navigation/campushub_header.dart';
import '../widgets/navigation/header_search_button.dart';
import 'notification_inbox_page.dart';
import 'search_page.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/dashboard_screen_controllers.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    this.initialTab = 0,
    this.serviceCatalog = const ServiceCatalog(),
    this.loadHomeProducts = ProductService.fetchApproved,
    this.loadHomeFacilities = FacilityService.fetchFacilities,
    this.sellerService = const SellerApplicationService(),
  }) : assert(initialTab >= 0 && initialTab < 5);
  final int initialTab;
  final ServiceCatalog serviceCatalog;
  final Future<List<ProductItem>> Function() loadHomeProducts;
  final Future<FacilityServiceResult> Function() loadHomeFacilities;
  final SellerApplicationService sellerService;

  static const Color primaryNavy = Color(0xFF1A1851);
  static const Color primaryBlue = Color(0xFF1A56DB);
  static const Color webBrandBlue = Color(0xFF0175C2);
  static const Color campusGold = Color(0xFFFCB315);
  static const Color pageBackground = Colors.white;
  static const Color headerNavy = Color(0xFF1A1851);
  static const Color headerTint = Colors.white;
  static const Color borderBlue = Color(0xFFBFD7FF);
  static String get apiBaseUrl => ApiConfig.baseUrl;
  static List<String> get apiBaseUrls => ApiConfig.serverBaseUrls;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  // Header cart buttons (own keys per tab; ProductsScreen uses CartController.cartIconKey).
  final List<GlobalKey> _tabCartKeys = List.generate(5, (_) => GlobalKey());
  late final DashboardScreenController _screen = DashboardScreenController(
    () => widget,
  );

  @override
  Widget build(BuildContext context) => GetBuilder<DashboardScreenController>(
    init: _screen,
    global: false,
    autoRemove: false,
    builder: (_) => _buildView(context),
  );

  late final PageController _pageController;
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _homeKey = GlobalKey<HomePageState>();
  final List<ScrollController> _tabScrollControllers = List.generate(
    5,
    (_) => ScrollController(),
  );
  final List<GlobalKey<RefreshIndicatorState>> _tabRefreshKeys = List.generate(
    5,
    (_) => GlobalKey<RefreshIndicatorState>(),
  );

  final List<LayerLink> _tabMenuAnchors = List.generate(5, (_) => LayerLink());
  OverlayEntry? _drawerHint;

  void _hideDrawerHint() {
    _drawerHint?.remove();
    _drawerHint?.dispose();
    _drawerHint = null;
  }

  void _openMenu() {
    _hideDrawerHint();
    _scaffoldKey.currentState?.openDrawer();
  }

  @override
  void initState() {
    super.initState();
    _screen._currentIndex = widget.initialTab;
    _pageController = PageController(initialPage: _screen._currentIndex);
    WidgetsBinding.instance.addObserver(this);
    _loadUserName();
    unawaited(_initializeChat());
  }

  Future<void> _initializeChat() async {
    try {
      await ChatController.instance.initialize();
    } on ChatException catch (error) {
      // Chat is optional on Home. Messages keeps its own visible error/retry.
      debugPrint('CampusHub chat unavailable: ${error.message}');
    }
  }

  Future<void> _refreshAvatarPhoto(AuthUser cached, int request) async {
    try {
      final token = await SessionController.instance.loadChatToken();
      if (token == null || token.isEmpty) return;
      final fresh = await const ProfilePhotoService().load(token);
      if (!mounted ||
          request != _screen._accessRequest ||
          fresh.id != cached.id) {
        return;
      }
      await SessionController.instance.updateUser(fresh, expectedToken: token);
      if (mounted && request == _screen._accessRequest) {
        _screen.change(() => _screen._user = fresh);
      }
    } catch (_) {
      // Keep the cached user on failure.
    }
  }

  Future<void> _loadUserName({bool refreshWorkspace = false}) async {
    final request = ++_screen._accessRequest;
    _screen.change(() {
      _screen._accessError = null;
    });
    try {
      final user = await SessionController.instance.loadUser();
      if (!mounted || request != _screen._accessRequest) return;
      _screen.change(() {
        _screen._user = user;
        _screen._firstName = user?.firstName ?? '';
      });
      if (user != null) {
        if (user.resolvedProfilePhotoUrl.isEmpty) {
          unawaited(_refreshAvatarPhoto(user, request));
        }
      }
      final status = user != null && user.userType != 'admin'
          ? await widget.sellerService.status()
          : null;
      if (status != null && status['is_approved_seller'] is! bool) {
        throw const SellerApplicationException(
          'Unable to verify seller access. Retry.',
        );
      }
      if (!mounted || request != _screen._accessRequest) return;
      final approved = status?['is_approved_seller'] == true;
      _screen.change(() {
        if (_screen._user?.id != user?.id ||
            (_screen._user?.resolvedProfilePhotoUrl.isEmpty ?? true)) {
          _screen._user = user;
        }
        _screen._firstName = _screen._user?.firstName ?? user?.firstName ?? '';
        _screen._sellerApproved = approved;
        _screen._sellerStatus =
            '${status?['status'] ?? (approved ? 'approved' : 'none')}';
        // Returning/resuming verifies access without reloading visible content.
        if (approved && refreshWorkspace) _screen._sellerRefreshRevision++;
      });
    } catch (error) {
      if (!mounted || request != _screen._accessRequest) return;
      _screen.change(() {
        _screen._sellerApproved = false;
        _screen._sellerStatus = 'none';
        _screen._accessError = error is SellerApplicationException
            ? error.message
            : 'Unable to verify seller access. Check your connection and retry.';
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_loadUserName());
  }

  @override
  void dispose() {
    _screen.onDelete();
    WidgetsBinding.instance.removeObserver(this);
    _hideDrawerHint();
    _pageController.dispose();
    for (final controller in _tabScrollControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _goToTab(int index) {
    if (index == _screen._currentIndex) {
      if (index >= 0 && index < _tabScrollControllers.length) {
        final controller = _tabScrollControllers[index];
        if (controller.hasClients && controller.offset > 0) {
          controller.animateTo(
            0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        } else {
          _tabRefreshKeys[index].currentState?.show();
        }
      }
      return;
    }
    _hideDrawerHint();
    FocusManager.instance.primaryFocus?.unfocus();
    _screen.change(() => _screen._currentIndex = index);
    _pageController.jumpToPage(index);
    // Revalidate seller access without refreshing unchanged Home content.
    if (index == 0) unawaited(_loadUserName());
  }

  Future<void> _refreshHome() async {
    await _loadUserName(refreshWorkspace: true);
  }

  void _openProfileDestination({
    bool accountSecurity = false,
    bool openSellerFlow = false,
  }) {
    _hideDrawerHint();
    if (_screen._sellerApproved && _screen._user != null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ProfileScaffold(
            child: ProfilePage(
              initialSection: accountSecurity ? 'account-security' : null,
              openSellerFlow: openSellerFlow,
              sellerService: widget.sellerService,
              onUserChanged: (user) {
                if (mounted && user.id == _screen._user?.id) {
                  _screen.change(() => _screen._user = user);
                }
              },
            ),
          ),
        ),
      );
      return;
    }
    _screen.change(() {
      _screen._profileInitialSection = accountSecurity
          ? 'account-security'
          : null;
      _screen._profileOpenSellerFlow = openSellerFlow;
      _screen._profileSectionRequest++;
    });
    _goToTab(4);
  }

  void _openSearch() {
    final home = _homeKey.currentState;
    if (home != null) {
      home.openSearch();
      return;
    }
    // A direct launch into another tab may not have built Home yet.
    Navigator.of(context).push(
      searchZoomRoute<void>(
        SearchPage(
          catalog: widget.serviceCatalog,
          loadProducts: widget.loadHomeProducts,
          loadFacilities: widget.loadHomeFacilities,
        ),
      ),
    );
  }

  Future<void> _openAddProduct() async {
    if (!_screen._sellerApproved ||
        _screen._user == null ||
        _screen._openingProduct) {
      return;
    }
    _screen._openingProduct = true;
    try {
      final submitted = await ProductsScreen.showAddProductPage(
        context,
        onViewProducts: () => _openSellerTool(SellerDestination.products),
        onBackHome: () => _goToTab(0),
      );
      if (submitted == true && mounted) await _refreshHome();
    } finally {
      _screen._openingProduct = false;
    }
  }

  SellerDashboardPage _buildSellerDashboardPage(SellerDestination destination) {
    final seller = _screen._user!;
    final navigator = Navigator.of(context);
    final ownerRoute = ModalRoute.of(context);
    return SellerDashboardPage(
      user: seller,
      service: widget.sellerService,
      initialDestination: destination,
      initialRecommendationSource:
          _screen._sellerRecommendationSources['${seller.id}'] ?? 'live',
      onRecommendationSourceChanged: (source) =>
          _screen._sellerRecommendationSources['${seller.id}'] = source,
      onBackToCampusHub: () {
        navigator.popUntil((route) => route == ownerRoute || route.isFirst);
        _goToTab(0);
      },
      onProfile: () => _openProfileDestination(),
      onMessages: _openMessages,
      onNotifications: _openNotifications,
      onSearch: _openSearch,
    );
  }

  void _openSellerTool(
    SellerDestination destination, {
    bool useDrawerTransition = false,
  }) {
    if (!_screen._sellerApproved || _screen._user == null) return;
    if (destination == SellerDestination.home) {
      _goToTab(0);
      return;
    }
    final navigator = Navigator.of(context);
    final seller = _screen._user!;
    final page = _buildSellerDashboardPage(destination);
    navigator
        .push(
          useDrawerTransition
              ? drawerRoute<void>(page)
              : MaterialPageRoute<void>(builder: (_) => page),
        )
        .then((_) {
          if (mounted && _screen._user?.id == seller.id) {
            _screen.change(() => _screen._sellerRefreshRevision++);
          }
        });
  }

  Widget _buildMessagesPage() => MessagesPage(
    fromDrawer: true,
    user: _screen._user,
    drawer: _nestedDrawer(SellerDestination.messages),
    onProfile: () {
      Navigator.pop(context);
      if (_screen._user != null) {
        _openProfileDestination();
      } else {
        _goToTab(4);
      }
    },
    onNotifications: _openNotifications,
  );

  void _openMessages() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => _buildMessagesPage()));
  }

  void _openNotifications() {
    openNotificationInbox(context);
  }

  Widget? _drawerDestinationPage(SellerDestination destination) {
    if (destination == SellerDestination.purchases) {
      return ProfileOrdersPage(
        fromDrawer: true,
        user: _screen._user,
        onProfile: () {
          Navigator.pop(context);
          _openProfileDestination();
        },
        onNotifications: _openNotifications,
        drawer: _nestedDrawer(SellerDestination.purchases),
        onBrowseProducts: () {
          Navigator.of(context).pop();
          _goToTab(1);
        },
      );
    }
    if (destination == SellerDestination.bookings) {
      return FacilityBookingHistoryScreen(
        fromDrawer: true,
        user: _screen._user,
        onProfile: () {
          Navigator.pop(context);
          _openProfileDestination();
        },
        onNotifications: _openNotifications,
        drawer: _nestedDrawer(SellerDestination.bookings),
        onBookFacility: () {
          Navigator.of(context).pop();
          _goToTab(3);
        },
      );
    }
    if (destination == SellerDestination.messages) {
      return _buildMessagesPage();
    }
    if (_screen._sellerApproved && _screen._user != null) {
      return _buildSellerDashboardPage(destination);
    }
    return null;
  }

  Widget _nestedDrawer(SellerDestination selected) => Builder(
    builder: (drawerContext) => CampusHubDrawer(
      user: _screen._user,
      sellerApproved: _screen._sellerApproved && _screen._user != null,
      sellerStatus: _screen._sellerStatus,
      selected: selected,
      onSelected: (destination) {
        final navigator = Navigator.of(drawerContext);
        navigator.pop();
        if (destination == selected) return;
        if (destination == SellerDestination.home) {
          navigator.popUntil((route) => route.isFirst);
          _goToTab(0);
          return;
        }
        if (destination == SellerDestination.profile) {
          navigator.popUntil((route) => route.isFirst);
          _openProfileDestination();
          return;
        }
        if (destination == SellerDestination.applyToSell) {
          navigator.popUntil((route) => route.isFirst);
          _openProfileDestination(openSellerFlow: true);
          return;
        }
        if (destination == SellerDestination.settings) {
          navigator.push(
            drawerRoute<void>(
              SettingsPage(
                user: _screen._user,
                sellerApproved:
                    _screen._sellerApproved && _screen._user != null,
              ),
            ),
          );
          return;
        }
        if (destination == SellerDestination.help) {
          navigator.push(drawerRoute<void>(const HelpSupportPage()));
          return;
        }
        final page = _drawerDestinationPage(destination);
        if (page != null) {
          navigator.pushReplacement(drawerRoute<void>(page));
        }
      },
      onProfile: () {
        final navigator = Navigator.of(drawerContext);
        navigator.pop();
        navigator.popUntil((route) => route.isFirst);
        _openProfileDestination();
      },
    ),
  );

  void _openDrawerDestination(SellerDestination destination) {
    Navigator.pop(context);
    final selectedOnDashboard = switch (_screen._currentIndex) {
      0 => SellerDestination.home,
      4 => SellerDestination.profile,
      _ => null,
    };
    if (destination == selectedOnDashboard) return;
    if (destination == SellerDestination.home) {
      _goToTab(0);
    } else if (destination == SellerDestination.applyToSell) {
      _openProfileDestination(openSellerFlow: true);
    } else if (destination == SellerDestination.help) {
      Navigator.of(context).push(drawerRoute<void>(const HelpSupportPage()));
    } else if (destination == SellerDestination.profile) {
      _openProfileDestination();
    } else if (destination == SellerDestination.settings) {
      Navigator.of(context).push(
        drawerRoute<void>(
          SettingsPage(
            user: _screen._user,
            sellerApproved: _screen._sellerApproved && _screen._user != null,
          ),
        ),
      );
    } else if (destination == SellerDestination.purchases ||
        destination == SellerDestination.bookings ||
        destination == SellerDestination.messages) {
      final page = _drawerDestinationPage(destination);
      if (page != null) {
        Navigator.of(context).push(drawerRoute<void>(page));
      }
    } else {
      _openSellerTool(destination, useDrawerTransition: true);
    }
  }

  List<Widget> _sectionHeaderSlivers(
    BuildContext context, {
    required int tabIndex,
  }) {
    final toolbarHeight = math.max(
      60.0,
      MediaQuery.textScalerOf(context).scale(18) * 1.2 + 16.0,
    );
    return [
      SliverAppBar(
        primary: false,
        systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: HomeAppColors.navy,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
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
        title: Container(
          key: const ValueKey('dashboard-brand-header'),
          color: Colors.transparent,
          padding: const EdgeInsets.only(top: 4, bottom: 8),
          child: CampusHubHeader(
            user: _screen._user,
            onNavy: true,
            onMenu: _openMenu,
            menuAnchor: _tabMenuAnchors[tabIndex],
            onProfile: () => _openProfileDestination(),
            onNotifications: _openNotifications,
            avatarKey: const ValueKey('dashboard-profile-avatar'),
            extraActions: [
              CartIconButton(
                key: const ValueKey('dashboard-header-cart'),
                badgeKey: _tabCartKeys[tabIndex],
                iconColor: Colors.white,
                icon: LucideIcons.shoppingCart,
              ),
            ],
          ),
        ),
      ),
      SliverPersistentHeader(
        pinned: true,
        delegate: NavySearchHeaderDelegate(
          decorationKey: const ValueKey('seller-header-gradient'),
          height: navySearchHeaderHeight(context, bottomPadding: 12),
          bottomRadius: 18,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: HeaderSearchButton(
              key: const ValueKey('dashboard-search-bar'),
              onPressed: _openSearch,
              asSearchBar: true,
              hint: 'Search CampusHub...',
              fontFamily: 'Montserrat',
            ),
          ),
        ),
      ),
    ];
  }

  Widget _buildView(BuildContext context) {
    final isSeller = _screen._sellerApproved && _screen._user != null;
    final topPadding = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: HomeAppColors.navy,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        key: _scaffoldKey,
        extendBody: true,
        backgroundColor: HomeAppColors.white,
        onDrawerChanged: (opened) {
          if (opened &&
              !_screen._sellerApproved &&
              _screen._user != null &&
              _screen._user!.userType != 'admin') {
            unawaited(_loadUserName());
          }
        },
        drawer: CampusHubDrawer(
          user: _screen._user,
          sellerApproved: _screen._sellerApproved && _screen._user != null,
          sellerStatus: _screen._sellerStatus,
          selected: switch (_screen._currentIndex) {
            0 => SellerDestination.home,
            4 => SellerDestination.profile,
            _ => null,
          },
          onSelected: _openDrawerDestination,
          onProfile: () {
            Navigator.pop(context);
            _openProfileDestination();
          },
        ),
        body: Column(
          children: [
            if (topPadding > 0)
              Container(height: topPadding, color: HomeAppColors.navy),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: PageView(
                  physics: const NeverScrollableScrollPhysics(),
                  controller: _pageController,
                  onPageChanged: (index) {
                    FocusManager.instance.primaryFocus?.unfocus();
                    _screen.change(() => _screen._currentIndex = index);
                  },
                  children:
                      [
                            HomePage(
                              key: _homeKey,
                              headerSlivers: _sectionHeaderSlivers(
                                context,
                                tabIndex: 0,
                              ),
                              scrollController: _tabScrollControllers[0],
                              refreshKey: _tabRefreshKeys[0],
                              active: _screen._currentIndex == 0,
                              firstName: _screen._firstName,
                              preferredCategories:
                                  _screen._user?.preferredCategoryIds ??
                                  const [],
                              onCategory: (category) {
                                _screen.change(() {
                                  _screen._preferredCategory = category;
                                  _screen._categorySelectionRevision++;
                                });
                                _goToTab(1);
                              },
                              showPromotionalBanners: true,
                              showWelcomeGreeting: false,
                              sellerSections:
                                  _screen._sellerApproved &&
                                      _screen._user != null
                                  ? SellerShopCard(
                                      key: ValueKey(
                                        'home-seller-card-${_screen._user!.id}',
                                      ),
                                      user: _screen._user!,
                                      service: widget.sellerService,
                                      refreshRevision:
                                          _screen._sellerRefreshRevision,
                                      onOpen: () => _openSellerTool(
                                        SellerDestination.overview,
                                      ),
                                    )
                                  : _screen._accessError != null
                                  ? TextButton(
                                      onPressed: _loadUserName,
                                      child: Text(_screen._accessError!),
                                    )
                                  : null,
                              onMarketplace: () => _goToTab(1),
                              onFacilities: () => _goToTab(3),
                              onServices: () => _goToTab(2),
                              onRefresh: _refreshHome,
                              catalog: widget.serviceCatalog,
                              loadProducts: widget.loadHomeProducts,
                              loadRecommended: _screen._user == null
                                  ? null
                                  : () => ProductService.fetchRecommendedFeed(
                                      userId: _screen._user!.id,
                                      personalizedOnly: false,
                                    ),
                              loadFacilities: widget.loadHomeFacilities,
                              // Same rule as Marketplace "Hide my products".
                              viewerRef: _screen._user == null
                                  ? null
                                  : 'mobile:${_screen._user!.id}',
                              productBuilder: (product) =>
                                  MarketplacePreviewCard(
                                    product: product,
                                    viewerRef: _screen._user == null
                                        ? null
                                        : 'mobile:${_screen._user!.id}',
                                  ),
                            ),
                            _MarketplacePage(
                              active: _screen._currentIndex == 1,
                              viewerRef: _screen._user == null
                                  ? null
                                  : 'mobile:${_screen._user!.id}',
                              preferredCategories:
                                  _screen._user?.preferredCategoryIds ??
                                  const [],
                              initialCategory: _screen._preferredCategory,
                              selectionRevision:
                                  _screen._categorySelectionRevision,
                              headerSlivers: _sectionHeaderSlivers(
                                context,
                                tabIndex: 1,
                              ),
                              scrollController: _tabScrollControllers[1],
                              refreshKey: _tabRefreshKeys[1],
                            ),
                            ServicesPage(
                              catalog: widget.serviceCatalog,
                              headerSlivers: _sectionHeaderSlivers(
                                context,
                                tabIndex: 2,
                              ),
                              scrollController: _tabScrollControllers[2],
                              refreshKey: _tabRefreshKeys[2],
                            ),
                            FacilitiesPage(
                              headerSlivers: _sectionHeaderSlivers(
                                context,
                                tabIndex: 3,
                              ),
                              scrollController: _tabScrollControllers[3],
                              refreshKey: _tabRefreshKeys[3],
                            ),
                            ProfilePage(
                              transparentBackground: true,
                              active: _screen._currentIndex == 4,
                              headerSlivers: _sectionHeaderSlivers(
                                context,
                                tabIndex: 4,
                              ),
                              scrollController: _tabScrollControllers[4],
                              refreshKey: _tabRefreshKeys[4],
                              initialSection: _screen._profileInitialSection,
                              openSellerFlow: _screen._profileOpenSellerFlow,
                              sectionRequest: _screen._profileSectionRequest,
                              sellerService: widget.sellerService,
                              onHome: () => _goToTab(0),
                              onMarketplace: () => _goToTab(1),
                              onMessages: _openMessages,
                              onNotifications: _openNotifications,
                              onSellerAccessChanged: _loadUserName,
                              onUserChanged: (user) {
                                if (mounted && user.id == _screen._user?.id) {
                                  _screen.change(() => _screen._user = user);
                                }
                              },
                            ),
                          ]
                          .asMap()
                          .entries
                          .map(
                            (entry) => RetainedTab(
                              key: ValueKey('dashboard-tab-${entry.key}'),
                              child: entry.value,
                            ),
                          )
                          .toList(),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: FloatingBottomNavbar(
          currentIndex: _screen._currentIndex,
          onTap: (index) {
            if (index == 4 && _screen._profileOpenSellerFlow) {
              _screen.change(() => _screen._profileOpenSellerFlow = false);
            }
            _goToTab(index);
          },
          onCenterActionTap: isSeller ? _openAddProduct : null,
        ),
      ),
    );
  }
}

class _MarketplacePage extends StatefulWidget {
  const _MarketplacePage({
    this.active = true,
    this.initialCategory,
    this.selectionRevision = 0,
    this.viewerRef,
    this.preferredCategories = const [],
    this.headerSlivers = const [],
    this.scrollController,
    this.refreshKey,
  });
  final bool active;
  final String? initialCategory;
  final int selectionRevision;
  final String? viewerRef;
  final List<String> preferredCategories;
  final List<Widget> headerSlivers;
  final ScrollController? scrollController;
  final GlobalKey<RefreshIndicatorState>? refreshKey;

  @override
  State<_MarketplacePage> createState() => _MarketplacePageState();
}

class _MarketplacePageState extends State<_MarketplacePage>
    with WidgetsBindingObserver {
  late final _MarketplacePageController _screen = _MarketplacePageController(
    () => widget,
  );

  @override
  Widget build(BuildContext context) => GetBuilder<_MarketplacePageController>(
    init: _screen,
    global: false,
    autoRemove: false,
    builder: (_) => _buildView(context),
  );

  Timer? _productPoll;
  final ScrollController _scrollController = ScrollController();

  ScrollController get _effectiveScrollController =>
      widget.scrollController ?? _scrollController;

  @override
  void didUpdateWidget(covariant _MarketplacePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active && !widget.active) {
      // Leaving Marketplace: next visit starts clean (category, price, sort, toggles).
      _screen.change(() => _screen._filters = const MarketplaceFilterState());
    }
    if (widget.selectionRevision != oldWidget.selectionRevision &&
        widget.initialCategory != null) {
      // Home -> Marketplace category shortcut: keep sort, price and toggles,
      // replace only the category selection.
      _screen._filters = _screen._filters.withSingleCategory(
        ProductItem.canonicalCategory(widget.initialCategory!),
      );
    }
  }

  List<String> get _categories => [
    'All',
    ..._screen._categoryEntries.map((category) => category.name),
  ];

  Future<void> _fetchCategories() async {
    final categories = await ProductService.fetchCategories();
    if (mounted) _screen.change(() => _screen._categoryEntries = categories);
  }

  Future<void> _openCategoryFilter() async {
    final applied = await showMarketplaceFilterSheet(
      context,
      initial: _screen._filters,
      categories: _categories,
    );
    if (applied == null || !mounted) return;
    _screen.change(() => _screen._filters = applied);
  }

  List<ProductItem> get _filteredCategoryProducts => _screen._filters.apply(
    _screen._products,
    viewerRef: widget.viewerRef,
    preferredCategories: widget.preferredCategories,
  );

  IconData _getCategoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'all':
        return Icons.grid_view_rounded;
      case 'meals':
        return Icons.restaurant_rounded;
      case 'snacks':
        return Icons.cookie_outlined;
      case 'desserts':
        return Icons.cake_outlined;
      case 'beverages':
        return Icons.local_cafe_outlined;
      case 'combo meals':
        return Icons.fastfood_rounded;
      case 'breakfast':
        return Icons.breakfast_dining_rounded;
      case 'school supplies':
        return Icons.backpack_outlined;
      case 'clothing and merch':
        return Icons.checkroom_rounded;
      case 'accessories':
        return Icons.watch_outlined;
      case 'personal care':
        return Icons.clean_hands_outlined;
      case 'services':
        return Icons.build_outlined;
      case 'stationery':
        return Icons.edit_note_rounded;
      case 'books and reviewers':
        return Icons.menu_book_rounded;
      case 'home & living':
        return Iconsax.home_copy;
      case 'sports':
        return Icons.sports_basketball_rounded;
      case 'others':
      default:
        return Icons.category_outlined;
    }
  }

  Widget _buildCategoryCards() => MarketplaceCategoryBar(
    categories: _categories,
    selected: {for (final c in _screen._filters.categories) c.toLowerCase()},
    iconFor: _getCategoryIcon,
    onSelected: (category) => _screen.change(
      () => _screen._filters = _screen._filters.selectOrClearCategory(category),
    ),
    filterActive: !_screen._filters.isDefault,
    onFilter: _openCategoryFilter,
  );

  @override
  void initState() {
    super.initState();
    _screen._filters = MarketplaceFilterState.defaults.withSingleCategory(
      ProductItem.canonicalCategory(widget.initialCategory ?? 'All'),
    );
    unawaited(_fetchCategories());
    _fetchApprovedProducts();
    WidgetsBinding.instance.addObserver(this);
    _productPoll = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _quietRefreshProducts(),
    );
  }

  @override
  void dispose() {
    _screen.onDelete();
    WidgetsBinding.instance.removeObserver(this);
    _productPoll?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _quietRefreshProducts();
  }

  Future<void> _fetchApprovedProducts() async {
    if (!mounted) return;
    _screen.change(() {
      _screen._isLoading = true;
      _screen._error = null;
    });
    try {
      final products = await ProductService.fetchApproved(
        includeOutOfStock: true,
      );
      if (!mounted) return;
      _screen._productSignature = ProductItem.listSignature(products);
      _screen.change(() => _screen._products = products);
    } catch (_) {
      if (!mounted) return;
      _screen.change(() => _screen._error = ProductService.connectionMessage);
    } finally {
      if (mounted) _screen.change(() => _screen._isLoading = false);
    }
  }

  Future<void> _quietRefreshProducts() async {
    if (!mounted ||
        _screen._quietLoading ||
        _screen._isLoading ||
        !widget.active) {
      return;
    }
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    _screen._quietLoading = true;
    try {
      final products = await ProductService.fetchApproved(
        includeOutOfStock: true,
      );
      if (!mounted) return;
      final signature = ProductItem.listSignature(products);
      if (signature == _screen._productSignature) return;
      _screen._productSignature = signature;
      _screen.change(() => _screen._products = products);
    } catch (_) {
      // Offline or server busy: keep the current list.
    } finally {
      _screen._quietLoading = false;
    }
  }

  Widget _buildView(BuildContext context) {
    final filteredCategoryProducts = _filteredCategoryProducts;
    final selectedCategories = _screen._filters.categories;
    final heading = selectedCategories.isEmpty
        ? 'Products'
        : selectedCategories.join(', ');

    return RefreshIndicator(
      key: widget.refreshKey,
      color: RefreshIndicatorColors.foreground,
      backgroundColor: RefreshIndicatorColors.background,
      notificationPredicate: (n) =>
          n.metrics.axis == Axis.vertical && n.depth == 0,
      onRefresh: _fetchApprovedProducts,
      child: CustomScrollView(
        key: const PageStorageKey('mobile-marketplace-list'),
        controller: _effectiveScrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        scrollCacheExtent: const ScrollCacheExtent.pixels(700),
        slivers: [
          ...widget.headerSlivers,
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              16,
              18,
              16,
              116 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildCategoryCards(),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          heading,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: DashboardScreen.primaryNavy,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildProductsSection(products: filteredCategoryProducts),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductsSection({required List<ProductItem> products}) {
    if (_screen._isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_screen._error != null) {
      return _ProductsMessageCard(
        icon: Icons.cloud_off_outlined,
        title: 'Unable to load products',
        message: _screen._error!,
        actionLabel: 'Retry',
        onAction: _fetchApprovedProducts,
      );
    }
    if (products.isEmpty) {
      final filters = _screen._filters;
      final categories = filters.categories;
      final onlyCategoryFiltered = filters
          .copyWith(categories: const <String>{})
          .isDefault;

      // a) Other filters (price, sort, toggles) hide everything.
      if (!onlyCategoryFiltered) {
        return _ProductsMessageCard(
          icon: LucideIcons.packageSearch,
          title: 'No matches',
          message:
              'No products fit your filters. Try a wider price range or fewer filters.',
          actionLabel: 'Clear Filters',
          onAction: () => _screen.change(
            () => _screen._filters = MarketplaceFilterState.defaults,
          ),
        );
      }
      // b) A category with nothing listed.
      if (categories.isNotEmpty) {
        final label = categories.length == 1
            ? categories.first.toLowerCase()
            : 'products in these categories';
        return _ProductsMessageCard(
          icon: LucideIcons.packageSearch,
          title: categories.length == 1 ? 'No $label yet' : 'Nothing here yet',
          message:
              "Sellers haven't listed any $label. Check back soon or browse other categories.",
          actionLabel: 'Browse All',
          onAction: () => _screen.change(
            () => _screen._filters = filters.copyWith(
              categories: const <String>{},
            ),
          ),
        );
      }
      // c) Whole marketplace empty.
      return _ProductsMessageCard(
        icon: LucideIcons.packageSearch,
        title: 'No Products Yet',
        message: 'Products from campus sellers will show here.',
        actionLabel: 'Refresh',
        outlined: true,
        onAction: _fetchApprovedProducts,
      );
    }
    return _ProductGrid(products: products, viewerRef: widget.viewerRef);
  }
}

class _ProductsMessageCard extends StatelessWidget {
  const _ProductsMessageCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    this.outlined = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;
  final bool outlined;

  static const _navy = DashboardScreen.primaryNavy;

  @override
  Widget build(BuildContext context) {
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    );
    return Container(
      key: const ValueKey('marketplace-empty-state'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: Color(0xFFEEF0F8),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: _navy, size: 20),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _navy,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 260),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF17172A),
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (outlined)
            OutlinedButton(
              onPressed: onAction,
              style: OutlinedButton.styleFrom(
                foregroundColor: _navy,
                side: const BorderSide(color: _navy),
                shape: buttonShape,
                minimumSize: const Size(0, 40),
              ),
              child: Text(
                actionLabel,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            )
          else
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                backgroundColor: _navy,
                foregroundColor: Colors.white,
                shape: buttonShape,
                minimumSize: const Size(0, 40),
              ),
              child: Text(
                actionLabel,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProductGrid extends StatelessWidget {
  const _ProductGrid({required this.products, this.viewerRef});

  final List<ProductItem> products;
  final String? viewerRef;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = (constraints.maxWidth - 14) / 2;
      final scaler = MediaQuery.textScalerOf(context);
      final extent = products.fold<double>(0, (height, product) {
        final next = ProductCard.gridExtent(width, scaler, product);
        return next > height ? next : height;
      });
      return GridView.builder(
        shrinkWrap: true,
        // No automatic status-bar padding above the first row.
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: products.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          mainAxisExtent: extent,
        ),
        itemBuilder: (context, index) => Align(
          alignment: Alignment.topCenter,
          child: ProductCard(
            product: products[index],
            viewerRef: viewerRef,
            onOpen: () => openMarketplaceProduct(context, products[index]),
          ),
        ),
      );
    },
  );
}
