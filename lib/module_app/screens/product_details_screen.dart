import '../widgets/order_summary_widgets.dart' show formatCustomizationLines;
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../widgets/common/cart_plus_icon.dart';
import 'package:flutter/services.dart';
import '../theme/app_typography.dart';
import '../theme/marketplace_colors.dart' show ProductDetailsColors;
import 'package:lucide_icons/lucide_icons.dart';

import '../models/product_bundle.dart';
import '../models/product_customization.dart';
import '../models/product_item.dart';
import '../controllers/cart_controller.dart';
import '../controllers/chat_controller.dart';
import '../controllers/favorites_controller.dart';
import '../services/product_service.dart';
import '../services/product_ownership.dart';
import '../services/search_history_service.dart';
import '../controllers/session_controller.dart';
import '../widgets/add_to_cart_feedback.dart';
import '../widgets/cart_icon_button.dart' show CartBadgeBounce;
import '../widgets/home/home_preview_cards.dart' show HomeAppColors;
import '../widgets/marketplace/product_card.dart';
import '../widgets/marketplace/product_option_groups.dart';
import '../widgets/marketplace/favorite_like_burst.dart';
import '../widgets/marketplace/marketplace_category_bar.dart'
    show MarketplaceEdgeFade;
import '../widgets/navigation/seller_drawer.dart' show SellerDestination;
import '../widgets/product_image.dart';
import 'cart_screen.dart';
import 'checkout_screen.dart';
import 'messages_screen.dart';
import 'seller_dashboard_page.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/product_details_screen_controllers.dart';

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
    this.sellerProgram = '',
    this.pickupSpot = '',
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
    this.bundle,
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
  final String sellerProgram;
  final String pickupSpot;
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
  final ProductBundleInfo? bundle;
  final String approvalStatus, rejectionReason;

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  late final ProductDetailsScreenController _screen =
      ProductDetailsScreenController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<ProductDetailsScreenController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );

  bool get _canInteract =>
      _screen._ownsProduct == false && (widget.id ?? 0) > 0;

  Future<void> _resolveOwnership() async {
    final version = ++_screen._ownershipVersion;
    final viewer = await authenticatedProductViewer();
    if (!mounted || version != _screen._ownershipVersion) return;
    _screen.change(() {
      _screen._viewerId = viewer;
      _screen._ownsProduct = ownsProduct(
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
      _screen._ownsProduct = null;
      _screen._relatedProducts = [];
      _screen._relatedMode = "none";
      unawaited(_resolveOwnership());
    }
  }

  bool get _isFavorite => FavoritesController.instance.isFavorite(_favoriteKey);

  String get _favoriteKey =>
      favoriteKeyForProduct(id: widget.id, name: widget.name);

  Timer? _sellerPresenceTimer;

  final PageController _imagePageController = PageController();
  final GlobalKey _reviewsKey = GlobalKey();

  List<({ProductCustomizationGroup group, ProductCustomizationOption option})>
  get _optionPhotos => [
    for (final group in _groups)
      for (final option in group.options)
        if (option.imageUrl.trim().isNotEmpty) (group: group, option: option),
  ];

  /// One key per option group, used to scroll to a missing required choice.
  final Map<String, GlobalKey> _groupKeys = {};

  Timer? _missingTimer;
  Timer? _limitTimer;

  /// Combined carousel of main product photos and option photos (max 8).
  ({List<String> images, List<String?> labels}) get _gallery {
    final images = <String>[];
    final labels = <String?>[];

    void add(String image, [String? label]) {
      final url = image.trim();
      if (url.isNotEmpty && !images.contains(url) && images.length < 8) {
        images.add(url);
        labels.add(label);
      }
    }

    add(widget.imageUrl);
    for (final image in widget.images) {
      add(image);
    }
    for (final group in _groups) {
      for (final option in group.options) {
        add(option.imageUrl, option.name.trim());
      }
    }
    return (images: images, labels: labels);
  }

  List<String> get _galleryImages => _gallery.images;

  void _selectImage(int index) {
    if (index < 0 || index >= _galleryImages.length) return;
    if (index != _screen._selectedImageIndex) {
      _screen.change(() => _screen._selectedImageIndex = index);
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
    if (index != _screen._selectedImageIndex) {
      _screen.change(() => _screen._selectedImageIndex = index);
    }
  }

  @override
  void initState() {
    super.initState();
    final viewedId = widget.id;
    if (viewedId != null && viewedId > 0) {
      unawaited(SearchHistoryService.instance.addViewed(viewedId));
    }
    unawaited(_resolveOwnership());
    FavoritesController.instance.load();
    unawaited(_refreshSellerPresence());
    _sellerPresenceTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => unawaited(_refreshSellerPresence()),
    );
  }

  @override
  void dispose() {
    _screen.onDelete();
    _sellerPresenceTimer?.cancel();
    _missingTimer?.cancel();
    _limitTimer?.cancel();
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
      final ready = await ChatController.instance.initialize();
      if (ready) {
        online = await ChatController.instance.isActorOnline(actor);
      }
    } catch (_) {
      online = false;
    }

    if (!mounted || online == _screen._sellerOnline) return;
    _screen.change(() => _screen._sellerOnline = online);
  }

  Future<void> _loadRelatedProducts() async {
    final version = _screen._ownershipVersion;
    final feed = await ProductService.fetchRecommendedFeed(
      userId: _screen._viewerId,
      seedProductId: widget.id,
      limit: 8,
    );
    if (!mounted || version != _screen._ownershipVersion) return;
    // Leave out the product being viewed and the viewer's own listings.
    final items = feed.products
        .where((p) => p.id == null || p.id != widget.id)
        .where(
          (p) =>
              ownsProduct(
                _screen._viewerId,
                sellerRef: p.sellerRef,
                sellerId: p.sellerId,
              ) !=
              true,
        )
        .toList();
    _screen.change(() {
      _screen._relatedProducts = items;
      _screen._relatedMode = feed.mode;
    });
  }

  Future<void> _openProductDetails(
    ProductItem product, {
    bool replace = false,
  }) async {
    if (product.id != null && _screen._viewerId != null) {
      unawaited(
        ProductService.trackInteraction(
          userId: _screen._viewerId!,
          productId: product.id!,
          interactionType: 'view',
        ),
      );
    }
    if (!mounted) return;
    final route = MaterialPageRoute<void>(
      builder: (_) => ProductDetailsScreen(
        id: product.id,
        userId: _screen._viewerId,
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
    );
    if (replace) {
      await Navigator.of(context).pushReplacement(route);
    } else {
      await Navigator.of(context).push(route);
    }
  }

  Future<void> _openRelatedProduct(ProductItem product) =>
      _openProductDetails(product, replace: true);

  Future<void> _openComponentProduct(int productId) async {
    ProductItem? match;
    try {
      final approved = await ProductService.fetchApproved();
      match = approved.where((p) => p.id == productId).firstOrNull;
    } catch (_) {
      match = null;
    }
    if (!mounted) return;
    if (match == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text("This item isn't available right now.")),
        );
      return;
    }
    await _openProductDetails(match);
  }

  Future<void> _toggleFavorite() async {
    if (!_canInteract) return;
    try {
      if (!_isFavorite) {
        await ProductService.ensureBuyerIntent(widget.id, 'favorite');
      }
      if (mounted && _canInteract) {
        await FavoritesController.instance.toggle(_favoriteKey);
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
          if (_screen._selectedOptions[group.name]?.contains(option.name) ??
              false)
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
    final current = _screen._selectedOptions[group.name] ?? const <String>{};
    if (group.isAddon &&
        !current.contains(name) &&
        group.maxSelect != null &&
        current.length >= group.maxSelect!) {
      _limitTimer?.cancel();
      _screen.change(() => _screen._limitGroup = group.name);
      _limitTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) _screen.change(() => _screen._limitGroup = null);
      });
      return;
    }
    _limitTimer?.cancel();
    _screen.change(() {
      _screen._limitGroup = null;
      final selected = _screen._selectedOptions.putIfAbsent(
        group.name,
        () => {},
      );
      if (selected.contains(name)) {
        selected.remove(name);
      } else {
        if (!group.isMultiple) selected.clear();
        selected.add(name);
      }
    });
    final option = group.options.firstWhere((option) => option.name == name);
    final url = option.imageUrl.trim();
    if (_screen._selectedOptions[group.name]!.contains(name) &&
        url.isNotEmpty) {
      _selectImage(_galleryImages.indexOf(url));
    }
  }

  List<ProductCustomizationGroup> get _groups =>
      widget.customization.hasOptions ? widget.customization.groups : const [];

  ProductCustomizationGroup? get _firstMissingGroup {
    for (final group in _groups) {
      if (group.required &&
          !group.isMultiple &&
          (_screen._selectedOptions[group.name]?.isEmpty ?? true)) {
        return group;
      }
    }
    return null;
  }

  /// Top price shows "From ₱…" until every required single group is chosen.
  bool get _requiredSinglesChosen => _groups.every(
    (group) =>
        !group.required ||
        group.isMultiple ||
        (_screen._selectedOptions[group.name]?.isNotEmpty ?? false),
  );

  /// Lowest possible unit price: base + the cheapest available option of
  /// each required single group.
  double get _lowestUnitPrice {
    var total = _parsePriceLabel(widget.priceLabel);
    for (final group in _groups) {
      if (!group.required || group.isMultiple) continue;
      final available = group.options.where((o) => !o.isSoldOut);
      final pool = available.isEmpty ? group.options : available;
      total += pool.map((o) => o.extraPrice).reduce((a, b) => a < b ? a : b);
    }
    return total;
  }

  /// Highest possible unit price: base + the priciest option of each required single group.
  double get _highestUnitPrice {
    var total = _parsePriceLabel(widget.priceLabel);
    for (final group in _groups) {
      if (!group.required || group.isMultiple || group.options.isEmpty) {
        continue;
      }
      total += group.options
          .map((o) => o.extraPrice)
          .reduce((a, b) => a > b ? a : b);
    }
    return total;
  }

  int get _effectiveQuantity => 1;

  ProductCustomizationOption? get _selectedStockOption {
    for (final group in _groups) {
      if (!group.required || group.isMultiple) continue;
      final picked = _screen._selectedOptions[group.name];
      if (picked == null || picked.isEmpty) return null;
      for (final option in group.options) {
        if (option.name == picked.first && option.isTracked) return option;
      }
      return null;
    }
    return null;
  }

  /// Scrolls to [group], shows "Choose one to continue" in red for
  /// 2 seconds, then restores the normal hint.
  void _flagMissing(ProductCustomizationGroup group) {
    _missingTimer?.cancel();
    _screen.change(() => _screen._missingGroup = group.name);
    _missingTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) _screen.change(() => _screen._missingGroup = null);
    });
    final target = _groupKeys[group.name]?.currentContext;
    if (target != null) {
      unawaited(
        Scrollable.ensureVisible(
          target,
          alignment: .1,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  BuySelection? _purchaseSelection() {
    if (!_canInteract || !widget.isPurchasable) return null;
    for (final group in _groups) {
      if (group.required &&
          (_screen._selectedOptions[group.name]?.isEmpty ?? true)) {
        _flagMissing(group); // first unanswered required group only
        return null;
      }
    }
    final selections = _selections;
    return BuySelection(
      quantity: _effectiveQuantity,
      selections: selections,
      summary: formatCustomizationLines(
        selections,
        addonGroups: {
          for (final group in _groups)
            if (group.isAddon) group.name,
        },
      ).join(' \u00b7 '),
      maxQuantity: maxQuantityForSelections(
        widget.customization,
        selections,
        widget.stock,
      ),
      addonGroups: {
        for (final group in _groups)
          if (group.isAddon) group.name,
      },
      unitPrice: _unitPrice,
    );
  }

  void _openBuyOptions() {
    final selection = _purchaseSelection();
    if (selection != null) _openCheckout(selection);
  }

  Future<void> _addSelectionToCart(BuySelection selection) async {
    if (!_canInteract || _screen._isAddingToCart) return;
    _screen.change(() {
      _screen._isAddingToCart = true;
      _screen._addedToCart = false;
    });

    try {
      final (added, _) = await (
        CartController.instance.addFromProduct(
          productId: widget.id,
          productName: widget.name,
          imageUrl: widget.imageUrl,
          category: widget.category,
          sellerName: widget.seller,
          sellerContact: widget.sellerContact,
          sellerRef:
              widget.sellerRef ??
              (widget.sellerId != null ? 'admin:${widget.sellerId}' : null),
          pickupSpot: widget.pickupSpot,
          basePrice: _parsePriceLabel(widget.priceLabel),
          selection: selection,
        ),
        Future<void>.delayed(const Duration(milliseconds: 450)),
      ).wait;
      if (!mounted) return;
      _screen.change(() {
        _screen._isAddingToCart = false;
        _screen._addedToCart = added;
      });
      if (!added) {
        AddToCartFeedback.alreadyInCart(context, widget.name);
        return;
      }
      AddToCartFeedback.show(context);
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      if (mounted) _screen.change(() => _screen._addedToCart = false);
    } catch (error) {
      debugPrint('Add to cart failed: $error');
      if (mounted) {
        _screen.change(() {
          _screen._isAddingToCart = false;
          _screen._addedToCart = false;
        });
        // Same centered card as success, with an alert instead of the check.
        AddToCartFeedback.show(context, success: false);
      }
    }
  }

  void _handleAddToCart() {
    if (!widget.isPurchasable || _screen._isAddingToCart) return;
    final selection = _purchaseSelection();
    if (selection != null) unawaited(_addSelectionToCart(selection));
  }

  // Shared with ProductItem.basePrice so "₱50.00 – ₱80.00" reads as 50.
  double _parsePriceLabel(String label) => ProductItem.parsePriceLabel(label);

  void _openCheckout(BuySelection selection) {
    if (!_canInteract) return;
    // Opening checkout is not a completed purchase.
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
          sellerRef:
              widget.sellerRef ??
              (widget.sellerId != null ? 'admin:${widget.sellerId}' : null),
          pickupSpot: widget.pickupSpot,
        ),
      ),
    );
  }

  // Same format as the product cards: \u20b150.00 (never \u20b150).
  String _formatPriceDisplay() {
    if (_requiredSinglesChosen) return ProductItem.formatPeso(_unitPrice);
    final low = _lowestUnitPrice;
    return _highestUnitPrice > low
        ? 'From ${ProductItem.formatPeso(low)}'
        : ProductItem.formatPeso(low);
  }

  String? get _listingBadge {
    if (_screen._ownsProduct == true || !widget.isPurchasable) return null;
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
      final ready = await ChatController.instance.initialize();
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

      final conversation = await ChatController.instance.createConversation(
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
    final user = await SessionController.instance.loadUser();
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

  Widget _buildView(BuildContext context) {
    final canPurchase = widget.isPurchasable;
    final gallery = _gallery;
    final galleryImages = gallery.images;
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
    final displayLabels = galleryImages.isEmpty
        ? const <String?>[null]
        : gallery.labels;
    final selectedImageIndex =
        _screen._selectedImageIndex >= displayImages.length
        ? 0
        : _screen._selectedImageIndex;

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
          physics: const ClampingScrollPhysics(),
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
              stretch: false,
              leadingWidth: 64,
              leading: Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Center(
                  child: _ProductHeaderButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back, size: 22),
                  ),
                ),
              ),
              actions: !_canInteract
                  ? []
                  : [
                      const _ProductDetailsCartButton(),
                      const SizedBox(width: 8),
                      GetBuilder<FavoritesController>(
                        init: FavoritesController.instance,
                        global: false,
                        autoRemove: false,
                        builder: (controller) => FavoriteLikeBurst(
                          saved: _isFavorite,
                          child: _ProductHeaderButton(
                            tooltip: _isFavorite
                                ? 'Remove from favorites'
                                : 'Add to favorites',
                            onPressed: _toggleFavorite,
                            icon: Icon(
                              _isFavorite
                                  ? Icons.favorite_rounded
                                  : LucideIcons.heart,
                              size: 20,
                              color: _isFavorite
                                  ? const Color(0xFFFCB315)
                                  : const Color(0xFF1A1851),
                            ),
                            selected: _isFavorite,
                          ),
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
                labels: displayLabels,
                currentIndex: selectedImageIndex,
                onImageSelected: _selectImage,
                hero: _ProductHeroImage(
                  images: displayImages,
                  controller: _imagePageController,
                  onPageChanged: _onImagePageChanged,
                ),
              ),
            ),
            if (_optionPhotos.isNotEmpty)
              SliverToBoxAdapter(
                child: _ProductThumbStrip(
                  items: _optionPhotos,
                  galleryImages: displayImages,
                  selectedImageIndex: selectedImageIndex,
                  onSelected: (item) {
                    final url = item.option.imageUrl.trim();
                    if (_canInteract && !item.group.isMultiple) {
                      final picked =
                          _screen._selectedOptions[item.group.name]?.contains(
                            item.option.name,
                          ) ??
                          false;
                      if (!picked) _toggleOption(item.group, item.option.name);
                    }
                    _selectImage(_galleryImages.indexOf(url));
                  },
                ),
              ),
            if (_screen._ownsProduct == true &&
                widget.approvalStatus.isNotEmpty)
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
                bundle: widget.bundle,
                onOpenComponent: _openComponentProduct,
                selectedOptions: _screen._selectedOptions,
                onOptionSelected: _toggleOption,
                basePrice: _parsePriceLabel(widget.priceLabel),
                optionGroupKeys: _groupKeys,
                missingOptionGroup: _screen._missingGroup,
                limitOptionGroup: _screen._limitGroup,
                sellerName: widget.seller,
                sellerPhotoUrl: widget.sellerPhotoUrl,
                sellerProgram: widget.sellerProgram,
                sellerOnline: _screen._sellerOnline,
                onSellerTap: _openSellerChat,
                expiryDate: widget.expiryDate,
                relatedProducts: _screen._relatedProducts,
                relatedMode: _screen._relatedMode,
                viewerRef: _screen._viewerId == null
                    ? null
                    : 'mobile:${_screen._viewerId}',
                onRelatedTap: _openRelatedProduct,
                soldCount: widget.soldCount,
                stock: _selectedStockOption?.stock ?? widget.stock,
                stockOptionName: _selectedStockOption?.name,
                optionLowStock: _selectedStockOption?.isLowStock ?? false,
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
        bottomNavigationBar: _screen._ownsProduct == true
            ? _OwnerBottomBar(onEdit: _openSellerProducts)
            : !_canInteract
            ? null
            : _ProductBottomBar(
                canPurchase: canPurchase,
                missingLabel: _firstMissingGroup == null
                    ? null
                    : 'Select ${_firstMissingGroup!.name}',
                missingHint: _firstMissingGroup == null
                    ? null
                    : 'Choose a ${_firstMissingGroup!.name.toLowerCase()} first',
                isAddingToCart: _screen._isAddingToCart,
                addedToCart: _screen._addedToCart,
                onChat: _openSellerChat,
                onAddToCart: _handleAddToCart,
                onBuyNow: _openBuyOptions,
              ),
      ),
    );
  }
}

