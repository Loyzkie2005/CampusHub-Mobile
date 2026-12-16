import '../theme/refresh_indicator_colors.dart';
import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import '../theme/app_typography.dart';

import '../models/facility_item.dart';
import '../models/product_item.dart';
import '../models/service_item.dart';
import '../services/facility_service.dart';
import '../services/product_service.dart';
import '../services/buyer_recommendation_signals.dart';
import '../services/service_catalog.dart';
import '../widgets/home/home_preview_cards.dart';
import '../widgets/home/campus_home_banners.dart';
import '../widgets/navigation/drawer_route.dart';
import 'search_page.dart';
import '../controllers/favorites_controller.dart';
import '../widgets/marketplace/product_card.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/home_page_controllers.dart';

const homeNavy = HomeAppColors.navy;
const homeGold = HomeAppColors.gold;
const homeMuted = HomeAppColors.secondaryText;
const homeLine = HomeAppColors.cardBorder;
const homeLight = HomeAppColors.appBackground;

/// Home uses the existing catalogs. Search never substitutes sample data.
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.firstName,
    required this.onMarketplace,
    required this.onFacilities,
    required this.onServices,
    required this.onRefresh,
    required this.productBuilder,
    this.catalog = const ServiceCatalog(),
    this.loadProducts = ProductService.fetchApproved,
    this.loadRecommended,
    this.loadFacilities = FacilityService.fetchFacilities,
    this.sellerSections,
    this.showPromotionalBanners = true,
    this.showWelcomeGreeting = true,
    this.active = true,
    this.preferredCategories = const [],
    this.onCategory,
    this.viewerRef,
    this.headerSlivers = const [],
    this.scrollController,
    this.refreshKey,
  });

  final String firstName;
  final VoidCallback onMarketplace, onFacilities, onServices;
  final Future<void> Function() onRefresh;
  final Widget Function(ProductItem) productBuilder;
  final ServiceCatalog catalog;
  final Future<List<ProductItem>> Function() loadProducts;
  final Future<RecommendedFeed> Function()? loadRecommended;
  final Future<FacilityServiceResult> Function() loadFacilities;
  final Widget? sellerSections;
  final bool showPromotionalBanners;
  final bool showWelcomeGreeting;
  final bool active;
  final List<String> preferredCategories;
  final ValueChanged<String>? onCategory;
  final List<Widget> headerSlivers;
  final ScrollController? scrollController;
  final GlobalKey<RefreshIndicatorState>? refreshKey;

  /// Signed-in seller reference (for example `mobile:7`). The Marketplace
  /// preview leaves out this seller's own products.
  final String? viewerRef;

  @override
  State<HomePage> createState() => HomePageState();
}

class HomePageState extends State<HomePage> with WidgetsBindingObserver {
  late final HomePageController _screen = HomePageController(() => widget);

  @override
  Widget build(BuildContext context) => GetBuilder<HomePageController>(
    init: _screen,
    global: false,
    autoRemove: false,
    builder: (_) => _buildView(context),
  );

  Timer? _productPoll;
  Timer? _bannerTimer;

  ScaffoldMessengerState? _messenger;
  VoidCallback? _removeFavoritesListener;
  int _favoritesRevision = 0;
  StreamSubscription<int>? _behaviorSubscription;
  Timer? _behaviorRefresh;
  void _scheduleBehaviorRefresh() {
    _behaviorRefresh?.cancel();
    _behaviorRefresh = Timer(const Duration(milliseconds: 250), () {
      if (mounted && widget.active) unawaited(_quietRefreshRecommended());
    });
  }

