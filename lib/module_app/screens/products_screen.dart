import '../theme/refresh_indicator_colors.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import '../widgets/common/cart_plus_icon.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../config/api_config.dart';
import '../theme/marketplace_colors.dart';
import '../models/product_item.dart';
import '../controllers/cart_controller.dart';
import '../controllers/favorites_controller.dart';
import '../services/product_service.dart';
import '../services/seller_application_service.dart';
import '../controllers/session_controller.dart';
import '../widgets/cart_icon_button.dart';
import '../widgets/product_image.dart';
import '../widgets/marketplace/favorite_like_burst.dart';
import 'product_details_screen.dart';
import 'seller_add_product_page.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/products_screen_controllers.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key, this.favoritesOnly = false});
  final bool favoritesOnly;

  static const Color primaryNavy = Color(0xFF142B47);
  static const Color primaryBlue = Color(0xFF1A56DB);
  static const Color webBrandBlue = Color(0xFF0175C2);
  static const Color campusGold = Color(0xFFFCB315);
  static const Color pageBackground = Color(0xFFF8FAFD);
  static const Color borderBlue = Color(0xFFBFD7FF);
  static String get apiBaseUrl => ApiConfig.baseUrl;
  static List<String> get apiBaseUrls => ApiConfig.serverBaseUrls;

  /// Rechecks seller access before opening the existing listing workflow.
  static Future<bool?> showAddProductPage(
    BuildContext context, {
    VoidCallback? onViewProducts,
    VoidCallback? onBackHome,
  }) async {
    Map<String, dynamic> state;
    try {
      state = await const SellerApplicationService().status();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to verify seller access. Please retry.'),
          ),
        );
      }
      return null;
    }
    if (!context.mounted) return null;
    if (state['is_approved_seller'] != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Approved active seller access is required.'),
        ),
      );
      return null;
    }
    final categories = (state['categories'] as List? ?? [])
        .whereType<String>()
        .toList();
    final result = await Navigator.of(context).push<Object>(
      MaterialPageRoute(
        settings: const RouteSettings(name: '/seller/add-product'),
        builder: (_) => SellerAddProductPage(
          categories: categories,
          defaultPickupSpot: '${state['default_pickup_spot'] ?? ''}'.trim(),
        ),
      ),
    );
    if (!context.mounted) {
      return result is ProductSubmissionDestination ? true : null;
    }
    if (result == ProductSubmissionDestination.products) {
      onViewProducts?.call();
    } else if (result == ProductSubmissionDestination.home) {
      onBackHome?.call();
    }
    return result is ProductSubmissionDestination ? true : result as bool?;
  }

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen>
    with WidgetsBindingObserver {
  late final ProductsScreenController _screen = ProductsScreenController(
    () => widget,
  );

  @override
  Widget build(BuildContext context) => GetBuilder<ProductsScreenController>(
    init: _screen,
    global: false,
    autoRemove: false,
    builder: (_) => widget.favoritesOnly
        ? GetBuilder<FavoritesController>(
            init: FavoritesController.instance,
            global: false,
            autoRemove: false,
            builder: (_) => _buildView(context),
          )
        : _buildView(context),
  );

  Timer? _productPoll;

  void _openDashboard(BuildContext context) {
    if (Navigator.canPop(context)) Navigator.pop(context);
  }

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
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
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _quietRefreshProducts();
  }

  List<ProductItem> _filterProducts(List<ProductItem> products) =>
      widget.favoritesOnly
      ? products
            .where(
              (product) => FavoritesController.instance.isFavorite(
                favoriteKeyForProduct(id: product.id, name: product.name),
              ),
            )
            .toList()
      : products;

  Future<void> _refreshPage() async {
    await _fetchApprovedProducts();
  }

  Future<void> _loadCurrentUser() async {
    final user = await SessionController.instance.loadUser();
    if (!mounted) return;
    _screen.change(() => _screen._currentUserId = user?.id);
  }

  Future<void> _fetchApprovedProducts() async {
    if (!mounted) return;
    _screen.change(() {
      _screen._isLoadingProducts = true;
      _screen._productsError = null;
    });
    try {
      final products = await ProductService.fetchApproved();
      if (!mounted) return;
      await FavoritesController.instance.load();
      if (!mounted) return;
      final filtered = products;
      _screen._productSignature = ProductItem.listSignature(filtered);
      _screen.change(() => _screen._approvedProducts = filtered);
    } catch (_) {
      if (!mounted) return;
      _screen.change(
        () => _screen._productsError = ProductService.connectionMessage,
      );
    } finally {
      if (mounted) _screen.change(() => _screen._isLoadingProducts = false);
    }
  }

  Future<void> _quietRefreshProducts() async {
    if (!mounted || _screen._quietLoading || _screen._isLoadingProducts) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    _screen._quietLoading = true;
    try {
      final products = await ProductService.fetchApproved();
      if (!mounted) return;
      if (widget.favoritesOnly) await FavoritesController.instance.load();
      if (!mounted) return;
      final filtered = products;
      final signature = ProductItem.listSignature(filtered);
      if (signature == _screen._productSignature) return;
      _screen._productSignature = signature;
      _screen.change(() => _screen._approvedProducts = filtered);
    } catch (_) {
      // Offline or server busy: keep the current list.
    } finally {
      _screen._quietLoading = false;
    }
  }

  List<ProductItem> get _visibleApprovedProducts =>
      _filterProducts(_screen._approvedProducts);

  Future<void> _openProduct(ProductItem product) async {
    if (product.id != null && _screen._currentUserId != null) {
      unawaited(
        ProductService.trackInteraction(
          userId: _screen._currentUserId!,
          productId: product.id!,
          interactionType: 'view',
        ),
      );
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProductDetailsScreen(
          id: product.id,
          userId: _screen._currentUserId,
          sellerId: product.sellerId,
          sellerRef: product.sellerRef,
          name: product.name,
          priceLabel: product.price,
          imageUrl: product.imageUrl,
          images: product.images,
          category: product.category,
          seller: product.seller,
          sellerPhotoUrl: product.sellerPhotoUrl,
          sellerContact: product.sellerContact,
          sellerProgram: product.program,
          pickupSpot: product.pickupSpot,
          stock: product.stock,
          description: product.description,
          expiryDate: product.expiryDate,
          inventoryStatus: product.inventoryStatus,
          inventoryStatusLabel: product.inventoryStatusLabel,
          isPurchasable: product.isPurchasable,
          soldCount: product.soldCount,
          rating: product.rating,
          reviewsCount: product.reviewsCount,
          submittedAt: product.submittedAt,
          customization: product.customization,
          bundle: product.bundle,
        ),
      ),
    );
  }

  Widget _buildProductsSection({
    required List<ProductItem> products,
    required String emptyMessage,
  }) {
    if (_screen._isLoadingProducts) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_screen._productsError != null) {
      return _ProductsMessageCard(
        icon: Icons.cloud_off_outlined,
        title: 'Unable to load products',
        message: _screen._productsError!,
        actionLabel: 'Retry',
        onAction: _fetchApprovedProducts,
      );
    }
    if (products.isEmpty) {
      return _ProductsMessageCard(
        icon: LucideIcons.packageSearch,
        title: 'No products yet',
        message: emptyMessage,
        actionLabel: 'Refresh',
        onAction: _fetchApprovedProducts,
      );
    }
    return _ProductGrid(products: products, onProductTap: _openProduct);
  }

  Widget _buildView(BuildContext context) {
    return Scaffold(
      backgroundColor: ProductsScreen.pageBackground,
      appBar: AppBar(
        automaticallyImplyLeading: widget.favoritesOnly,
        backgroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: 56,
        titleSpacing: 16,
        title: widget.favoritesOnly
            ? const Text(
                'Favorites',
                style: TextStyle(color: ProductsScreen.primaryNavy),
              )
            : Row(
                children: [
                  Image.asset(
                    'assets/img/logo.png',
                    width: 34,
                    height: 34,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        width: 34,
                        height: 34,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFFEAF1FF),
                        ),
                        child: const Icon(
                          Icons.school_outlined,
                          color: ProductsScreen.primaryBlue,
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 10),
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                      children: [
                        TextSpan(
                          text: 'Campus',
                          style: TextStyle(color: ProductsScreen.campusGold),
                        ),
                        TextSpan(
                          text: 'Hub',
                          style: TextStyle(color: ProductsScreen.primaryNavy),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
        actions: [
          CartIconButton(
            iconColor: ProductsScreen.primaryNavy,
            badgeKey: CartController.cartIconKey,
          ),
          IconButton(
            onPressed: () {},
            icon: const Icon(
              Icons.notifications_none,
              color: ProductsScreen.primaryNavy,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: const Color(0xFFEAF1FF),
              child: Icon(
                Icons.person,
                color: ProductsScreen.primaryNavy.withValues(alpha: 0.8),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          color: RefreshIndicatorColors.foreground,
          backgroundColor: RefreshIndicatorColors.background,
          onRefresh: _refreshPage,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
            children: [
              if (!widget.favoritesOnly)
                const Text(
                  'Recently Added',
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              const SizedBox(height: 14),
              _buildProductsSection(
                products: _visibleApprovedProducts,
                emptyMessage: widget.favoritesOnly
                    ? 'No saved favorites yet.'
                    : 'The marketplace is still empty. New products will show up here.',
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: widget.favoritesOnly
          ? null
          : BottomNavigationBar(
              currentIndex: 1,
              type: BottomNavigationBarType.fixed,
              backgroundColor: Colors.white,
              selectedItemColor: ProductsScreen.primaryBlue,
              unselectedItemColor: Colors.black87,
              selectedFontSize: 11,
              unselectedFontSize: 11,
              showUnselectedLabels: true,
              onTap: (index) {
                if (index == 0) _openDashboard(context);
              },
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(LucideIcons.home),
                  activeIcon: Icon(LucideIcons.home),
                  label: 'Home',
                ),
                BottomNavigationBarItem(
                  icon: Icon(LucideIcons.shoppingBag),
                  activeIcon: Icon(LucideIcons.shoppingBag),
                  label: 'Marketplace',
                ),
                BottomNavigationBarItem(
                  icon: Icon(LucideIcons.building2),
                  label: 'Facilities',
                ),
                BottomNavigationBarItem(
                  icon: Icon(LucideIcons.user),
                  label: 'Profile',
                ),
              ],
            ),
    );
  }
}

class _ProductGrid extends StatelessWidget {
  const _ProductGrid({required this.products, required this.onProductTap});

  final List<ProductItem> products;
  final ValueChanged<ProductItem> onProductTap;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: products.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 0.68,
      ),
      itemBuilder: (context, index) {
        return _ProductCard(
          product: products[index],
          onTap: () => onProductTap(products[index]),
        );
      },
    );
  }
}

class _ProductsMessageCard extends StatelessWidget {
  const _ProductsMessageCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  static const _navy = Color(0xFF1A1851);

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

class _ProductCard extends StatefulWidget {
  const _ProductCard({required this.product, required this.onTap});

  final ProductItem product;
  final VoidCallback onTap;

  @override
  State<_ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<_ProductCard> {
  late final _ProductCardController _screen = _ProductCardController(
    () => widget,
  );

  @override
  Widget build(BuildContext context) => GetBuilder<_ProductCardController>(
    init: _screen,
    global: false,
    autoRemove: false,
    builder: (_) => _buildView(context),
  );
  @override
  void dispose() {
    _screen.onDelete();
    super.dispose();
  }

  String get _favoriteKey =>
      favoriteKeyForProduct(id: widget.product.id, name: widget.product.name);

  @override
  void initState() {
    super.initState();
    FavoritesController.instance.load();
  }

  Future<void> _toggleFavorite() =>
      FavoritesController.instance.toggle(_favoriteKey);

  Future<void> _handleQuickAdd() async {
    if (!widget.product.isPurchasable) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This product is unavailable.'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    if (_screen._adding) return;
    _screen.change(() => _screen._adding = true);
    try {
      await CartController.instance.quickAdd(
        context: context,
        product: widget.product,
      );
    } finally {
      if (mounted) _screen.change(() => _screen._adding = false);
    }
  }

  Widget _buildView(BuildContext context) {
    final product = widget.product;
    final isHot = product.soldCount > 0;
    final badgeLabel = isHot ? 'Hot' : 'New';

    return Container(
      decoration: BoxDecoration(
        color: MarketplaceColors.cardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1A1851).withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: GestureDetector(
              onTap: widget.onTap,
              behavior: HitTestBehavior.opaque,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(17),
                ),
                child: Container(
                  color: MarketplaceColors.imageSurface,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                        child: ProductImage(
                          imageUrl: product.imageUrl,
                          fallbackIcon: product.icon,
                          fit: BoxFit.contain,
                        ),
                      ),
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isHot
                                ? const Color(0xFFFCB315)
                                : const Color(0xFF1A1851),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            badgeLabel,
                            style: TextStyle(
                              color: isHot
                                  ? const Color(0xFF1A1851)
                                  : Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: GetBuilder<FavoritesController>(
                          init: FavoritesController.instance,
                          global: false,
                          autoRemove: false,
                          builder: (controller) {
                            final isFav = FavoritesController.instance
                                .isFavorite(_favoriteKey);
                            return FavoriteLikeBurst(
                              saved: isFav,
                              child: Material(
                                color: Colors.white.withValues(alpha: 0.9),
                                shape: const CircleBorder(),
                                elevation: 0.5,
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: _toggleFavorite,
                                  child: Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: Icon(
                                      isFav
                                          ? Icons.favorite
                                          : Icons.favorite_border,
                                      size: 16,
                                      color: isFav
                                          ? const Color(0xFFFCB315)
                                          : const Color(0xFF1A1851),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          GestureDetector(
            onTap: widget.onTap,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.seller.trim().isNotEmpty
                        ? product.seller.trim()
                        : 'Campus Marketplace',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF1A1851),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (product.category.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      product.category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: widget.onTap,
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.price,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF1A1851),
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (product.hasReviews) ...[
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              for (int i = 1; i <= 5; i++)
                                Icon(
                                  i <= (product.rating ?? 0).floor()
                                      ? Icons.star
                                      : (i - (product.rating ?? 0) < 1 &&
                                                (product.rating ?? 0) -
                                                        (product.rating ?? 0)
                                                            .floor() >=
                                                    0.3
                                            ? Icons.star_half
                                            : Icons.star_border),
                                  size: 12,
                                  color: const Color(0xFFFCB315),
                                ),
                              const SizedBox(width: 3),
                              Text(
                                '(${product.reviewsCount})',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF94A3B8),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Material(
                  color: const Color(0xFF1A1851),
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: _handleQuickAdd,
                    child: Padding(
                      padding: const EdgeInsets.all(7),
                      // Same 18px footprint as the icon, so nothing shifts.
                      child: _screen._adding
                          ? const SizedBox.square(
                              dimension: 18,
                              child: Padding(
                                padding: EdgeInsets.all(1),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                            )
                          : const CartPlusIcon(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