/// Photo, variant badge, and pagination move up with the content, clipped to the shrinking header.
/// The toolbar's white surface, title and divider fade in at the end.
class _ProductHeaderSpace extends StatelessWidget {
  const _ProductHeaderSpace({
    required this.name,
    required this.titleEndInset,
    required this.images,
    required this.labels,
    required this.currentIndex,
    required this.hero,
    required this.onImageSelected,
  });

  final String name;
  final double titleEndInset;
  final List<String> images;
  final List<String?> labels;
  final int currentIndex;
  final Widget hero;
  final ValueChanged<int> onImageSelected;

  @override
  Widget build(BuildContext context) {
    // Rebuilt by SliverAppBar whenever the header height changes.
    final settings = context
        .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    final maxExtent =
        settings?.maxExtent ??
        _ProductHeroImage.heightFor(
              MediaQuery.sizeOf(context).width,
              images.length,
            ) +
            MediaQuery.paddingOf(context).top;
    final shift = maxExtent - (settings?.currentExtent ?? maxExtent);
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
    // Dots fade out early so they never overlap the toolbar buttons.
    final dotsOpacity = (1 - progress * 2.5).clamp(0.0, 1.0);
    final activeLabel = currentIndex >= 0 && currentIndex < labels.length
        ? labels[currentIndex]
        : null;
    final hasActiveLabel = activeLabel != null && activeLabel.isNotEmpty;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final dotsWidth = images.length > 1 ? images.length * 24.0 + 12.0 : 0.0;
    final maxLabelWidth = images.length > 1
        ? ((screenWidth - dotsWidth) / 2 - 20.0).clamp(0.0, screenWidth * 0.4)
        : (screenWidth - 32.0).clamp(0.0, screenWidth);
    return ClipRect(
      child: Stack(
        key: const ValueKey('product-header-space'),
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -shift,
            left: 0,
            right: 0,
            height: maxExtent,
            child: Stack(
              key: const ValueKey('product-scrolling-photo'),
              fit: StackFit.expand,
              children: [
                hero,
                if (hasActiveLabel)
                  Positioned(
                    left: 16,
                    bottom: 0,
                    height: 24,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: dotsOpacity,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            key: ValueKey('gallery-option-label-$currentIndex'),
                            constraints: BoxConstraints(
                              maxWidth: maxLabelWidth,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: ProductDetailsColors.navy,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              activeLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.text(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                height: 1.2,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (images.length > 1)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Opacity(
                      opacity: dotsOpacity,
                      child: Row(
                        key: const ValueKey('product-photo-dots'),
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < images.length; i++)
                            Semantics(
                              button: true,
                              selected: i == currentIndex,
                              label: 'Photo ${i + 1} of ${images.length}',
                              child: GestureDetector(
                                key: ValueKey('product-photo-dot-$i'),
                                behavior: HitTestBehavior.opaque,
                                onTap: () => onImageSelected(i),
                                child: Padding(
                                  padding: const EdgeInsets.all(9),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    width: i == currentIndex ? 18 : 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: i == currentIndex
                                          ? const Color(0xFF1A1851)
                                          : const Color(
                                              0xFF1A1851,
                                            ).withValues(alpha: .25),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Blend the visible photo into the white toolbar without a hard edge.
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                key: const ValueKey('product-toolbar-background'),
                opacity: collapsedOpacity,
                child: const ColoredBox(color: HomeAppColors.white),
              ),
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
      ),
    );
  }
}

/// Thumbnail strip for option photos that jumps the main carousel to that page.
class _ProductThumbStrip extends StatefulWidget {
  const _ProductThumbStrip({
    required this.items,
    required this.galleryImages,
    required this.selectedImageIndex,
    required this.onSelected,
  });

  final List<
    ({ProductCustomizationGroup group, ProductCustomizationOption option})
  >
  items;
  final List<String> galleryImages;
  final int selectedImageIndex;
  final void Function(
    ({ProductCustomizationGroup group, ProductCustomizationOption option}) item,
  )
  onSelected;

  @override
  State<_ProductThumbStrip> createState() => _ProductThumbStripState();
}

class _ProductThumbStripState extends State<_ProductThumbStrip> {
  final ScrollController _controller = ScrollController();

  @override
  void didUpdateWidget(covariant _ProductThumbStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedImageIndex == widget.selectedImageIndex ||
        widget.selectedImageIndex < 0 ||
        widget.selectedImageIndex >= widget.galleryImages.length) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final activeUrl = widget.galleryImages[widget.selectedImageIndex];
      final active = widget.items.indexWhere(
        (item) => item.option.imageUrl.trim() == activeUrl,
      );
      if (active < 0) return;
      final viewport = _controller.position.viewportDimension;
      final target = (16.0 + active * 60.0 - (viewport - 52) / 2).clamp(
        0.0,
        _controller.position.maxScrollExtent,
      );
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.jumpTo(target);
      } else {
        unawaited(
          _controller.animateTo(
            target,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('product-thumb-strip'),
    height: 70,
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
    ),
    child: ListView.separated(
      controller: _controller,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      scrollDirection: Axis.horizontal,
      itemCount: widget.items.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, index) {
        final item = widget.items[index];
        final option = item.option;
        final imageUrl = option.imageUrl.trim();
        final galleryIndex = imageUrl.isEmpty
            ? -1
            : widget.galleryImages.indexOf(imageUrl);
        final selected =
            galleryIndex >= 0 && galleryIndex == widget.selectedImageIndex;
        final soldOut = option.isSoldOut;
        return Opacity(
          opacity: soldOut ? .5 : 1,
          child: Semantics(
            button: true,
            selected: selected,
            enabled: !soldOut,
            label: '${option.name} photo${selected ? ', selected' : ''}',
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey('product-thumb-$index'),
              behavior: HitTestBehavior.opaque,
              onTap: soldOut ? null : () => widget.onSelected(item),
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 52,
                  height: 52,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected
                          ? const Color(0xFF1A1851)
                          : const Color(0xFFE2E8F0),
                      width: selected ? 2 : 1,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: ProductImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                      backgroundColor: ProductDetailsColors.softNavy,
                      fallbackIcon: LucideIcons.image,
                      fallbackSize: 14,
                      fallbackColor: ProductDetailsColors.navy,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Swipeable gallery photos combining main product images and option images.
class _ProductHeroImage extends StatelessWidget {
  const _ProductHeroImage({
    required this.images,
    required this.controller,
    required this.onPageChanged,
  });

  final List<String> images;
  final PageController controller;
  final ValueChanged<int> onPageChanged;

  static double heightFor(double width, int imageCount) =>
      width.clamp(240.0, 300.0) + kToolbarHeight;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: ProductDetailsColors.softNavy,
    child: Padding(
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(context).top + kToolbarHeight,
        bottom: 20,
      ),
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
    return GetBuilder<CartController>(
      init: CartController.instance,
      global: false,
      autoRemove: false,
      builder: (controller) {
        final count = CartController.instance.itemCount;
        return _ProductHeaderButton(
          tooltip: 'Cart, $count items',
          onPressed: () {
            Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const CartScreen()));
          },
          icon: Semantics(
            label: 'Cart, $count items',
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                const Icon(
                  LucideIcons.shoppingCart,
                  size: 20,
                  color: Color(0xFF1A1851),
                ),
                // Bounces when an add raises the count (kept mounted at 0).
                Positioned(
                  right: -10,
                  top: -10,
                  child: CartBadgeBounce(
                    count: count,
                    child: count <= 0
                        ? const SizedBox.shrink()
                        : ExcludeSemantics(
                            child: Container(
                              key: const ValueKey('product-cart-badge'),
                              height: 18,
                              constraints: const BoxConstraints(minWidth: 18),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              decoration: BoxDecoration(
                                color: ProductDetailsColors.gold,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1.5,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                count > 9 ? '9+' : '$count',
                                style: AppTypography.text(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF1A1851),
                                  height: 1,
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// One continuous product surface; all choices come from Django.
class _ProductInfoContainer extends StatelessWidget {
  const _ProductInfoContainer({
    required this.ownerView,
    this.viewerRef,
    required this.priceText,
    required this.name,
    required this.category,
    required this.badge,
    required this.canPurchase,
    required this.inventoryStatus,
    required this.description,
    required this.customization,
    this.bundle,
    required this.onOpenComponent,
    required this.selectedOptions,
    required this.onOptionSelected,
    required this.basePrice,
    required this.optionGroupKeys,
    required this.missingOptionGroup,
    this.limitOptionGroup,
    required this.sellerName,
    required this.sellerPhotoUrl,
    this.sellerProgram = '',
    required this.sellerOnline,
    required this.onSellerTap,
    required this.expiryDate,
    required this.relatedProducts,
    required this.relatedMode,
    required this.onRelatedTap,
    required this.soldCount,
    required this.stock,
    this.stockOptionName,
    this.optionLowStock = false,
    required this.rating,
    required this.reviewsCount,
    required this.reviewsKey,
    required this.onShowReviews,
  });

  final bool ownerView, canPurchase, sellerOnline;
  final String? viewerRef;
  final String? badge;
  final String priceText, name, inventoryStatus, description, sellerName;
  final String category;
  final String sellerPhotoUrl;
  final String sellerProgram;
  final ProductCustomizationConfig customization;
  final ProductBundleInfo? bundle;
  final ValueChanged<int> onOpenComponent;
  final Map<String, Set<String>> selectedOptions;
  final void Function(ProductCustomizationGroup, String) onOptionSelected;
  final double basePrice;
  final Map<String, GlobalKey> optionGroupKeys;
  final String? missingOptionGroup;
  final String? limitOptionGroup;
  final VoidCallback onSellerTap;
  final DateTime? expiryDate;
  final List<ProductItem> relatedProducts;
  final String relatedMode;
  final ValueChanged<ProductItem> onRelatedTap;
  final int soldCount;
  final int? stock;
  final String? stockOptionName;
  final bool optionLowStock;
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
                    _ProductHeading(name: name, priceText: priceText),
                    const SizedBox(height: 8),
                    _ProductTagRow(
                      badge: badge,
                      category: category,
                      expiryDate: expiryDate,
                      expired: inventoryStatus == 'expired',
                      bundle: bundle,
                    ),
                    const SizedBox(height: 4),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final measurement = TextPainter(
                          text: TextSpan(
                            style: _ProductStockSummary.textStyle(),
                            children: [
                              _ProductStockSummary.buildSpan(
                                stock: stock,
                                lowStock: inventoryStatus == 'low_stock',
                                optionName: stockOptionName,
                                optionLowStock: optionLowStock,
                              ),
                            ],
                          ),
                          textDirection: Directionality.of(context),
                          textScaler: MediaQuery.textScalerOf(context),
                        )..layout();
                        final stockWidth = measurement.width;
                        measurement.dispose();
                        final splitMetaRow =
                            stockWidth + 12 + 48 <= constraints.maxWidth;
                        final reviewSummary = _ProductReviewSummary(
                          rating: rating,
                          reviewsCount: reviewsCount,
                          onTap: onShowReviews,
                        );
                        final reviewAndSales = Wrap(
                          spacing: 6,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            reviewSummary,
                            if (soldCount > 0)
                              Text(
                                '· $soldCount sold',
                                key: const ValueKey('product-sold-count'),
                                style: AppTypography.text(
                                  color: HomeAppColors.ink,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        );
                        final stockSummary = _ProductStockSummary(
                          stock: stock,
                          lowStock: inventoryStatus == 'low_stock',
                          optionName: stockOptionName,
                          optionLowStock: optionLowStock,
                        );
                        if (splitMetaRow) {
                          return Row(
                            key: const ValueKey('product-meta-row'),
                            children: [
                              Expanded(child: reviewAndSales),
                              const SizedBox(width: 12),
                              stockSummary,
                            ],
                          );
                        }
                        return Column(
                          key: const ValueKey('product-meta-row'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            reviewAndSales,
                            const SizedBox(height: 4),
                            stockSummary,
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              if (bundle != null) ...[
                const SizedBox(height: 16),
                _BundleContents(bundle: bundle!, onOpen: onOpenComponent),
                const SizedBox(height: 12),
                const _SectionBand(),
                const SizedBox(height: 12),
              ] else if (customization.hasOptions) ...[
                const SizedBox(height: 16),
                // Inline option groups (rows / size boxes / color circles),
                // banded, before Description.
                ProductOptionGroups(
                  key: const ValueKey('product-variant-choices'),
                  groups: customization.groups,
                  selected: selectedOptions,
                  basePrice: basePrice,
                  onSelected: onOptionSelected,
                  groupKeys: optionGroupKeys,
                  errorGroup: missingOptionGroup,
                  limitGroup: limitOptionGroup,
                ),
                const SizedBox(height: 12),
              ] else ...[
                const SizedBox(height: 12),
                const _SectionBand(),
                const SizedBox(height: 12),
              ],
              _ProductDescription(description: description),
              const SizedBox(height: 12),
              const _SectionBand(),
              const SizedBox(height: 12),
              _SellerIdentity(
                key: const ValueKey('product-seller-section'),
                name: sellerName,
                photoUrl: sellerPhotoUrl,
                program: sellerProgram,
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
              const SizedBox(height: 12),
              const _SectionBand(),
              const SizedBox(height: 12),
              _ProductReviewsSection(
                key: reviewsKey,
                rating: rating,
                reviewsCount: reviewsCount,
              ),
              if (relatedProducts.isNotEmpty) ...[
                const SizedBox(height: 12),
                const _SectionBand(),
                const SizedBox(height: 12),
                _YouMayAlsoLikeSection(
                  products: relatedProducts,
                  title: relatedMode == "cross_sell"
                      ? "Frequently Bought Together"
                      : "You May Also Like",
                  onTap: onRelatedTap,
                  viewerRef: viewerRef,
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
  const _ProductHeading({required this.name, required this.priceText});

  final String name, priceText;

  @override
  Widget build(BuildContext context) {
    final nameLabel = Text(
      name,
      key: const ValueKey('product-heading-name'),
      style: AppTypography.text(
        color: ProductDetailsColors.navy,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.35,
        letterSpacing: -0.3,
      ),
    );
    final priceStyle = AppTypography.text(
      color: ProductDetailsColors.navy,
      fontSize: 20,
      fontWeight: FontWeight.w700,
      height: 1.35,
    );
    // "\u20b1175.00" or "From \u20b1155.00" (until required choices are made).
    final pesoAt = priceText.indexOf('\u20b1');
    final prefix = pesoAt > 0 ? priceText.substring(0, pesoAt) : '';
    final priceSpan = TextSpan(
      style: priceStyle,
      children: [
        if (prefix.isNotEmpty)
          TextSpan(
            text: prefix,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
          ),
        TextSpan(
          text: pesoAt >= 0 ? '\u20b1' : '',
          style: const TextStyle(
            fontFamily: AppTypography.family,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        TextSpan(
          text: pesoAt >= 0 ? priceText.substring(pesoAt + 1) : priceText,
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

class _ProductTagRow extends StatelessWidget {
  const _ProductTagRow({
    this.badge,
    required this.category,
    this.expiryDate,
    this.expired = false,
    this.bundle,
  });
  final String? badge;
  final String category;
  final DateTime? expiryDate;
  final bool expired;
  final ProductBundleInfo? bundle;

  static String _shortDate(DateTime d) {
    const m = [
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
    final s = '${m[d.month - 1]} ${d.day}';
    return d.year == DateTime.now().year ? s : '$s, ${d.year}';
  }

  Widget _chip(
    String text,
    Color bg,
    Color fg, {
    IconData? icon,
    Key? key,
    FontWeight weight = FontWeight.w600,
  }) => Container(
    key: key,
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.text(
              color: fg,
              fontSize: 11,
              fontWeight: weight,
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[
      if (bundle != null)
        _chip(
          'Bundle',
          ProductDetailsColors.navy,
          Colors.white,
          icon: LucideIcons.package,
          key: const ValueKey('product-listing-badge'),
        )
      else if (badge != null)
        badge == 'Hot'
            ? _chip(
                'Hot',
                const Color(0xFFFAECE7),
                const Color(0xFF712B13),
                key: const ValueKey('product-listing-badge'),
              )
            : _chip(
                badge!,
                const Color(0xFFFCB316),
                ProductDetailsColors.navy,
                key: const ValueKey('product-listing-badge'),
              ),
      if (category.trim().isNotEmpty)
        _chip(
          category.trim(),
          const Color(0xFFEEF0F8),
          ProductDetailsColors.navy,
        ),
      if (expiryDate != null)
        expired
            ? _chip(
                'Expired',
                const Color(0xFFFAECE7),
                const Color(0xFF712B13),
                icon: LucideIcons.clock,
              )
            : _chip(
                'Expires ${_shortDate(expiryDate!)}',
                const Color(0xFFFEF3D6),
                const Color(0xFF4A3300),
                icon: LucideIcons.clock,
              ),
    ];
    final hasDeal =
        bundle != null && bundle!.savings > 0 && bundle!.regularPrice != null;
    if (chips.isEmpty && !hasDeal) return const SizedBox.shrink();

    final tagWrap = Wrap(
      key: const ValueKey('product-tag-row'),
      spacing: 6,
      runSpacing: 6,
      children: chips,
    );
    if (!hasDeal) return tagWrap;

    final dealLabel = bundle!.dealLabel;
    final dealCluster = Wrap(
      key: const ValueKey('product-bundle-deal-row'),
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 4,
      children: [
        Text(
          ProductItem.formatPeso(bundle!.regularPrice!),
          style: AppTypography.text(color: HomeAppColors.ink, fontSize: 12)
              .copyWith(
                decoration: TextDecoration.lineThrough,
                decorationColor: HomeAppColors.ink,
              ),
        ),
        if (dealLabel != null)
          _chip(
            dealLabel,
            const Color(0xFFFCB316),
            ProductDetailsColors.navy,
            key: const ValueKey('product-bundle-deal'),
            weight: FontWeight.w700,
          ),
      ],
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: tagWrap),
        const SizedBox(width: 8),
        dealCluster,
      ],
    );
  }
}

class _BundleContents extends StatelessWidget {
  const _BundleContents({required this.bundle, required this.onOpen});

  final ProductBundleInfo bundle;
  final void Function(int productId) onOpen;

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey('product-bundle-contents'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        "What's in this bundle",
        style: AppTypography.text(
          color: ProductDetailsColors.navy,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 8),
      for (final c in bundle.components) ...[
        InkWell(
          onTap: c.productId == null ? null : () => onOpen(c.productId!),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFE2E8F0)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox.square(
                    dimension: 44,
                    child: ProductImage(
                      imageUrl: c.productId == null
                          ? ''
                          : '/api/products/${c.productId}/image/',
                      fit: BoxFit.cover,
                      backgroundColor: const Color(0xFFF7F8FC),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.text(
                          color: HomeAppColors.ink,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        [
                          if (c.variant.isNotEmpty) c.variant,
                          '\u00d7 ${c.quantity}',
                        ].join(' \u00b7 '),
                        style: AppTypography.text(
                          color: HomeAppColors.ink,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (c.subtotal != null)
                  Text(
                    ProductItem.formatPeso(c.subtotal!),
                    style: AppTypography.text(
                      color: HomeAppColors.ink,
                      fontSize: 13,
                    ),
                  ),
                const SizedBox(width: 4),
                const Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: Color(0xFF1A1851),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
      if (bundle.savings > 0)
        Container(
          key: const ValueKey('product-bundle-savings'),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFE1F5EE),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                'You save ${ProductItem.formatPeso(bundle.savings)}'
                '${bundle.percentOff >= 1 ? ' (${bundle.percentOff}% off)' : ''}',
                style: AppTypography.text(
                  color: const Color(0xFF085041),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '${ProductItem.formatPeso(bundle.regularPrice!)} if bought separately',
                style: AppTypography.text(
                  color: const Color(0xFF085041),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      if (bundle.available != null) ...[
        const SizedBox(height: 6),
        Text(
          'Bundle stock follows its items: ${bundle.available} left',
          style: AppTypography.text(color: HomeAppColors.ink, fontSize: 12),
        ),
      ],
    ],
  );
}

class _ProductStockSummary extends StatelessWidget {
  const _ProductStockSummary({
    this.stock,
    this.lowStock = false,
    this.optionName,
    this.optionLowStock = false,
  });
  final int? stock;
  final bool lowStock;
  final String? optionName;
  final bool optionLowStock;

  static TextStyle textStyle() =>
      AppTypography.text(color: HomeAppColors.ink, fontSize: 12, height: 1.5);

  static TextSpan buildSpan({
    int? stock,
    bool lowStock = false,
    String? optionName,
    bool optionLowStock = false,
  }) {
    final s = stock;
    final low = optionName != null
        ? optionLowStock
        : (s != null && s > 0 && (lowStock || s <= 5));
    final stockText = s == null
        ? null
        : s <= 0
        ? 'Out of stock'
        : (optionName != null && s == 1)
        ? 'Last one'
        : low
        ? 'Only $s left'
        : '$s left';
    final stockLabel = optionName != null && stockText != null
        ? '$optionName · $stockText'
        : stockText;
    final stockColor = s != null && s <= 0
        ? const Color(0xFF993C1D)
        : low
        ? const Color(0xFF854F0B)
        : ProductDetailsColors.navy;
    if (stockLabel == null) return const TextSpan();
    return TextSpan(
      children: [
        TextSpan(
          text: stockLabel,
          style: TextStyle(color: stockColor, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      buildSpan(
        stock: stock,
        lowStock: lowStock,
        optionName: optionName,
        optionLowStock: optionLowStock,
      ),
      key: const ValueKey('product-stock-summary'),
      style: textStyle(),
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

/// Compact seller identity below Description, using the actual saved profile.
class _SellerIdentity extends StatelessWidget {
  const _SellerIdentity({
    super.key,
    required this.name,
    required this.photoUrl,
    this.program = '',
    required this.online,
    this.onTap,
  });
  final String name;
  final String photoUrl;
  final String program;
  final bool online;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final programText = program.trim();
    final statusLabel = online ? 'Online' : 'Offline';
    final statusText = programText.isNotEmpty
        ? '$programText · $statusLabel'
        : statusLabel;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFE2E8F0)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stackButton =
                onTap != null &&
                (constraints.maxWidth < 240 ||
                    MediaQuery.textScalerOf(context).scale(13) > 18);
            final messageButton = onTap == null
                ? null
                : OutlinedButton.icon(
                    key: const ValueKey('product-seller-message'),
                    onPressed: onTap,
                    icon: const Icon(LucideIcons.messageCircle, size: 16),
                    label: const Text('Message'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1A1851),
                      side: const BorderSide(color: Color(0xFF1A1851)),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      minimumSize: const Size(0, 36),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      textStyle: AppTypography.text(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
            final headerRow = Row(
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
                        name.trim().isEmpty
                            ? 'Seller unavailable'
                            : name.trim(),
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
                                    : const Color(0xFF1A1851),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                statusText,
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
                if (messageButton != null && !stackButton) ...[
                  const SizedBox(width: 8),
                  messageButton,
                ],
              ],
            );
            if (messageButton == null || !stackButton) return headerRow;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [headerRow, const SizedBox(height: 10), messageButton],
            );
          },
        ),
      ),
    );
  }
}

class _ProductBottomBar extends StatelessWidget {
  const _ProductBottomBar({
    required this.canPurchase,
    required this.isAddingToCart,
    required this.addedToCart,
    required this.onChat,
    required this.onAddToCart,
    required this.onBuyNow,
    this.missingLabel,
    this.missingHint,
  });

  final bool canPurchase, isAddingToCart, addedToCart;
  final VoidCallback onChat, onAddToCart, onBuyNow;
  final String? missingLabel, missingHint;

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
      icon: LucideIcons.messageCircle,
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
    final cart = Semantics(
      hint: missingHint,
      child: Opacity(
        opacity: missingLabel == null ? 1 : .6,
        child: _BottomIconTextAction(
          key: const ValueKey('product-bottom-add-to-cart-button'),
          icon: addedToCart
              ? Icons.check_circle_rounded
              : LucideIcons.shoppingCart,
          cartPlus: !addedToCart,
          label: addedToCart ? 'Added' : 'Add to Cart',
          tooltip: 'Add to Cart',
          loading: isAddingToCart,
          maxWidth: largeText ? double.infinity : 88,
          onPressed: canPurchase && !isAddingToCart ? onAddToCart : null,
        ),
      ),
    );
    final buy = Semantics(
      hint: missingHint,
      child: ElevatedButton(
        onPressed: canPurchase && !isAddingToCart ? onBuyNow : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: missingLabel == null
              ? ProductDetailsColors.gold
              : const Color(0xFFFEF3D6),
          foregroundColor: missingLabel == null
              ? navy
              : const Color(0xFF4A3300),
          disabledBackgroundColor: ProductDetailsColors.softNavy,
          disabledForegroundColor: ProductDetailsColors.muted,
          elevation: 0,
          minimumSize: const Size(0, 52),
          shape: shape,
          textStyle: textStyle,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        ),
        child: Text(
          missingLabel ?? 'Buy Now',
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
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
    this.cartPlus = false,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final double maxWidth;
  final VoidCallback? onPressed;
  final bool loading;
  final bool cartPlus;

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
                cartPlus
                    ? CartPlusIcon(size: 18, color: fgColor)
                    : Icon(icon, size: 18, color: fgColor),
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
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  rating == null
                      ? Icons.star_border_rounded
                      : Icons.star_rounded,
                  key: const ValueKey('product-summary-stars'),
                  size: 16,
                  color: rating == null
                      ? ProductDetailsColors.navy
                      : const Color(0xFFFCB316),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text.rich(
                    rating == null
                        ? const TextSpan(text: 'No reviews yet')
                        : TextSpan(
                            children: [
                              TextSpan(
                                text: rating!.toStringAsFixed(1),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: ProductDetailsColors.navy,
                                ),
                              ),
                              TextSpan(
                                text:
                                    ' ($reviewsCount ${reviewsCount == 1 ? 'review' : 'reviews'})',
                              ),
                            ],
                          ),
                    key: const ValueKey('product-rating-value'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.text(
                      color: HomeAppColors.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Fractional fills keep an actual 4.8 distinguishable from a perfect five.
class _ProductRatingStars extends StatelessWidget {
  const _ProductRatingStars({required this.rating});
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
  Widget build(BuildContext context) {
    final titleStyle = AppTypography.text(
      fontWeight: FontWeight.w600,
      fontSize: 16,
      color: const Color(0xFF1A1851),
      letterSpacing: -0.1,
    );
    if (reviewsCount == 0) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final emptyStyle = AppTypography.text(
            color: HomeAppColors.ink,
            fontSize: 12,
          );
          final textScaler = MediaQuery.textScalerOf(context);
          final direction = Directionality.of(context);
          final emptyPainter = TextPainter(
            text: TextSpan(text: 'No reviews yet', style: emptyStyle),
            textDirection: direction,
            textScaler: textScaler,
            maxLines: 1,
          )..layout();
          final titlePainter = TextPainter(
            text: TextSpan(text: 'Ratings & Reviews', style: titleStyle),
            textDirection: direction,
            textScaler: textScaler,
            maxLines: 1,
          )..layout();
          final stacked =
              titlePainter.width + 12 + emptyPainter.width >
              constraints.maxWidth;
          final heading = Text(
            'Ratings & Reviews',
            key: const ValueKey('product-reviews-heading'),
            style: titleStyle,
          );
          final emptyLabel = Text(
            'No reviews yet',
            key: const ValueKey('product-review-details-state'),
            style: emptyStyle,
          );
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [heading, const SizedBox(height: 4), emptyLabel],
            );
          }
          return Row(
            children: [
              Expanded(child: heading),
              const SizedBox(width: 12),
              emptyLabel,
            ],
          );
        },
      );
    }
    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ratings & Reviews',
            key: const ValueKey('product-reviews-heading'),
            style: titleStyle,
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
}

/// Full-bleed 6px light band separating lower sections across 20px padding.
class _SectionBand extends StatelessWidget {
  const _SectionBand();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SizedBox(
      height: 6,
      child: OverflowBox(
        minWidth: box.maxWidth + 40,
        maxWidth: box.maxWidth + 40,
        child: const ColoredBox(
          color: Color(0xFFF7F8FC),
          child: SizedBox.expand(),
        ),
      ),
    ),
  );
}

class _YouMayAlsoLikeSection extends StatelessWidget {
  const _YouMayAlsoLikeSection({
    required this.title,
    required this.products,
    required this.onTap,
    this.viewerRef,
  });

  final String title;
  final List<ProductItem> products;
  final ValueChanged<ProductItem> onTap;
  final String? viewerRef;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) return const SizedBox.shrink();
    const cardWidth = 158.0;
    final scaler = MediaQuery.textScalerOf(context);
    final rowHeight = products
        .map((p) => ProductCard.gridExtent(cardWidth, scaler, p))
        .fold<double>(0, math.max);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTypography.text(
            fontWeight: FontWeight.w600,
            fontSize: 16,
            color: const Color(0xFF1A1851),
            letterSpacing: -0.1,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: rowHeight,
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
                return SizedBox(
                  width: cardWidth,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ProductCard(
                      key: ValueKey(
                        'related-product-${product.id ?? product.name}',
                      ),
                      product: product,
                      viewerRef: viewerRef,
                      onOpen: () => onTap(product),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
