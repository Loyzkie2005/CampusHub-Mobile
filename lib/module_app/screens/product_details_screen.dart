import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_typography.dart';
import '../theme/marketplace_colors.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../models/product_customization.dart';
import '../models/product_item.dart';
import '../services/cart_service.dart';
import '../services/chat_service.dart';
import '../services/favorite_service.dart';
import '../services/product_service.dart';
import '../services/product_ownership.dart';
import '../session/session_service.dart';
import '../widgets/add_to_cart_feedback.dart';
import '../widgets/home/home_preview_cards.dart' show HomeAppColors;
import '../widgets/marketplace/marketplace_category_bar.dart'
    show MarketplaceEdgeFade;
import '../widgets/navigation/seller_drawer.dart' show SellerDestination;
import '../widgets/product_image.dart';
import 'cart_screen.dart';
import 'checkout_screen.dart';
import 'messages_screen.dart';
import 'seller_dashboard_page.dart';

class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({
    super.key,
    this.id,
    this.userId,
    this.sellerId,
    this.sellerRef,
    required this.name,
    required this.priceLabel,
    required this.imageUrl,
    this.images = const [],
    this.category = '',
    this.seller = '',
    this.sellerPhotoUrl = '',
    this.sellerContact = '',
    this.stock,
    this.description = '',
    this.expiryDate,
    this.inventoryStatus = 'in_stock',
    this.inventoryStatusLabel = 'In Stock',
    this.isPurchasable = true,
    this.soldCount = 0,
    this.rating,
    this.reviewsCount = 0,
    this.submittedAt,
    this.customization = const ProductCustomizationConfig(),
    this.approvalStatus = '',
    this.rejectionReason = '',
  });

  final int? id;
  final int? userId;
  final int? sellerId;
  final String? sellerRef;
  final String name;
  final String priceLabel;
  final String imageUrl;
  final List<String> images;
  final String category;
  final String seller;
  final String sellerPhotoUrl;
  final String sellerContact;
  final int? stock;
  final String description;
  final DateTime? expiryDate;
  final String inventoryStatus;
  final String inventoryStatusLabel;
  final bool isPurchasable;
  final int soldCount;
  final double? rating;
  final int reviewsCount;
  final DateTime? submittedAt;
  final ProductCustomizationConfig customization;
  final String approvalStatus, rejectionReason;

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  int? _viewerId;
  int _ownershipVersion = 0;
  bool? _ownsProduct;
  bool get _canInteract => _ownsProduct == false && (widget.id ?? 0) > 0;

  Future<void> _resolveOwnership() async {
    final version = ++_ownershipVersion;
    final viewer = await authenticatedProductViewer();
    if (!mounted || version != _ownershipVersion) return;
    setState(() {
      _viewerId = viewer;
      _ownsProduct = ownsProduct(
        viewer,
        sellerRef: widget.sellerRef,
        sellerId: widget.sellerId,
      );
    });
    unawaited(_loadRelatedProducts());
  }

  @override
  void didUpdateWidget(covariant ProductDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id ||
        oldWidget.sellerRef != widget.sellerRef ||
        oldWidget.sellerId != widget.sellerId) {
      _ownsProduct = null;
      unawaited(_resolveOwnership());
    }
  }

  bool get _isFavorite => FavoriteService.instance.isFavorite(_favoriteKey);

  String get _favoriteKey =>
      favoriteKeyForProduct(id: widget.id, name: widget.name);

  List<ProductItem> _relatedProducts = const [];
  Timer? _sellerPresenceTimer;
  bool _sellerOnline = false;
  int _selectedImageIndex = 0;
  final PageController _imagePageController = PageController();
  final GlobalKey _reviewsKey = GlobalKey();
  bool _isAddingToCart = false;
  bool _addedToCart = false;
  final Map<String, Set<String>> _selectedOptions = {};

  List<String> get _galleryImages {
    final images = <String>[];

    void addImage(String image) {
      final value = image.trim();
      if (value.isNotEmpty && !images.contains(value) && images.length < 6) {
        images.add(value);
      }
    }

    addImage(widget.imageUrl);
    for (final image in widget.images) {
      addImage(image);
    }
    for (final group in widget.customization.groups) {
      for (final option in group.options) {
        addImage(option.imageUrl);
      }
    }
    return images;
  }

  void _selectImage(int index) {
    if (index < 0 || index >= _galleryImages.length) return;
    if (index != _selectedImageIndex) {
      setState(() => _selectedImageIndex = index);
    }
    if (_imagePageController.hasClients) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _imagePageController.jumpToPage(index);
        return;
      }
      unawaited(
        _imagePageController.animateToPage(
          index,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        ),
      );
    }
  }

  void _onImagePageChanged(int index) {
    if (index == _selectedImageIndex) return;
    setState(() => _selectedImageIndex = index);
  }

  @override
  void initState() {
    super.initState();
    unawaited(_resolveOwnership());
    FavoriteService.instance.load();
    unawaited(_refreshSellerPresence());
    _sellerPresenceTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => unawaited(_refreshSellerPresence()),
    );
  }

  @override
  void dispose() {
    _sellerPresenceTimer?.cancel();
    _imagePageController.dispose();
    super.dispose();
  }

  Future<void> _refreshSellerPresence() async {
    final actor =
        widget.sellerRef ??
        (widget.sellerId == null ? null : 'admin:${widget.sellerId}');
    if (actor == null) return;

    var online = false;
    try {
      final ready = await ChatService.instance.initialize();
      if (ready) {
        online = await ChatService.instance.isActorOnline(actor);
      }
    } catch (_) {
      online = false;
    }

    if (!mounted || online == _sellerOnline) return;
    setState(() => _sellerOnline = online);
  }

  Future<void> _loadRelatedProducts() async {
    final rows = await ProductService.fetchRecommended(
      userId: _viewerId,
      seedProductId: widget.id,
      limit: 8,
    );
    if (!mounted) return;
    // Leave out the product being viewed and the viewer's own listings.
    final items = rows
        .map((row) => ProductItem.fromJson(row))
        .where((p) => p.id == null || p.id != widget.id)
        .where(
          (p) =>
              ownsProduct(
                _viewerId,
                sellerRef: p.sellerRef,
                sellerId: p.sellerId,
              ) !=
              true,
        )
        .toList();
    setState(() => _relatedProducts = items);
  }

  Future<void> _openRelatedProduct(ProductItem product) async {
    if (product.id != null && _viewerId != null) {
      unawaited(
        ProductService.trackInteraction(
          userId: _viewerId!,
          productId: product.id!,
          interactionType: 'view',
        ),
      );
    }
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ProductDetailsScreen(
          id: product.id,
          userId: _viewerId,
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
        ),
      ),
    );
  }

  Future<void> _toggleFavorite() async {
    if (!_canInteract) return;
    try {
      if (!_isFavorite) {
        await ProductService.ensureBuyerIntent(widget.id, 'favorite');
      }
      if (mounted && _canInteract) {
        await FavoriteService.instance.toggle(_favoriteKey);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  List<SelectedCustomization> get _selections => [
    if (widget.customization.hasOptions)
      for (final group in widget.customization.groups)
        for (final option in group.options)
          if (_selectedOptions[group.name]?.contains(option.name) ?? false)
            SelectedCustomization(
              group: group.name,
              option: option.name,
              extraPrice: option.extraPrice,
            ),
  ];

  double get _unitPrice =>
      _parsePriceLabel(widget.priceLabel) +
      _selections.fold<double>(
        0,
        (total, selection) => total + selection.extraPrice,
      );

  void _toggleOption(ProductCustomizationGroup group, String name) {
    setState(() {
      final selected = _selectedOptions.putIfAbsent(group.name, () => {});
      if (selected.contains(name)) {
        selected.remove(name);
      } else {
        if (!group.isMultiple) selected.clear();
        selected.add(name);
      }
    });
    final option = group.options.firstWhere((option) => option.name == name);
    if (_selectedOptions[group.name]!.contains(name) &&
        option.imageUrl.isNotEmpty) {
      _selectImage(_galleryImages.indexOf(option.imageUrl.trim()));
    }
  }

  BuySelection? _purchaseSelection() {
    if (!_canInteract || !widget.isPurchasable) return null;
    if (widget.customization.hasOptions) {
      for (final group in widget.customization.groups) {
        if (group.required && (_selectedOptions[group.name]?.isEmpty ?? true)) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Please choose ${group.name}.')),
          );
          return null;
        }
      }
    }
    final selections = _selections;
    return BuySelection(
      quantity: 1,
      selections: selections,
      summary: buildCustomizationSummary(selections),
      unitPrice: _unitPrice,
    );
  }

  void _openBuyOptions() {
    final selection = _purchaseSelection();
    if (selection != null) _openCheckout(selection);
  }

  Future<void> _addSelectionToCart(BuySelection selection) async {
    if (!_canInteract || _isAddingToCart) return;
    setState(() {
      _isAddingToCart = true;
      _addedToCart = false;
    });

    try {
      await Future.wait<void>([
        CartService.instance.addFromProduct(
          productId: widget.id,
          productName: widget.name,
          imageUrl: widget.imageUrl,
          category: widget.category,
          sellerName: widget.seller,
          sellerContact: widget.sellerContact,
          basePrice: _parsePriceLabel(widget.priceLabel),
          selection: selection,
        ),
        Future<void>.delayed(const Duration(milliseconds: 450)),
      ]);
      if (!mounted) return;
      setState(() {
        _isAddingToCart = false;
        _addedToCart = true;
      });
      AddToCartFeedback.show(context);
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      if (mounted) setState(() => _addedToCart = false);
    } catch (error) {
      if (mounted) {
        setState(() {
          _isAddingToCart = false;
          _addedToCart = false;
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  void _handleAddToCart() {
    if (!widget.isPurchasable || _isAddingToCart) return;
    final selection = _purchaseSelection();
    if (selection != null) unawaited(_addSelectionToCart(selection));
  }

  // Shared with ProductItem.basePrice so "₱50.00 – ₱80.00" reads as 50.
  double _parsePriceLabel(String label) => ProductItem.parsePriceLabel(label);

  void _openCheckout(BuySelection selection) {
    if (!_canInteract) return;
    if (widget.id != null && _viewerId != null) {
      unawaited(
        ProductService.trackInteraction(
          userId: _viewerId!,
          productId: widget.id!,
          interactionType: 'purchase',
        ),
      );
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          productId: widget.id,
          productName: widget.name,
          basePrice: _parsePriceLabel(widget.priceLabel),
          selection: selection,
          imageUrl: widget.imageUrl,
          category: widget.category,
          sellerName: widget.seller,
          sellerContact: widget.sellerContact,
        ),
      ),
    );
  }

  // Same format as the product cards: \u20b150.00 (never \u20b150).
  String _formatPriceDisplay() => ProductItem.formatPeso(_unitPrice);

  String? get _listingBadge {
    if (_ownsProduct == true || !widget.isPurchasable) return null;
    if (widget.soldCount > 0) return 'Hot';
    final submitted = widget.submittedAt?.toUtc();
    if (submitted == null) return null;
    final age = DateTime.now().toUtc().difference(submitted);
    return !age.isNegative && age < const Duration(days: 7) ? 'New' : null;
  }

  Future<void> _openSellerChat() async {
    if (!_canInteract) return;
    try {
      await ProductService.ensureBuyerIntent(widget.id, 'chat');
      final ready = await ChatService.instance.initialize();
      if (!ready) {
        throw const ChatException('Please log in again to use chat.');
      }
      if (!mounted) return;

      if (widget.sellerId == null && widget.sellerRef == null) {
        await Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const MessagesPage()));
        return;
      }

      final conversation = await ChatService.instance.createConversation(
        participantActorKey: widget.sellerRef ?? 'admin:${widget.sellerId}',
        participantDisplayName: widget.seller.isEmpty
            ? 'CampusHub Seller'
            : widget.seller,
        contextKey: widget.id == null
            ? 'product-name:${widget.name}'
            : 'product:${widget.id}',
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatConversationScreen(conversation: conversation),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  /// Owner "Edit Product". The mobile app has no product edit form yet, so this
  /// opens the existing seller workspace on My Products, where the seller
  /// manages their listings (details, inventory). Django still enforces access.
  Future<void> _openSellerProducts() async {
    final user = await SessionService.loadUser();
    if (!mounted || user == null) return;
    final navigator = Navigator.of(context);
    final detailsRoute = ModalRoute.of(context);
    await navigator.push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/seller/products'),
        builder: (_) => SellerDashboardPage(
          user: user,
          initialDestination: SellerDestination.products,
          onBackToCampusHub: () => navigator.popUntil(
            (route) => route == detailsRoute || route.isFirst,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canPurchase = widget.isPurchasable;
    final galleryImages = _galleryImages;
    final suppliedRating = widget.rating;
    final reviewRating =
        suppliedRating != null &&
            suppliedRating.isFinite &&
            suppliedRating > 0 &&
            suppliedRating <= 5 &&
            widget.reviewsCount > 0
        ? suppliedRating
        : null;
    final displayImages = galleryImages.isEmpty
        ? <String>[widget.imageUrl]
        : galleryImages;
    final selectedImageIndex = _selectedImageIndex >= displayImages.length
        ? 0
        : _selectedImageIndex;

    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: AppTypography.textTheme(Theme.of(context).textTheme),
        primaryTextTheme: AppTypography.textTheme(
          Theme.of(context).primaryTextTheme,
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: CustomScrollView(
          slivers: [
            SliverAppBar(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              expandedHeight: _ProductHeroImage.heightFor(
                MediaQuery.sizeOf(context).width,
                displayImages.length,
              ),
              pinned: true,
              leadingWidth: 64,
              leading: Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Center(
                  child: _ProductHeaderButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.chevronLeft, size: 22),
                  ),
                ),
              ),
              actions: !_canInteract
                  ? []
                  : [
                      const _ProductDetailsCartButton(),
                      const SizedBox(width: 8),
                      ListenableBuilder(
                        listenable: FavoriteService.instance,
                        builder: (context, _) => _ProductHeaderButton(
                          tooltip: _isFavorite
                              ? 'Remove from favorites'
                              : 'Add to favorites',
                          onPressed: _toggleFavorite,
                          icon: Icon(
                            _isFavorite
                                ? Icons.favorite_rounded
                                : LucideIcons.heart,
                            size: 20,
                            color: const Color(0xFF1A1851),
                          ),
                          selected: _isFavorite,
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
              // Dark status bar icons: the bar is white when collapsed, and the
              // photo starts below the status bar on a light backdrop.
              systemOverlayStyle: SystemUiOverlayStyle.dark.copyWith(
                statusBarColor: Colors.transparent,
              ),
              flexibleSpace: _ProductHeaderSpace(
                name: widget.name,
                // Back button (64) on the left; cart + favorite on the right.
                titleEndInset: _canInteract ? 128 : 16,
                images: displayImages,
                currentIndex: selectedImageIndex,
                onImageSelected: _selectImage,
                hero: _ProductHeroImage(
                  images: displayImages,
                  controller: _imagePageController,
                  onPageChanged: _onImagePageChanged,
                ),
              ),
            ),
            if (_ownsProduct == true && widget.approvalStatus.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Review status: ${widget.approvalStatus}',
                        style: AppTypography.text(
                          color: const Color(0xFF1A1851),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (widget.rejectionReason.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(widget.rejectionReason),
                      ],
                    ],
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: _ProductInfoContainer(
                ownerView: !_canInteract,
                priceText: _formatPriceDisplay(),
                name: widget.name,
                category: widget.category,
                canPurchase: canPurchase,
                inventoryStatus: widget.inventoryStatus,
                badge: _listingBadge,
                description: widget.description,
                customization: widget.customization,
                selectedOptions: _selectedOptions,
                onOptionSelected: _toggleOption,
                sellerName: widget.seller,
                sellerPhotoUrl: widget.sellerPhotoUrl,
                sellerOnline: _sellerOnline,
                onSellerTap: _openSellerChat,
                expiryDate: widget.expiryDate,
                formatExpiry: _formatExpiry,
                relatedProducts: _relatedProducts,
                viewerId: _viewerId,
                onRelatedTap: _openRelatedProduct,
                soldCount: widget.soldCount,
                rating: reviewRating,
                reviewsCount: reviewRating == null ? 0 : widget.reviewsCount,
                reviewsKey: _reviewsKey,
                onShowReviews: () {
                  final target = _reviewsKey.currentContext;
                  if (target == null) return;
                  unawaited(
                    Scrollable.ensureVisible(
                      target,
                      alignment: 0.15,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 250),
                      curve: Curves.easeOutCubic,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        // Owner: a note + Edit Product instead of cart/Buy Now. Unknown
        // ownership (not signed in yet) still shows no actions at all.
        bottomNavigationBar: _ownsProduct == true
            ? _OwnerBottomBar(onEdit: _openSellerProducts)
            : !_canInteract
            ? null
            : _ProductBottomBar(
                canPurchase: canPurchase,
                isAddingToCart: _isAddingToCart,
                addedToCart: _addedToCart,
                onChat: _openSellerChat,
                onAddToCart: _handleAddToCart,
                onBuyNow: _openBuyOptions,
              ),
      ),
    );
  }

  String _formatExpiry(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }
}

/// The photo and overlay dots collapse above the normally scrolling content.
/// Only the existing toolbar title and divider remain when fully collapsed.
class _ProductHeaderSpace extends StatelessWidget {
  const _ProductHeaderSpace({
    required this.name,
    required this.titleEndInset,
    required this.images,
    required this.currentIndex,
    required this.onImageSelected,
    required this.hero,
  });

  final String name;
  final double titleEndInset;
  final List<String> images;
  final int currentIndex;
  final ValueChanged<int> onImageSelected;
  final Widget hero;

  @override
  Widget build(BuildContext context) {
    // Rebuilt by SliverAppBar whenever the header height changes.
    final settings = context
        .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    final range = settings == null
        ? 0.0
        : settings.maxExtent - settings.minExtent;
    // 0 = fully expanded, 1 = fully collapsed.
    final progress = settings == null || range <= 0
        ? 0.0
        : ((settings.maxExtent - settings.currentExtent) / range).clamp(
            0.0,
            1.0,
          );
    // The name and divider fade in over the last 20% of the collapse.
    final collapsedOpacity = ((progress - 0.8) / 0.2).clamp(0.0, 1.0);
    // Image dots fade out early so they never sit on the toolbar buttons.
    final dotsOpacity = (1 - progress * 2.5).clamp(0.0, 1.0);
    return Stack(
      key: const ValueKey('product-header-space'),
      fit: StackFit.expand,
      children: [
        FlexibleSpaceBar(background: hero),
        if (images.length > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _ProductImageIndicators(
              images: images,
              currentIndex: currentIndex,
              onImageSelected: onImageSelected,
              dotsOpacity: dotsOpacity,
            ),
          ),
        // Built only once it starts fading in, so the expanded page has a
        // single product-name Text (the heading).
        if (collapsedOpacity > 0)
          Positioned(
            left: 68,
            right: titleEndInset,
            top: MediaQuery.paddingOf(context).top,
            height: kToolbarHeight,
            // The full name is already announced by the page heading.
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Opacity(
                  key: const ValueKey('product-collapsed-title'),
                  opacity: collapsedOpacity,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: InterTypography.text(
                        color: HomeAppColors.navy,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 0.5,
          child: Opacity(
            key: const ValueKey('product-collapsed-divider'),
            opacity: collapsedOpacity,
            child: const ColoredBox(color: HomeAppColors.border),
          ),
        ),
      ],
    );
  }
}

/// Small dots over the photo, retaining 48dp tap targets and image semantics.
class _ProductImageIndicators extends StatelessWidget {
  const _ProductImageIndicators({
    required this.images,
    required this.currentIndex,
    required this.onImageSelected,
    required this.dotsOpacity,
  });

  final List<String> images;
  final int currentIndex;
  final ValueChanged<int> onImageSelected;
  final double dotsOpacity;

  @override
  Widget build(BuildContext context) {
    final indicatorCount = images.length;
    return IgnorePointer(
      ignoring: dotsOpacity == 0,
      child: Opacity(
        key: const ValueKey('product-image-indicators'),
        opacity: dotsOpacity,
        child: Center(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(indicatorCount, (index) {
                final isActive = index == currentIndex;
                return Semantics(
                  label: 'Product image ${index + 1} of $indicatorCount',
                  selected: isActive,
                  child: InkWell(
                    onTap: () => onImageSelected(index),
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: AnimatedContainer(
                            key: ValueKey('product-image-dot-$index'),
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 180),
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: isActive
                                  ? HomeAppColors.navy
                                  : HomeAppColors.white,
                              shape: BoxShape.circle,
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x33000000),
                                  blurRadius: 2,
                                  offset: Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

/// Swipeable photos below the status bar, without a sheet edge or overlap.
class _ProductHeroImage extends StatelessWidget {
  const _ProductHeroImage({
    required this.images,
    required this.controller,
    required this.onPageChanged,
  });

  final List<String> images;
  final PageController controller;
  final ValueChanged<int> onPageChanged;

  // Multiple photos retain room for the overlay's 48dp pagination targets.
  static double heightFor(double width, int imageCount) =>
      width.clamp(240.0, 320.0) + (imageCount > 1 ? 48 : 0);

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: ProductDetailsColors.softNavy,
    child: Padding(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      child: PageView.builder(
        controller: controller,
        itemCount: images.length,
        onPageChanged: onPageChanged,
        itemBuilder: (context, index) => Semantics(
          image: true,
          label: 'Product photo ${index + 1} of ${images.length}',
          child: ProductImage(
            imageUrl: images[index],
            backgroundColor: Colors.transparent,
            fallbackIcon: LucideIcons.image,
            fallbackColor: ProductDetailsColors.navy,
            fit: BoxFit.contain,
          ),
        ),
      ),
    ),
  );
}

/// Shared 48dp circular controls for header and image favorite action.
class _ProductHeaderButton extends StatelessWidget {
  const _ProductHeaderButton({
    required this.tooltip,
    required this.onPressed,
    required this.icon,
    this.selected = false,
  });

  final String tooltip;
  final VoidCallback onPressed;
  final Widget icon;
  final bool selected;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: icon,
      style: IconButton.styleFrom(
        foregroundColor: const Color(0xFF1A1851),
        backgroundColor: ProductDetailsColors.headerControlSurface,
        fixedSize: const Size(48, 48),
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.all(12),
        shape: const CircleBorder(),
        side: BorderSide.none,
      ),
    ),
  );
}

class _ProductDetailsCartButton extends StatelessWidget {
  const _ProductDetailsCartButton();

  @override
  Widget build(BuildContext context) {
    return _ProductHeaderButton(
      tooltip: 'Cart',
      onPressed: () {
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const CartScreen()));
      },
      icon: ListenableBuilder(
        listenable: CartService.instance,
        builder: (context, _) {
          final count = CartService.instance.itemCount;
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              const Icon(
                LucideIcons.shoppingCart,
                size: 20,
                color: Color(0xFF1A1851),
              ),
              if (count > 0)
                Positioned(
                  right: -4,
                  top: -4,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    constraints: const BoxConstraints(
                      minWidth: 14,
                      minHeight: 14,
                    ),
                    decoration: const BoxDecoration(
                      color: ProductDetailsColors.gold,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      count > 99 ? '99+' : '$count',
                      style: AppTypography.text(
                        fontSize: 8,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF1A1851),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// One continuous product surface; all choices come from Django.
class _ProductInfoContainer extends StatelessWidget {
  const _ProductInfoContainer({
    required this.ownerView,
    required this.viewerId,
    required this.priceText,
    required this.name,
    required this.category,
    required this.badge,
    required this.canPurchase,
    required this.inventoryStatus,
    required this.description,
    required this.customization,
    required this.selectedOptions,
    required this.onOptionSelected,
    required this.sellerName,
    required this.sellerPhotoUrl,
    required this.sellerOnline,
    required this.onSellerTap,
    required this.expiryDate,
    required this.formatExpiry,
    required this.relatedProducts,
    required this.onRelatedTap,
    required this.soldCount,
    required this.rating,
    required this.reviewsCount,
    required this.reviewsKey,
    required this.onShowReviews,
  });

  final bool ownerView, canPurchase, sellerOnline;
  final int? viewerId;
  final String? badge;
  final String priceText, name, inventoryStatus, description, sellerName;
  final String category;
  final String sellerPhotoUrl;
  final ProductCustomizationConfig customization;
  final Map<String, Set<String>> selectedOptions;
  final void Function(ProductCustomizationGroup, String) onOptionSelected;
  final VoidCallback onSellerTap;
  final DateTime? expiryDate;
  final String Function(DateTime) formatExpiry;
  final List<ProductItem> relatedProducts;
  final ValueChanged<ProductItem> onRelatedTap;
  final int soldCount;
  final double? rating;
  final int reviewsCount;
  final GlobalKey reviewsKey;
  final VoidCallback onShowReviews;

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF1A1851);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 660),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                key: const ValueKey('product-overview'),
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ProductHeading(
                      name: name,
                      priceText: priceText,
                      badge: badge,
                    ),
                    if (category.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        category.trim(),
                        style: AppTypography.text(
                          color: HomeAppColors.ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    ...[
                      const SizedBox(height: 2),
                      _ProductReviewSummary(
                        rating: rating,
                        reviewsCount: reviewsCount,
                        onTap: onShowReviews,
                      ),
                    ],
                    if (soldCount > 0) ...[
                      const SizedBox(height: 2),
                      Text(
                        '$soldCount sold',
                        style: AppTypography.text(
                          color: HomeAppColors.ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (customization.hasOptions) ...[
                const SizedBox(height: 24),
                _ProductVariantChoices(
                  key: const ValueKey('product-variant-choices'),
                  groups: customization.groups,
                  selectedOptions: selectedOptions,
                  onSelected: onOptionSelected,
                ),
              ],
              const SizedBox(height: 24),
              _ProductDescription(description: description),
              const SizedBox(height: 24),
              _SellerIdentity(
                key: const ValueKey('product-seller-section'),
                name: sellerName,
                photoUrl: sellerPhotoUrl,
                online: sellerOnline,
                onTap: ownerView ? null : onSellerTap,
              ),
              if (!ownerView && !canPurchase) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: ProductDetailsColors.softGold,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: ProductDetailsColors.gold.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(LucideIcons.info, color: navy, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          inventoryStatus == 'expired'
                              ? 'This product has expired and is unavailable.'
                              : 'This product is out of stock.',
                          style: AppTypography.text(color: navy, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (expiryDate != null) ...[
                const SizedBox(height: 10),
                _DetailLine(
                  label: 'Expiry Date',
                  value: formatExpiry(expiryDate!),
                  valueColor: navy,
                ),
              ],
              ...[
                const SizedBox(height: 24),
                _ProductReviewsSection(
                  key: reviewsKey,
                  rating: rating,
                  reviewsCount: reviewsCount,
                ),
                const SizedBox(height: 24),
                _YouMayAlsoLikeSection(
                  products: relatedProducts,
                  onTap: onRelatedTap,
                  viewerId: viewerId,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Match the reference's title/price row, stacking only when it cannot fit.
class _ProductHeading extends StatelessWidget {
  const _ProductHeading({
    required this.name,
    required this.priceText,
    this.badge,
  });

  final String name, priceText;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final nameLabel = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (badge != null) ...[
          Container(
            key: const ValueKey('product-listing-badge'),
            margin: const EdgeInsets.only(top: 2),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: ProductDetailsColors.softGold,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              badge!,
              style: AppTypography.text(
                color: ProductDetailsColors.navy,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            name,
            key: const ValueKey('product-heading-name'),
            style: AppTypography.text(
              color: ProductDetailsColors.navy,
              fontSize: 20,
              fontWeight: FontWeight.w600,
              height: 1.35,
              letterSpacing: -0.3,
            ),
          ),
        ),
      ],
    );
    final priceStyle = AppTypography.text(
      color: ProductDetailsColors.navy,
      fontSize: 20,
      fontWeight: FontWeight.w700,
      height: 1.35,
    );
    final priceSpan = TextSpan(
      style: priceStyle,
      children: [
        TextSpan(
          text: priceText.startsWith('\u20b1') ? '\u20b1' : '',
          style: const TextStyle(
            fontFamily: AppTypography.family,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        TextSpan(
          text: priceText.startsWith('\u20b1')
              ? priceText.substring(1)
              : priceText,
        ),
      ],
    );
    final priceLabel = Text.rich(
      priceSpan,
      key: const ValueKey('product-selected-price'),
      semanticsLabel: priceText,
      style: priceStyle,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final measurement = TextPainter(
          text: priceSpan,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final priceWidth = measurement.width;
        measurement.dispose();
        final stack =
            MediaQuery.textScalerOf(context).scale(20) > 28 ||
            priceWidth > constraints.maxWidth * .38 ||
            constraints.maxWidth < 260;
        return stack
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [nameLabel, const SizedBox(height: 8), priceLabel],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: nameLabel),
                  const SizedBox(width: 16),
                  priceLabel,
                ],
              );
      },
    );
  }
}

class _ProductDescription extends StatelessWidget {
  const _ProductDescription({required this.description});
  final String description;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Description',
        style: AppTypography.text(
          color: const Color(0xFF1A1851),
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.1,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        description.isEmpty ? 'No description provided.' : description,
        key: const ValueKey('product-description-text'),
        style: AppTypography.text(
          color: HomeAppColors.ink,
          fontSize: 14,
          fontWeight: FontWeight.w400,
          height: 1.5,
        ),
      ),
    ],
  );
}

/// Uses the saved names/options only. Color groups render circular color
/// swatches; non-color groups render compact text chips.
class _ProductVariantChoices extends StatelessWidget {
  const _ProductVariantChoices({
    super.key,
    required this.groups,
    required this.selectedOptions,
    required this.onSelected,
  });

  final List<ProductCustomizationGroup> groups;
  final Map<String, Set<String>> selectedOptions;
  final void Function(ProductCustomizationGroup, String) onSelected;

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF1A1851);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Phone references use a full-width row for each saved option group.
        final sideBySide =
            groups.length == 2 &&
            constraints.maxWidth >= 600 &&
            MediaQuery.textScalerOf(context).scale(13) <= 18;
        final groupWidth = sideBySide
            ? (constraints.maxWidth - 16) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: 16,
          runSpacing: 12,
          children: [
            for (var i = 0; i < groups.length; i++)
              SizedBox(
                key: ValueKey('variant-group-${groups[i].name}'),
                width: groupWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isColor(groups[i]) ? 'Colors' : groups[i].name,
                      style: AppTypography.text(
                        color: navy,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final option in groups[i].options)
                          if (_isColor(groups[i]))
                            _ColorVariantChoice(
                              group: groups[i],
                              option: option,
                              selected:
                                  selectedOptions[groups[i].name]?.contains(
                                    option.name,
                                  ) ??
                                  false,
                              onTap: () => onSelected(groups[i], option.name),
                            )
                          else
                            ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: groupWidth),
                              child: FilterChip(
                                key: ValueKey(
                                  'variant-${groups[i].name}-${option.name}',
                                ),
                                label: Text(option.name),
                                selected:
                                    selectedOptions[groups[i].name]?.contains(
                                      option.name,
                                    ) ??
                                    false,
                                showCheckmark: false,
                                checkmarkColor: navy,
                                onSelected: (_) =>
                                    onSelected(groups[i], option.name),
                                selectedColor: navy,
                                backgroundColor: ProductDetailsColors.surface,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.padded,
                                visualDensity: VisualDensity.standard,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                labelStyle: AppTypography.text(
                                  color:
                                      (selectedOptions[groups[i].name]
                                              ?.contains(option.name) ??
                                          false)
                                      ? Colors.white
                                      : navy,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                                shape: const StadiumBorder(),
                                side: BorderSide(
                                  color:
                                      (selectedOptions[groups[i].name]
                                              ?.contains(option.name) ??
                                          false)
                                      ? navy
                                      : const Color(0xFFE8EAF0),
                                  width: 1.2,
                                ),
                              ),
                            ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  bool _isColor(ProductCustomizationGroup group) {
    final name = group.name.trim().toLowerCase().replaceAll(
      RegExp(r'[_/\-]+'),
      ' ',
    );
    // Respect clearly non-color group labels even if an option is a color word.
    if (RegExp(
      r'\b(sizes?|sukat|flavou?rs?|prints?|portions?|servings?)\b',
    ).hasMatch(name)) {
      return false;
    }
    if (RegExp(r'\b(colou?rs?|kulay|shades?)\b').hasMatch(name)) return true;
    // A generic web group can still contain a set of saved colors.
    return group.options.isNotEmpty &&
        group.options.every(
          (option) => _ColorVariantChoice.hasKnownColor(option.name),
        );
  }
}

class _ColorVariantChoice extends StatelessWidget {
  const _ColorVariantChoice({
    required this.group,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final ProductCustomizationGroup group;
  final ProductCustomizationOption option;
  final bool selected;
  final VoidCallback onTap;

  static const _namedColors = <String, Color>{
    'navy': Color(0xFF1A1851),
    'navy blue': Color(0xFF1A1851),
    'white': Color(0xFFFFFFFF),
    'off white': Color(0xFFFAF9F6),
    'cream': Color(0xFFF5E6C8),
    'ivory': Color(0xFFFFFBEB),
    'beige': Color(0xFFE8DCC4),
    'tan': Color(0xFFD2B48C),
    'khaki': Color(0xFFC3B091),
    'black': Color(0xFF171717),
    'charcoal': Color(0xFF374151),
    'gold': Color(0xFFFCB315),
    'mustard': Color(0xFFEAB308),
    'yellow': Color(0xFFFFD600),
    'blue': Color(0xFF2563EB),
    'light blue': Color(0xFF60A5FA),
    'sky blue': Color(0xFF38BDF8),
    'royal blue': Color(0xFF1D4ED8),
    'red': Color(0xFFDC2626),
    'maroon': Color(0xFF7F1D1D),
    'burgundy': Color(0xFF881337),
    'wine': Color(0xFF722F37),
    'crimson': Color(0xFFB91C1C),
    'green': Color(0xFF16803C),
    'dark green': Color(0xFF14532D),
    'forest green': Color(0xFF166534),
    'light green': Color(0xFF4ADE80),
    'mint': Color(0xFF6EE7B7),
    'olive': Color(0xFF65A30D),
    'matcha': Color(0xFF74A12E),
    'teal': Color(0xFF0D9488),
    'turquoise': Color(0xFF06B6D4),
    'cyan': Color(0xFF06B6D4),
    'gray': Color(0xFF737373),
    'grey': Color(0xFF737373),
    'silver': Color(0xFFC0C0C0),
    'brown': Color(0xFF795548),
    'coffee': Color(0xFF6F4E37),
    'chocolate': Color(0xFF5D4037),
    'mocha': Color(0xFF6D4C41),
    'caramel': Color(0xFFC68E17),
    'orange': Color(0xFFEA580C),
    'coral': Color(0xFFF97316),
    'peach': Color(0xFFFDBA74),
    'pink': Color(0xFFEC4899),
    'rose': Color(0xFFF43F5E),
    'purple': Color(0xFF7E22CE),
    'violet': Color(0xFF8B5CF6),
    'lavender': Color(0xFFC4B5FD),
    'magenta': Color(0xFFD946EF),
  };

  static String _normalize(String raw) => raw
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[_/\-]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ');

  static Color? _lookupColor(String raw) {
    final normalized = _normalize(raw);
    if (_namedColors.containsKey(normalized)) {
      return _namedColors[normalized];
    }
    final hexMatch = RegExp(r'#([0-9a-fA-F]{6})\b').firstMatch(raw);
    if (hexMatch != null) {
      return Color(0xFF000000 | int.parse(hexMatch.group(1)!, radix: 16));
    }
    for (final word in normalized.split(' ')) {
      if (_namedColors.containsKey(word)) {
        return _namedColors[word];
      }
    }
    return null;
  }

  static bool hasKnownColor(String raw) => _lookupColor(raw) != null;

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF1A1851);
    final knownColor = _lookupColor(option.name);
    final color = knownColor ?? const Color(0xFF94A3B8);
    final hasPhoto = knownColor == null && option.imageUrl.isNotEmpty;
    final light = color.computeLuminance() > 0.4;
    return Semantics(
      key: ValueKey('variant-${group.name}-${option.name}'),
      button: true,
      selected: selected,
      label: '${group.name}: ${option.name}',
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: option.name,
        child: InkResponse(
          onTap: onTap,
          radius: 20,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 34,
                height: 34,
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? navy : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: Container(
                  key: ValueKey('color-swatch-${group.name}-${option.name}'),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    border: Border.all(color: const Color(0xFFE8EAF0)),
                  ),
                  child: hasPhoto
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            ProductImage(
                              imageUrl: option.imageUrl,
                              fallbackSize: 14,
                            ),
                            if (selected)
                              const Center(
                                child: Icon(
                                  LucideIcons.check,
                                  color: Colors.white,
                                  size: 14,
                                  shadows: [Shadow(blurRadius: 4)],
                                ),
                              ),
                          ],
                        )
                      : Center(
                          child: selected
                              ? Icon(
                                  LucideIcons.check,
                                  color: light ? navy : Colors.white,
                                  size: 14,
                                )
                              : null,
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(top: 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFE8EAF0))),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: AppTypography.text(
                color: HomeAppColors.ink,
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTypography.text(
                color: valueColor,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact seller identity below Description, using the actual saved profile.
class _SellerIdentity extends StatelessWidget {
  const _SellerIdentity({
    super.key,
    required this.name,
    required this.photoUrl,
    required this.online,
    this.onTap,
  });
  final String name;
  final String photoUrl;
  final bool online;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Semantics(
            image: true,
            label: photoUrl.trim().isEmpty
                ? 'Seller profile placeholder'
                : 'Seller profile photo',
            child: ExcludeSemantics(
              child: Container(
                padding: const EdgeInsets.all(1),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFE8EAF0)),
                ),
                child: ClipOval(
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: ProductImage(
                      key: const ValueKey('product-seller-photo'),
                      imageUrl: photoUrl,
                      fallbackIcon: LucideIcons.user,
                      fallbackSize: 18,
                      fallbackColor: const Color(0xFF1A1851),
                      backgroundColor: Colors.white,
                    ),
                  ),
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
                  name.trim().isEmpty ? 'Seller unavailable' : name.trim(),
                  key: const ValueKey('product-heading-seller'),
                  style: AppTypography.text(
                    color: const Color(0xFF1A1851),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Tooltip(
                  message: online ? 'Seller online' : 'Seller offline',
                  child: Row(
                    children: [
                      Container(
                        key: const ValueKey('product-seller-status-dot'),
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: online
                              ? ProductDetailsColors.gold
                              : const Color(0xFF667085),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          online ? 'Online' : 'Offline',
                          key: const ValueKey('product-seller-status'),
                          style: AppTypography.text(
                            color: HomeAppColors.ink,
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (onTap != null)
            const Icon(
              LucideIcons.chevronRight,
              size: 18,
              color: Color(0xFF667085),
            ),
        ],
      ),
    ),
  );
}

class _ProductBottomBar extends StatelessWidget {
  const _ProductBottomBar({
    required this.canPurchase,
    required this.isAddingToCart,
    required this.addedToCart,
    required this.onChat,
    required this.onAddToCart,
    required this.onBuyNow,
  });

  final bool canPurchase, isAddingToCart, addedToCart;
  final VoidCallback onChat, onAddToCart, onBuyNow;

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF1A1851);
    const shape = StadiumBorder();
    final textStyle = AppTypography.text(
      fontSize: 14,
      fontWeight: FontWeight.w600,
    );
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
    final chat = _BottomIconTextAction(
      key: const ValueKey('product-bottom-chat-button'),
      icon: LucideIcons.messageSquare,
      label: 'Chat',
      tooltip: 'Chat',
      maxWidth: largeText ? double.infinity : 64,
      onPressed: onChat,
    );
    final divider = Container(
      key: const ValueKey('product-bottom-chat-divider'),
      width: 1,
      height: 32,
      color: ProductDetailsColors.outline,
    );
    final cart = _BottomIconTextAction(
      key: const ValueKey('product-bottom-add-to-cart-button'),
      icon: addedToCart ? Icons.check_circle_rounded : LucideIcons.shoppingCart,
      label: addedToCart ? 'Added' : 'Add to Cart',
      tooltip: 'Add to Cart',
      loading: isAddingToCart,
      maxWidth: largeText ? double.infinity : 88,
      onPressed: canPurchase && !isAddingToCart ? onAddToCart : null,
    );
    final buy = ElevatedButton(
      onPressed: canPurchase && !isAddingToCart ? onBuyNow : null,
      style: ElevatedButton.styleFrom(
        backgroundColor: ProductDetailsColors.gold,
        foregroundColor: navy,
        disabledBackgroundColor: ProductDetailsColors.softNavy,
        disabledForegroundColor: ProductDetailsColors.muted,
        elevation: 0,
        minimumSize: const Size(0, 52),
        shape: shape,
        textStyle: textStyle,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
      child: const Text('Buy Now', textAlign: TextAlign.center),
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: largeText
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: chat),
                          const SizedBox(width: 8),
                          divider,
                          const SizedBox(width: 8),
                          Expanded(child: cart),
                        ],
                      ),
                      const SizedBox(height: 8),
                      buy,
                    ],
                  )
                : Row(
                    children: [
                      chat,
                      const SizedBox(width: 8),
                      divider,
                      const SizedBox(width: 8),
                      cart,
                      const SizedBox(width: 12),
                      Expanded(child: buy),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Owner view of the bottom bar: buyers' cart and Buy Now are replaced by a
/// short note and the Edit Product action.
class _OwnerBottomBar extends StatelessWidget {
  const _OwnerBottomBar({required this.onEdit});

  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
    final note = Row(
      key: const ValueKey('product-owner-note'),
      children: [
        const Icon(LucideIcons.info, size: 18, color: HomeAppColors.navy),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            'This is your product',
            style: InterTypography.text(
              color: HomeAppColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
    final edit = ElevatedButton.icon(
      key: const ValueKey('product-owner-edit-button'),
      onPressed: onEdit,
      icon: const Icon(LucideIcons.edit3, size: 18),
      label: const Text('Edit Product'),
      style: ElevatedButton.styleFrom(
        backgroundColor: HomeAppColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(0, 52),
        shape: const StadiumBorder(),
        textStyle: InterTypography.text(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: largeText
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [note, const SizedBox(height: 8), edit],
                  )
                : Row(
                    children: [
                      Expanded(child: note),
                      const SizedBox(width: 12),
                      edit,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _BottomIconTextAction extends StatelessWidget {
  const _BottomIconTextAction({
    super.key,
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.maxWidth,
    required this.onPressed,
    this.loading = false,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final double maxWidth;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF1A1851);
    const disabledColor = Color(0xFF98A2B3);
    final fgColor = onPressed != null || loading ? navy : disabledColor;
    return Tooltip(
      message: tooltip,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: 48,
          maxWidth: maxWidth,
          minHeight: 48,
        ),
        child: TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: navy,
            disabledForegroundColor: disabledColor,
            minimumSize: const Size(48, 48),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (loading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: navy),
                )
              else
                Icon(icon, size: 18, color: fgColor),
              const SizedBox(height: 3),
              Text(
                label,
                textAlign: TextAlign.center,
                style: AppTypography.text(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: fgColor,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The whole row is one accessible target, not five separate rating inputs.
class _ProductReviewSummary extends StatelessWidget {
  const _ProductReviewSummary({
    required this.rating,
    required this.reviewsCount,
    required this.onTap,
  });

  final double? rating;
  final int reviewsCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = rating == null
        ? 'No reviews yet'
        : '${rating!.toStringAsFixed(1)} ($reviewsCount)';
    return Semantics(
      key: const ValueKey('product-review-summary'),
      button: true,
      onTap: onTap,
      label: rating == null
          ? 'View product reviews. No reviews yet.'
          : 'View product reviews. ${rating!.toStringAsFixed(1)} out of 5 stars from $reviewsCount ${reviewsCount == 1 ? 'review' : 'reviews'}.',
      child: ExcludeSemantics(
        child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            foregroundColor: ProductDetailsColors.navy,
            overlayColor: ProductDetailsColors.navy,
            minimumSize: const Size(48, 48),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: const EdgeInsets.symmetric(vertical: 2),
            alignment: Alignment.centerLeft,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: ExcludeSemantics(
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.start,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  _ProductRatingStars(
                    key: const ValueKey('product-summary-stars'),
                    rating: rating,
                  ),
                  Text(
                    label,
                    key: const ValueKey('product-rating-value'),
                    style: AppTypography.text(
                      color: HomeAppColors.ink,
                      fontSize: 12,
                      fontWeight: rating == null
                          ? FontWeight.w400
                          : FontWeight.w600,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fractional fills keep an actual 4.8 distinguishable from a perfect five.
class _ProductRatingStars extends StatelessWidget {
  const _ProductRatingStars({super.key, required this.rating});
  final double? rating;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: List.generate(5, (index) {
      final fill = ((rating ?? 0) - index).clamp(0.0, 1.0);
      return Padding(
        padding: EdgeInsets.only(right: index == 4 ? 0 : 4),
        child: SizedBox(
          width: 16,
          height: 16,
          child: Stack(
            children: [
              Icon(
                Icons.star_border_rounded,
                size: 16,
                color: rating == null
                    ? ProductDetailsColors.muted
                    : ProductDetailsColors.gold,
              ),
              if (fill > 0)
                ClipRect(
                  child: Align(
                    key: ValueKey('rating-star-fill-$index'),
                    alignment: Alignment.centerLeft,
                    widthFactor: fill,
                    child: const Icon(
                      Icons.star_rounded,
                      size: 16,
                      color: ProductDetailsColors.gold,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }),
  );
}

class _ProductReviewsSection extends StatelessWidget {
  const _ProductReviewsSection({
    super.key,
    required this.rating,
    required this.reviewsCount,
  });

  final double? rating;
  final int reviewsCount;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ratings & Reviews',
          key: const ValueKey('product-reviews-heading'),
          style: AppTypography.text(
            fontWeight: FontWeight.w600,
            fontSize: 16,
            color: const Color(0xFF1A1851),
            letterSpacing: -0.1,
          ),
        ),
        const SizedBox(height: 8),
        if (rating != null) ...[
          Semantics(
            label:
                '${rating!.toStringAsFixed(1)} out of 5 stars from $reviewsCount ${reviewsCount == 1 ? 'review' : 'reviews'}',
            child: ExcludeSemantics(
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _ProductRatingStars(rating: rating),
                  Text(
                    '${rating!.toStringAsFixed(1)} / 5 ($reviewsCount ${reviewsCount == 1 ? 'review' : 'reviews'})',
                    style: AppTypography.text(
                      fontSize: 13,
                      color: const Color(0xFF1A1851),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
        ],
        Text(
          rating == null
              ? 'No reviews yet'
              : 'Individual reviews are not available yet.',
          key: const ValueKey('product-review-details-state'),
          style: AppTypography.text(
            fontSize: 13,
            height: 1.5,
            color: HomeAppColors.ink,
          ),
        ),
      ],
    ),
  );
}

class _YouMayAlsoLikeSection extends StatelessWidget {
  const _YouMayAlsoLikeSection({
    required this.products,
    required this.onTap,
    required this.viewerId,
  });

  final List<ProductItem> products;
  final ValueChanged<ProductItem> onTap;
  final int? viewerId;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'You May Also Like',
          style: AppTypography.text(
            fontWeight: FontWeight.w600,
            fontSize: 16,
            color: const Color(0xFF1A1851),
            letterSpacing: -0.1,
          ),
        ),
        const SizedBox(height: 10),
        if (products.isEmpty)
          Text(
            'No suggestions yet',
            style: AppTypography.text(
              fontSize: 13,
              height: 1.5,
              color: HomeAppColors.ink,
            ),
          )
        else
          SizedBox(
            height:
                164 +
                MediaQuery.textScalerOf(context).scale(12) * 2.5 +
                MediaQuery.textScalerOf(context).scale(13) * 1.5,
            width: double.infinity,
            // Same 24px right-edge fade as the Marketplace chip row; the end
            // padding lets the last card scroll clear of the fade.
            child: MarketplaceEdgeFade(
              key: const ValueKey('product-related-fade'),
              showStart: false,
              child: ListView.separated(
                padding: const EdgeInsets.only(right: 24),
                scrollDirection: Axis.horizontal,
                itemCount: products.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final product = products[index];
                  return _RelatedProductCard(
                    product: product,
                    onTap: () => onTap(product),
                    viewerId: viewerId,
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _RelatedProductCard extends StatelessWidget {
  const _RelatedProductCard({
    required this.product,
    required this.onTap,
    required this.viewerId,
  });

  final ProductItem product;
  final VoidCallback onTap;
  final int? viewerId;

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF1A1851);
    final favKey = favoriteKeyForProduct(id: product.id, name: product.name);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 140,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: MarketplaceColors.cardSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE8EAF0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ProductImage(
                      imageUrl: product.imageUrl,
                      backgroundColor: MarketplaceColors.imageSurface,
                      fit: BoxFit.cover,
                    ),
                    if (ownsProduct(
                          viewerId,
                          sellerRef: product.sellerRef,
                          sellerId: product.sellerId,
                        ) ==
                        false)
                      Positioned(
                        right: 6,
                        top: 6,
                        child: ListenableBuilder(
                          listenable: FavoriteService.instance,
                          builder: (context, _) {
                            final isFav = FavoriteService.instance.isFavorite(
                              favKey,
                            );
                            return _ProductHeaderButton(
                              tooltip: isFav
                                  ? 'Remove from favorites'
                                  : 'Add to favorites',
                              selected: isFav,
                              onPressed: () async {
                                try {
                                  if (!isFav) {
                                    await ProductService.ensureBuyerIntent(
                                      product.id,
                                      'favorite',
                                    );
                                  }
                                  await FavoriteService.instance.toggle(favKey);
                                } catch (error) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(error.toString())),
                                    );
                                  }
                                }
                              },
                              icon: Icon(
                                isFav
                                    ? Icons.favorite_rounded
                                    : LucideIcons.heart,
                                size: 18,
                                color: navy,
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              product.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.text(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: navy,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              product.price,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.text(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: navy,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
