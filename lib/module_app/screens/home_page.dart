import '../theme/refresh_indicator_colors.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import '../theme/app_typography.dart';

import '../models/facility_item.dart';
import '../models/product_item.dart';
import '../models/service_item.dart';
import '../services/facility_service.dart';
import '../services/product_service.dart';
import '../services/service_catalog.dart';
import '../widgets/home/home_preview_cards.dart';
import '../widgets/home/campus_home_banners.dart';
import 'search_page.dart';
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

  @override
  void initState() {
    super.initState();
    _load();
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
    // Dashboard loads the signed-in account after Home's first build.
    if ((oldWidget.loadRecommended == null) !=
        (widget.loadRecommended == null)) {
      _screen._recommended = _readRecommended();
    }
    if (oldWidget.active && !widget.active) {
      _hideNewProductBanner();
    } else if (!oldWidget.active && widget.active) {
      unawaited(_quietRefreshProducts());
    }
  }

  Future<RecommendedFeed>? _readRecommended() {
    final load = widget.loadRecommended;
    return load == null ? null : _observed(Future.sync(load));
  }

  Future<T> _observed<T>(Future<T> future) {
    // Sections below the viewport may attach their FutureBuilder later.
    future.ignore();
    return future;
  }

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

  Future<void> _quietRefreshProducts() async {
    if (!mounted || _screen._quietLoading || !widget.active) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    _screen._quietLoading = true;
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

  Future<List<ProductItem>> _readProducts() => _observed(
    widget.loadProducts().then((rows) {
      // A stable tie-break keeps the server's ordering when sales are equal.
      final indexed = rows.asMap().entries.toList();
      indexed.sort((a, b) {
        final sales = b.value.soldCount.compareTo(a.value.soldCount);
        return sales == 0 ? a.key.compareTo(b.key) : sales;
      });
      return indexed.map((row) => row.value).toList();
    }),
  );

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
      MaterialPageRoute(
        builder: (_) => SearchPage(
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
        future: _screen._recommended,
        builder: (context, snapshot) {
          final loaded = snapshot.connectionState == ConnectionState.done;
          final feed = snapshot.data;
          if (snapshot.hasError ||
              (loaded && (feed == null || feed.products.isEmpty))) {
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
                  title: personalized ? 'Picked for you' : 'Popular now',
                  onSeeAll: widget.onMarketplace,
                ),
                if (personalized)
                  Text(
                    'Based on your activity',
                    style: InterTypography.text(
                      fontSize: 12,
                      color: HomeAppColors.ink,
                    ),
                  ),
                const SizedBox(height: 12),
                if (!loaded) _catalogLoader else content(feed!.products),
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

    return RefreshIndicator(
      color: RefreshIndicatorColors.foreground,
      backgroundColor: RefreshIndicatorColors.background,
      onRefresh: _refresh,
      child: ListView(
        key: const PageStorageKey('home-scroll'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          32 + MediaQuery.paddingOf(context).bottom,
        ),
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
            if (widget.showPromotionalBanners) const SizedBox(height: 12),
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
              (rows) => strip('recommended', 176, [
                for (final row in rows.take(6)) widget.productBuilder(row),
              ]),
            ),
          _section<ProductItem>(
            title: 'Marketplace',
            hideWhenEmpty: true,
            fallbackData: _screen._cachedProducts,
            visible: (rows) => [
              for (final r in rows)
                if (widget.viewerRef == null || r.sellerRef != widget.viewerRef)
                  r,
            ],
            future: _screen._products,
            onAll: widget.onMarketplace,
            retry: () => _screen.change(() {
              _screen._products = _readProducts();
            }),
            empty: 'No marketplace products are available right now.',
            content: (rows) => strip('marketplace', 176, [
              for (final row in rows.take(6)) widget.productBuilder(row),
            ]),
          ),
          _section<FacilityItem>(
            title: 'Facilities',
            hideWhenEmpty: true,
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
            future: _screen._services,
            onAll: widget.onServices,
            retry: () => _screen.change(() {
              _screen._services = _readServices();
            }),
            empty: 'No services are currently available.',
            content: (rows) => strip('services', 320, [
              for (final row in rows.take(6))
                ServicePreviewCard(service: row, catalog: widget.catalog),
            ]),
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
