import '../theme/refresh_indicator_colors.dart';
import '../widgets/marketplace/product_card.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'products_screen.dart';
import 'facility_screen.dart';
import 'services_screen.dart';
import 'messages_screen.dart';
import 'profile_page.dart';
import 'profile_details_pages.dart';
import 'help_support_page.dart';
import 'facilities/facility_booking_history_screen.dart';
import 'seller_dashboard_page.dart';
import '../services/auth_service.dart';
import '../services/profile_photo_service.dart';
import '../services/seller_application_service.dart';
import '../widgets/navigation/seller_drawer.dart';
import '../widgets/navigation/drawer_page_scaffold.dart';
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
import '../widgets/notification_permission_sheet.dart';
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

  final LayerLink _drawerMenuAnchor = LayerLink();
  OverlayEntry? _drawerHint;

  void _hideDrawerHint() {
    _drawerHint?.remove();
    _drawerHint?.dispose();
    _drawerHint = null;
  }

  Future<void> _maybeShowDrawerHint(AuthUser user) async {
    if (_screen._drawerHintCheckedForUser == user.id ||
        _screen._currentIndex != 0) {
      return;
    }
    _screen._drawerHintCheckedForUser = user.id;
    final preferences = await SharedPreferences.getInstance();
    final key = 'campushub_drawer_hint_seen_${user.id}';
    if (preferences.getBool(key) == true || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _screen._currentIndex != 0 ||
          _screen._user?.id != user.id) {
        return;
      }
      _hideDrawerHint();
      _drawerHint = OverlayEntry(
        builder: (_) => Positioned(
          left: 0,
          top: 0,
          child: CompositedTransformFollower(
            link: _drawerMenuAnchor,
            showWhenUnlinked: false,
            offset: const Offset(0, 52),
            child: Material(
              color: HomeAppColors.navy,
              elevation: 8,
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 258,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Tap here for your purchases, bookings, and shop.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () async {
                            _hideDrawerHint();
                            await preferences.setBool(key, true);
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Got It'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      Overlay.of(context).insert(_drawerHint!);
    });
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
        unawaited(_maybeShowDrawerHint(user));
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
        _screen._firstName =
            _screen._user?.firstName ?? user?.firstName ?? '';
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
    super.dispose();
  }

  void _goToTab(int index) {
    if (index == _screen._currentIndex) return;
    _hideDrawerHint();
    FocusManager.instance.primaryFocus?.unfocus();
    _screen.change(() => _screen._currentIndex = index);
    _pageController.jumpToPage(index);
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
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Profile')),
            body: ProfilePage(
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
      MaterialPageRoute<void>(
        builder: (_) => SearchPage(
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

  void _openSellerTool(SellerDestination destination) {
    if (!_screen._sellerApproved || _screen._user == null) return;
    if (destination == SellerDestination.home) {
      _goToTab(0);
      return;
    }
    final navigator = Navigator.of(context);
    final ownerRoute = ModalRoute.of(context);
    final seller = _screen._user!;
    navigator
        .push(
          MaterialPageRoute<void>(
            builder: (_) => SellerDashboardPage(
              user: seller,
              service: widget.sellerService,
              initialDestination: destination,
              initialRecommendationSource:
                  _screen._sellerRecommendationSources['${seller.id}'] ??
                  'live',
              onRecommendationSourceChanged: (source) =>
                  _screen._sellerRecommendationSources['${seller.id}'] = source,
              onBackToCampusHub: () {
                navigator.popUntil(
                  (route) => route == ownerRoute || route.isFirst,
                );
                _goToTab(0);
              },
              onProfile: () => _openProfileDestination(),
              onMessages: _openMessages,
              onNotifications: _openNotifications,
              onSearch: _openSearch,
            ),
          ),
        )
        .then((_) {
          if (mounted && _screen._user?.id == seller.id) {
            _screen.change(() => _screen._sellerRefreshRevision++);
          }
        });
  }

  void _openMessages() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _screen._user != null
            ? DrawerPageScaffold(
                title: 'Messages',
                user: _screen._user!,
                drawer: _nestedDrawer(SellerDestination.messages),
                onProfile: () {
                  Navigator.pop(context);
                  _openProfileDestination();
                },
                onSearch: _openSearch,
                onNotifications: _openNotifications,
                body: const MessagesPage(),
              )
            : Scaffold(
                backgroundColor: Colors.white,
                appBar: DrawerPageScaffold.appBar(
                  context,
                  title: 'Messages',
                  user: _screen._user,
                  onProfile: () {
                    Navigator.of(context).pop();
                    _goToTab(4);
                  },
                  onSearch: _openSearch,
                  onNotifications: _openNotifications,
                ),
                body: const MessagesPage(),
              ),
      ),
    );
  }

  void _openNotifications() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => const NotificationPermissionSheet(),
    );
  }

  Widget _nestedDrawer(SellerDestination selected) => CampusHubDrawer(
    user: _screen._user,
    sellerApproved: _screen._sellerApproved && _screen._user != null,
    sellerStatus: _screen._sellerStatus,
    selected: selected,
    onSelected: (destination) {
      Navigator.of(context).pop(); // Close nested drawer.
      Navigator.of(context).pop(); // Leave nested page.
      _openDrawerDestination(destination, fromNested: true);
    },
    onProfile: () {
      Navigator.of(context).pop();
      Navigator.of(context).pop();
      _openProfileDestination();
    },
  );

  void _openDrawerDestination(
    SellerDestination destination, {
    bool fromNested = false,
  }) {
    if (!fromNested) Navigator.pop(context);
    if (destination == SellerDestination.home) {
      _goToTab(0);
    } else if (destination == SellerDestination.overview) {
      _openSellerTool(SellerDestination.overview);
    } else if (destination == SellerDestination.purchases) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ProfileOrdersPage(
            fromDrawer: _screen._user != null,
            user: _screen._user,
            onProfile: () {
              Navigator.pop(context);
              _openProfileDestination();
            },
            onSearch: _openSearch,
            onNotifications: _openNotifications,
            drawer: _nestedDrawer(SellerDestination.purchases),
          ),
        ),
      );
    } else if (destination == SellerDestination.bookings) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FacilityBookingHistoryScreen(
            fromDrawer: _screen._user != null,
            user: _screen._user,
            onProfile: () {
              Navigator.pop(context);
              _openProfileDestination();
            },
            onSearch: _openSearch,
            onNotifications: _openNotifications,
            drawer: _nestedDrawer(SellerDestination.bookings),
          ),
        ),
      );
    } else if (destination == SellerDestination.messages) {
      _openMessages();
    } else if (destination == SellerDestination.applyToSell) {
      _openProfileDestination(openSellerFlow: true);
    } else if (destination == SellerDestination.help) {
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const HelpSupportPage()));
    } else if (destination == SellerDestination.profile ||
        destination == SellerDestination.settings) {
      _openProfileDestination(
        accountSecurity: destination == SellerDestination.settings,
      );
    } else {
      _openSellerTool(destination);
    }
  }

  Widget _buildView(BuildContext context) {
    final isSeller = _screen._sellerApproved && _screen._user != null;
    final header = Container(
      key: const ValueKey('dashboard-brand-header'),
      color: Colors.transparent,
      child: _NavyHeaderBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 8),
                child: CampusHubHeader(
                  user: _screen._user,
                  onNavy: true,
                  onMenu: _openMenu,
                  menuAnchor: _drawerMenuAnchor,
                  onProfile: () => _openProfileDestination(),
                  onNotifications: _openNotifications,
                  avatarKey: const ValueKey('dashboard-profile-avatar'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: HeaderSearchButton(
                  key: const ValueKey('dashboard-search-bar'),
                  onPressed: _openSearch,
                  asSearchBar: true,
                  hint: 'Search CampusHub...',
                  fontFamily: 'Montserrat',
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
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
            header,
            Expanded(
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
                            active: _screen._currentIndex == 0,
                            firstName: _screen._firstName,
                            preferredCategories:
                                _screen._user?.preferredCategoryIds ?? const [],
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
                                _screen._sellerApproved && _screen._user != null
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
                                  ),
                            loadFacilities: widget.loadHomeFacilities,
                            // Same rule as Marketplace "Hide my products".
                            viewerRef: _screen._user == null
                                ? null
                                : 'mobile:${_screen._user!.id}',
                            productBuilder: (product) => MarketplacePreviewCard(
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
                            initialCategory: _screen._preferredCategory,
                            selectionRevision:
                                _screen._categorySelectionRevision,
                          ),
                          ServicesPage(catalog: widget.serviceCatalog),
                          const FacilitiesPage(),
                          ProfilePage(
                            transparentBackground: true,
                            active: _screen._currentIndex == 4,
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

/// Solid navy follows the header's safe area, identity row and search bar.
class _NavyHeaderBackground extends StatelessWidget {
  const _NavyHeaderBackground({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    // Retained for existing header finders, although the surface is now solid.
    key: const ValueKey('seller-header-gradient'),
    decoration: const BoxDecoration(
      color: HomeAppColors.navy,
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
    ),
    child: child,
  );
}

class _MarketplacePage extends StatefulWidget {
  const _MarketplacePage({
    this.active = true,
    this.initialCategory,
    this.selectionRevision = 0,
    this.viewerRef,
  });
  final bool active;
  final String? initialCategory;
  final int selectionRevision;
  final String? viewerRef;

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

  @override
  void didUpdateWidget(covariant _MarketplacePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active && !widget.active) {
      // Leaving Marketplace: next visit starts clean (category, price, sort, toggles).
      _screen.change(() => _screen._filters = const MarketplaceFilterState());
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    }
    if (widget.selectionRevision != oldWidget.selectionRevision &&
        widget.initialCategory != null) {
      // Home -> Marketplace category shortcut: keep sort, price and toggles,
      // replace only the category selection.
      _screen._filters = _screen._filters.withSingleCategory(
        ProductItem.canonicalCategory(widget.initialCategory!),
      );
    }
    if (!oldWidget.active && widget.active) {
      unawaited(_quietRefreshProducts());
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

  List<ProductItem> get _filteredCategoryProducts =>
      _screen._filters.apply(_screen._products, viewerRef: widget.viewerRef);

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
      color: RefreshIndicatorColors.foreground,
      backgroundColor: RefreshIndicatorColors.background,
      onRefresh: _fetchApprovedProducts,
      child: ListView(
        controller: _scrollController,
        scrollCacheExtent: const ScrollCacheExtent.pixels(700),
        padding: EdgeInsets.fromLTRB(
          16,
          18,
          16,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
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
                    color: Colors.black,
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
      // c) Whole marketplace empty (own products may be hidden).
      final ownHidden =
          filters.hideOwnProducts &&
          widget.viewerRef != null &&
          _screen._products.any((p) => p.sellerRef == widget.viewerRef);
      return _ProductsMessageCard(
        icon: LucideIcons.packageSearch,
        title: 'No products yet',
        message: ownHidden
            ? 'The marketplace is still empty. Your own listings are hidden here.'
            : 'The marketplace is still empty. New products will show up here.',
        actionLabel: 'Refresh',
        onAction: _fetchApprovedProducts,
        secondaryLabel: ownHidden ? 'Show My Products' : null,
        onSecondary: ownHidden
            ? () => _screen.change(
                () => _screen._filters = filters.copyWith(
                  hideOwnProducts: false,
                ),
              )
            : null,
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
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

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
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: const Color(0xFFEEF0F8),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, color: _navy, size: 30),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _navy,
              fontSize: 16,
              fontWeight: FontWeight.w700,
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
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (secondaryLabel != null && onSecondary != null)
                OutlinedButton(
                  onPressed: onSecondary,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _navy,
                    side: const BorderSide(color: _navy),
                    shape: buttonShape,
                    minimumSize: const Size(0, 40),
                  ),
                  child: Text(
                    secondaryLabel!,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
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