  @override
  void initState() {
    super.initState();
    _load();
    _behaviorSubscription = BuyerRecommendationSignals.changes.listen((id) {
      if (widget.viewerRef == 'mobile:$id') _scheduleBehaviorRefresh();
    });
    final favorites = FavoritesController.instance;
    _favoritesRevision = favorites.revision;
    _removeFavoritesListener = favorites.addListener(() {
      if (_favoritesRevision == favorites.revision) return;
      _favoritesRevision = favorites.revision;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            widget.active &&
            widget.viewerRef == favorites.accountRef &&
            widget.viewerRef != null) {
          _scheduleBehaviorRefresh();
        }
      });
    });
    WidgetsBinding.instance.addObserver(this);
    _productPoll = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _quietRefreshProducts(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
  }

  @override
  void dispose() {
    _removeFavoritesListener?.call();
    _behaviorSubscription?.cancel();
    _behaviorRefresh?.cancel();
    _screen.onDelete();
    _hideNewProductBanner();
    WidgetsBinding.instance.removeObserver(this);
    _productPoll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _quietRefreshProducts();
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final prefsChanged = !listEquals(
      oldWidget.preferredCategories,
      widget.preferredCategories,
    );
    // Dashboard loads the signed-in account after Home's first build.
    if (oldWidget.viewerRef != widget.viewerRef ||
        (oldWidget.loadRecommended == null) !=
            (widget.loadRecommended == null) ||
        prefsChanged) {
      _screen._recommendedIds = {};
      _recommendedSignature = "";
      _screen._recommended = _readRecommended();
    }
    if (prefsChanged) {
      if (_screen._cachedProducts != null) {
        _screen._cachedProducts = _rankProducts(_screen._cachedProducts!);
      }
      _screen._products = _observed(_screen._products.then(_rankProducts));
    }
    if (!oldWidget.active && widget.active) _scheduleBehaviorRefresh();
    if (oldWidget.active && !widget.active) {
      _hideNewProductBanner();
    }
  }

  bool get _hasBuyerSections =>
      widget.viewerRef != null && widget.sellerSections == null;

  Future<RecommendedFeed>? _readRecommended() {
    final generation = ++_recommendationGeneration;
    final load = widget.loadRecommended;
    if (load == null) {
      _screen._recommendedIds = {};
      return null;
    }
    return _observed(
      Future.sync(load).then((feed) {
        if (!mounted || generation != _recommendationGeneration) {
          return const RecommendedFeed(products: [], personalized: false);
        }
        // The popularity feed is already ranked by completed paid units,
        // then recorded interest. Preferences must not override that order.
        final orderedFeed = feed;
        final ids = <int>{
          for (final r in _eligible(
            _hasBuyerSections && !orderedFeed.personalized
                ? const <ProductItem>[]
                : orderedFeed.products,
          ).take(6))
            if (r.id != null) r.id!,
        };
        if (mounted &&
            (ids.length != _screen._recommendedIds.length ||
                !ids.containsAll(_screen._recommendedIds))) {
          _screen.change(() => _screen._recommendedIds = ids);
        } else {
          _screen._recommendedIds = ids;
        }
        return orderedFeed;
      }),
    );
  }

  Future<T> _observed<T>(Future<T> future) {
    // Sections below the viewport may attach their FutureBuilder later.
    future.ignore();
    return future;
  }

  static List<T> _dedupeById<T>(List<T> rows, Object? Function(T) idOf) {
    final seen = <Object>{};
    final result = <T>[];
    for (final row in rows) {
      final id = idOf(row);
      if (id == null || seen.add(id)) result.add(row);
    }
    return result;
  }

  static List<ProductItem> _dedupeProducts(List<ProductItem> rows) =>
      _dedupeById(rows, (r) => r.id);

  static List<FacilityItem> _dedupeFacilities(List<FacilityItem> rows) =>
      _dedupeById(rows, (r) => r.id);

  static List<ServiceItem> _dedupeServices(List<ServiceItem> rows) =>
      _dedupeById(rows, (r) => r.id);

  static String _signatureOf(List<ProductItem> rows) =>
      ProductItem.listSignature(rows);

  void _load() {
    _screen._cachedProducts = null;
    _screen._products = _readProducts();
    _screen._products.then<void>((rows) {
      _screen._cachedProducts = rows;
      _screen._productSignature = _signatureOf(rows);
      _screen._knownIds = {
        for (final p in rows)
          if (p.id != null) p.id!,
      };
      _screen._hasLoadedProducts = true;
    }, onError: (Object _) {});
    _screen._recommended = _readRecommended();
    _screen._facilities = _readFacilities();
    _screen._services = _readServices();
  }

  // "Popular now" / "Picked for you" also refresh while Home sits idle.
  String _recommendedSignature = '';
  int _recommendationGeneration = 0;
  Future<void> _quietRefreshRecommended() async {
    final next = _readRecommended();
    final generation = _recommendationGeneration;
    if (next == null) return;
    try {
      final feed = await next;
      final signature =
          "${feed.personalized}:${feed.mode}:${_signatureOf(feed.products)}";
      if (!mounted ||
          generation != _recommendationGeneration ||
          signature == _recommendedSignature) {
        return;
      }
      _recommendedSignature = signature;
      _screen.change(
        () => _screen._recommended = Future<RecommendedFeed>.value(feed),
      );
    } catch (_) {
      // Keep the current section when offline.
    }
  }

  Future<void> _quietRefreshProducts() async {
    if (!mounted || _screen._quietLoading || !widget.active) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    _screen._quietLoading = true;
    unawaited(_quietRefreshRecommended());
    try {
      final fresh = await _readProducts();
      final signature = _signatureOf(fresh);
      if (!mounted || signature == _screen._productSignature) return;
      final hadBaseline = _screen._hasLoadedProducts;
      final newOnes = hadBaseline
          ? fresh
                .where(
                  (p) =>
                      p.id != null &&
                      !_screen._knownIds.contains(p.id) &&
                      (widget.viewerRef == null ||
                          p.sellerRef != widget.viewerRef),
                )
                .toList()
          : const <ProductItem>[];
      _screen._knownIds = {
        for (final p in fresh)
          if (p.id != null) p.id!,
      };
      _screen._hasLoadedProducts = true;
      _screen._productSignature = signature;
      _screen._cachedProducts = fresh;
      _screen.change(() {
        _screen._products = Future<List<ProductItem>>.value(fresh);
      });
      if (newOnes.isNotEmpty && mounted) _showNewProductBanner(newOnes);
    } catch (_) {
      // Offline or server busy: keep the current list.
    } finally {
      _screen._quietLoading = false;
    }
  }

  void _hideNewProductBanner() {
    _bannerTimer?.cancel();
    _bannerTimer = null;
    if (_messenger?.mounted == true) {
      _messenger!.hideCurrentMaterialBanner();
    }
  }

  void _showNewProductBanner(List<ProductItem> items) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    _messenger = messenger;
    final first = items.first;
    final title = items.length == 1
        ? first.name
        : '${first.name} and ${items.length - 1} more';
    _hideNewProductBanner();
    messenger.showMaterialBanner(
      MaterialBanner(
        backgroundColor: const Color(0xFFEEF0F8),
        leading: const Icon(Icons.fiber_new_rounded, color: Color(0xFF1A1851)),
        content: Text.rich(
          TextSpan(
            children: [
              const TextSpan(
                text: 'New in Marketplace: ',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              TextSpan(
                text: items.length == 1 ? '$title · ${first.price}' : title,
              ),
            ],
          ),
          style: InterTypography.text(
            color: const Color(0xFF1A1851),
            fontSize: 13,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          TextButton(
            onPressed: () {
              _hideNewProductBanner();
              unawaited(openMarketplaceProduct(context, first));
            },
            child: Text(
              'View',
              style: InterTypography.text(
                color: const Color(0xFF1A1851),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    _bannerTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) _hideNewProductBanner();
    });
  }

  List<ProductItem> _rankProducts(List<ProductItem> rows) {
    // Preferences may break ties, but can never outrank higher paid sales.
    final indexed = ProductItem.prioritizeCategories(
      rows,
      widget.preferredCategories,
    ).asMap().entries.toList();
    indexed.sort((a, b) {
      final sales = b.value.soldCount.compareTo(a.value.soldCount);
      return sales == 0 ? a.key.compareTo(b.key) : sales;
    });
    return indexed.map((row) => row.value).toList();
  }

  Future<List<ProductItem>> _readProducts() =>
      _observed(widget.loadProducts().then(_rankProducts));

  Future<List<FacilityItem>> _readFacilities() => _observed(
    widget.loadFacilities().then((result) {
      if (!result.success) throw StateError('Facility catalog unavailable');
      return result.facilities.map(FacilityItem.fromJson).toList();
    }),
  );

  Future<List<ServiceItem>> _readServices() => _observed(
    widget.catalog.fetchServices().then(
      (rows) => rows.where((row) => row.active).toList(),
    ),
  );

  Future<void> _refresh() async {
    _screen.change(_load);
    // Futures render their own errors; a failed catalog does not hide others.
    await Future.wait<void>([
      widget.onRefresh(),
      _screen._products.then<void>((_) {}, onError: (Object _) {}),
      _screen._facilities.then<void>((_) {}, onError: (Object _) {}),
      _screen._services.then<void>((_) {}, onError: (Object _) {}),
    ]);
  }

  /// The shell header reuses Home's already-loaded catalog futures.
  void openSearch() {
    _hideNewProductBanner();
    Navigator.of(context).push(
      searchZoomRoute<void>(
        SearchPage(
          catalog: widget.catalog,
          loadProducts: widget.loadProducts,
          loadFacilities: widget.loadFacilities,
          initialProducts: _screen._products,
          initialFacilities: _screen._facilities,
          initialServices: _screen._services,
        ),
      ),
    );
  }

  Widget _section<T>({
    required String title,
    required Future<List<T>> future,
    required VoidCallback onAll,
    required VoidCallback retry,
    required String empty,
    required Widget Function(List<T>) content,
    bool hideWhenEmpty = false,
    List<T> Function(List<T>)? visible,
    List<T>? fallbackData,
  }) => FutureBuilder<List<T>>(
    future: future,
    builder: (context, snapshot) {
      final hasFallback =
          snapshot.connectionState != ConnectionState.done &&
          !snapshot.hasError &&
          fallbackData != null;
      final loaded =
          snapshot.connectionState == ConnectionState.done || hasFallback;
      final raw = hasFallback ? fallbackData : (snapshot.data ?? <T>[]);
      final rows = visible == null ? raw : visible(raw);
      if (hideWhenEmpty && loaded && !snapshot.hasError && rows.isEmpty) {
        return const SizedBox.shrink();
      }

      final Widget body;
      if (!loaded) {
        body = _catalogLoader;
      } else if (snapshot.hasError) {
        body = _CatalogMessage(
          text: 'Unable to load ${title.toLowerCase()}.',
          onRetry: retry,
        );
      } else if (rows.isEmpty) {
        body = _CatalogMessage(text: empty);
      } else {
        body = content(rows);
      }
      return Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HomeSectionHeader(title: title, onSeeAll: onAll),
            const SizedBox(height: 12),
            body,
          ],
        ),
      );
    },
  );

  static const _catalogLoader = Padding(
    padding: EdgeInsets.symmetric(vertical: 30),
    child: Center(
      child: SizedBox.square(
        dimension: 22,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: HomeAppColors.navy,
        ),
      ),
    ),
  );

  Widget _recommendedSection(Widget Function(List<ProductItem>) content) =>
      FutureBuilder<RecommendedFeed>(
        key: ValueKey(widget.viewerRef),
        future: _screen._recommended,
        builder: (context, snapshot) {
          final loaded = snapshot.connectionState == ConnectionState.done;
          final feed = snapshot.data;
          final recommended = feed == null
              ? const <ProductItem>[]
              : _eligible(feed.products);
          if (snapshot.hasError ||
              (loaded &&
                  (recommended.isEmpty ||
                      (_hasBuyerSections && feed?.personalized != true)))) {
            return const SizedBox.shrink();
          }
          final personalized = feed?.personalized == true;
          return Padding(
            key: const ValueKey('home-recommended'),
            padding: const EdgeInsets.only(top: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HomeSectionHeader(
                  title: personalized ? 'Recommended for You' : 'Popular Now',
                  onSeeAll: () => _openProductList(
                    personalized ? 'Recommended for You' : 'Popular Now',
                    recommended,
                  ),
                ),
                const SizedBox(height: 12),
                if (!loaded) _catalogLoader else content(recommended),
              ],
            ),
          );
        },
      );

  List<ProductItem> _eligible(List<ProductItem> rows) => _dedupeProducts(rows)
      .where(
        (p) =>
            p.isPurchasable &&
            (widget.viewerRef == null || p.sellerRef != widget.viewerRef),
      )
      .toList();

  List<ProductItem> _bestSellers(List<ProductItem> rows) {
    final result = _eligible(rows).where((p) => p.soldCount > 0).toList();
    result.sort((a, b) {
      final sold = b.soldCount.compareTo(a.soldCount);
      return sold == 0 ? (a.id ?? 0).compareTo(b.id ?? 0) : sold;
    });
    return result;
  }

  void _openProductList(String title, List<ProductItem> rows) {
    final viewer = widget.viewerRef;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            systemNavigationBarColor: HomeAppColors.white,
            systemNavigationBarIconBrightness: Brightness.dark,
          ),
          child: Scaffold(
            backgroundColor: HomeAppColors.appBackground,
            appBar: AppBar(
              backgroundColor: HomeAppColors.white,
              foregroundColor: HomeAppColors.navy,
              surfaceTintColor: Colors.transparent,
              scrolledUnderElevation: 0,
              title: Text(title),
              titleTextStyle: AppTypography.screenHeader.copyWith(
                color: HomeAppColors.navy,
              ),
            ),
            body: SafeArea(
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: rows.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) => ProductCard(
                  product: rows[index],
                  viewerRef: viewer,
                  compact: true,
                  onOpen: () => openMarketplaceProduct(context, rows[index]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buyerSection(
    String title,
    Future<List<ProductItem>> future,
    List<ProductItem> Function(List<ProductItem>) select,
    Widget Function(List<ProductItem>) content,
  ) => FutureBuilder<List<ProductItem>>(
    key: ValueKey('$title:${widget.viewerRef}'),
    future: future,
    builder: (context, snapshot) {
      if (!snapshot.hasData || snapshot.hasError) {
        return const SizedBox.shrink();
      }
      final rows = select(snapshot.data!);
      if (rows.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HomeSectionHeader(
              title: title,
              onSeeAll: () => _openProductList(title, rows),
            ),
            const SizedBox(height: 12),
            content(rows),
          ],
        ),
      );
    },
  );

  Widget _buildView(BuildContext context) {
    final scaled = MediaQuery.textScalerOf(context);
    final scale = (scaled.scale(14) / 14).clamp(1.0, 1.5);

    // Only six preview cards: intrinsic cross-axis sizing avoids guessed heights
    // that clip wrapped text. Width stays bounded instead of filling tablets.
    Widget strip(String name, double width, List<Widget> cards) =>
        LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            key: PageStorageKey('home-preview-$name'),
            scrollDirection: Axis.horizontal,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < cards.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    SizedBox(
                      width: (width * scale).clamp(1, constraints.maxWidth),
                      child: cards[i],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );

    // All Home product previews use the same card size, even for one result.
    Widget productStrip(String name, List<ProductItem> rows) => strip(
      name,
      176,
      [for (final row in rows.take(6)) widget.productBuilder(row)],
    );

    return RefreshIndicator(
      key: widget.refreshKey,
      color: RefreshIndicatorColors.foreground,
      backgroundColor: RefreshIndicatorColors.background,
      notificationPredicate: (n) =>
          n.metrics.axis == Axis.vertical && n.depth == 0,
      onRefresh: _refresh,
      child: CustomScrollView(
        key: const PageStorageKey('home-scroll'),
        controller: widget.scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          ...widget.headerSlivers,
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              116 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.showWelcomeGreeting) ...[
                    Text(
                      widget.firstName.trim().isEmpty
                          ? 'Welcome to CampusHub'
                          : 'Welcome Back, ${widget.firstName.trim()}',
                      style: InterTypography.text(
                        color: HomeAppColors.navy,
                        fontSize: 15,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (widget.sellerSections != null) ...[
                    widget.sellerSections!,
                    if (widget.showPromotionalBanners)
                      const SizedBox(height: 12),
                  ],
                  if (widget.showPromotionalBanners)
                    CampusHomeBanners(
                      active: widget.active,
                      onMarketplace: widget.onMarketplace,
                      onFacilities: widget.onFacilities,
                      onServices: widget.onServices,
                    ),
                  if (widget.loadRecommended != null)
                    _recommendedSection(
                      (rows) => productStrip('recommended', rows),
                    ),
                  if (_hasBuyerSections)
                    _buyerSection(
                      'Best Sellers',
                      _screen._products,
                      _bestSellers,
                      (rows) => productStrip('best-sellers', rows),
                    ),
                  _section<ProductItem>(
                    title: 'Marketplace',
                    hideWhenEmpty: true,
                    fallbackData: _screen._cachedProducts,
                    // Only dedupe products shown in the visible recommendation
                    // strip; Best Sellers stays independent of that feed.
                    visible: (rows) => [
                      for (final r in _dedupeProducts(rows))
                        if (r.id == null ||
                            !_screen._recommendedIds.contains(r.id))
                          r,
                    ],
                    future: _screen._products,
                    onAll: widget.onMarketplace,
                    retry: () => _screen.change(() {
                      _screen._products = _readProducts();
                    }),
                    empty: 'No marketplace products are available right now.',
                    content: (rows) => productStrip('marketplace', rows),
                  ),
                  if (_hasBuyerSections) ...[
                    _buyerSection(
                      'Recommended Bundles',
                      _screen._products,
                      (rows) =>
                          _eligible(rows).where((p) => p.isBundle).toList(),
                      (rows) => productStrip('bundles', rows),
                    ),
                  ],
                  _section<FacilityItem>(
                    title: 'Facilities',
                    hideWhenEmpty: true,
                    visible: _dedupeFacilities,
                    future: _screen._facilities,
                    onAll: widget.onFacilities,
                    retry: () => _screen.change(() {
                      _screen._facilities = _readFacilities();
                    }),
                    empty: 'No facilities are currently listed.',
                    content: (rows) => strip('facilities', 320, [
                      for (final row in rows.take(6))
                        FacilityPreviewCard(facility: row),
                    ]),
                  ),
                  _section<ServiceItem>(
                    title: 'Services',
                    hideWhenEmpty: true,
                    visible: _dedupeServices,
                    future: _screen._services,
                    onAll: widget.onServices,
                    retry: () => _screen.change(() {
                      _screen._services = _readServices();
                    }),
                    empty: 'No services are currently available.',
                    content: (rows) => strip('services', 320, [
                      for (final row in rows.take(6))
                        ServicePreviewCard(
                          service: row,
                          catalog: widget.catalog,
                        ),
                    ]),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CatalogMessage extends StatelessWidget {
  const _CatalogMessage({required this.text, this.onRetry});
  final String text;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: HomeAppColors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: HomeAppColors.cardBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text,
          style: InterTypography.text(
            color: HomeAppColors.secondaryText,
            height: 1.5,
            fontSize: 13,
            fontWeight: FontWeight.w400,
          ),
        ),
        if (onRetry != null)
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(foregroundColor: HomeAppColors.navy),
            child: Text(
              'Retry',
              style: InterTypography.text(
                fontWeight: FontWeight.w600,
                color: HomeAppColors.navy,
              ),
            ),
          ),
      ],
    ),
  );
}
