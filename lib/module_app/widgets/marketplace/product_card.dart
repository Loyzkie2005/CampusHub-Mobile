import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../models/product_item.dart';
import '../../controllers/cart_controller.dart';
import '../../controllers/favorites_controller.dart';
import '../../theme/app_typography.dart';
import '../common/cart_plus_icon.dart';
import '../home/home_preview_cards.dart' show HomeAppColors, OwnProductChip;
import '../product_image.dart';
import 'favorite_heart_button.dart';
import 'package:get/get.dart' show GetBuilder;
import '../../controllers/screen_controller.dart';

part '../../controllers/screens/product_card_controllers.dart';

/// One product presentation for Marketplace and Home, using real API metrics.
class ProductCard extends StatefulWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.onOpen,
    this.viewerRef,
  });

  final ProductItem product;
  final VoidCallback onOpen;
  final String? viewerRef;

  /// Grid cells reserve enough room for scaled text. The card itself hugs its
  /// content, so products without reviews never get an empty rating row.
  static double gridExtent(
    double width,
    TextScaler scaler,
    ProductItem product,
  ) {
    final identityHeight = math.max(
      scaler.scale(12) * 1.2,
      scaler.scale(11) * 1.2 + 6,
    );
    final ratingHeight = product.rating != null && product.reviewsCount > 0
        ? 4 + math.max(14, scaler.scale(11) * 1.2)
        : 0;
    final extraPriceHeight =
        product.isBundle && (product.bundle?.savings ?? 0) > 0
        ? scaler.scale(11) * 1.2 + 2
        : 0;
    return (16 +
            (width - 16) +
            8 +
            scaler.scale(14) * 1.2 +
            4 +
            identityHeight +
            4 +
            math.max(44, scaler.scale(15) * 1.2 + extraPriceHeight) +
            ratingHeight +
            2)
        .ceilToDouble();
  }

  @override
  State<ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<ProductCard> {
  late final ProductCardController _screen = ProductCardController(
    () => widget,
  );

  @override
  Widget build(BuildContext context) => GetBuilder<ProductCardController>(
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

  ProductItem get product => widget.product;
  bool get _isOwn =>
      widget.viewerRef != null && product.sellerRef == widget.viewerRef;
  String get _favoriteKey =>
      favoriteKeyForProduct(id: product.id, name: product.name);

  Future<void> _addToCart(BuildContext context) async {
    if (_screen._adding) return;
    _screen.change(() => _screen._adding = true);
    try {
      await CartController.instance.quickAdd(
        context: context,
        product: product,
      );
    } finally {
      if (mounted) _screen.change(() => _screen._adding = false);
    }
  }

  @override
  void initState() {
    super.initState();
    FavoritesController.instance.load();
  }

  TextStyle _text(
    double size, {
    Color color = HomeAppColors.ink,
    FontWeight weight = FontWeight.w400,
  }) => AppTypography.text(
    fontSize: size,
    color: color,
    fontWeight: weight,
    height: 1.2,
  );

  String get _price {
    // Keep variant ranges while normalizing both amounts to two decimals.
    final amounts = product.price.split(RegExp(r'[–\-]'));
    return amounts
        .map(
          (amount) =>
              ProductItem.formatPeso(ProductItem.parsePriceLabel(amount)),
        )
        .join(' – ');
  }

  Widget _badge(
    String label, {
    bool stock = false,
    bool empty = false,
    bool gold = false,
    IconData? icon,
    Key? badgeKey,
  }) => Container(
    key: badgeKey ?? (stock ? ValueKey('product-stock-${product.id}') : null),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    decoration: BoxDecoration(
      color: gold
          ? const Color(0xFFFCB316)
          : !stock
          ? HomeAppColors.navy
          : empty
          ? HomeAppColors.bundleDivider
          : HomeAppColors.bundlePaleGold,
      borderRadius: BorderRadius.circular(5),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(
            icon,
            size: 11,
            color: gold ? HomeAppColors.navy : HomeAppColors.white,
          ),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _text(
              11,
              color: gold
                  ? HomeAppColors.navy
                  : !stock
                  ? HomeAppColors.white
                  : empty
                  ? HomeAppColors.navy
                  : HomeAppColors.todoAttentionText,
              weight: gold ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _favorite() => GetBuilder<FavoritesController>(
    init: FavoritesController.instance,
    global: false,
    autoRemove: false,
    builder: (controller) => FavoriteHeartButton(
      saved: FavoritesController.instance.isFavorite(_favoriteKey),
      onToggle: () => FavoritesController.instance.toggle(_favoriteKey),
    ),
  );

  Widget _photoContent() {
    if (product.imageUrl.trim().isEmpty && product.isBundle) {
      final previewComps = product.bundle!.components
          .where((c) => c.productId != null)
          .take(2)
          .toList(growable: false);
      if (previewComps.length == 2) {
        return ColoredBox(
          color: HomeAppColors.bundleLight,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < 2; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: ProductImage(
                        imageUrl:
                            '/api/products/${previewComps[i].productId}/image/',
                        fit: BoxFit.cover,
                        backgroundColor: const Color(0xFFF7F8FC),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }
      if (previewComps.length == 1) {
        return ColoredBox(
          color: HomeAppColors.bundleLight,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ProductImage(
                imageUrl: '/api/products/${previewComps.first.productId}/image/',
                fit: BoxFit.cover,
                backgroundColor: const Color(0xFFF7F8FC),
              ),
            ),
          ),
        );
      }
    }
    return ProductImage(
      imageUrl: product.imageUrl,
      fit: BoxFit.cover,
      backgroundColor: HomeAppColors.bundleLight,
      fallback: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            LucideIcons.image,
            size: 28,
            color: HomeAppColors.navy,
          ),
          const SizedBox(height: 6),
          Text('No photo yet', style: _text(11)),
        ],
      ),
    );
  }

  Widget _photo() {
    final age = product.submittedAt == null
        ? null
        : DateTime.now().difference(product.submittedAt!);
    final isNew =
        !product.isBundle &&
        age != null &&
        !age.isNegative &&
        age < const Duration(days: 7);
    final dealLabel = product.isBundle ? product.bundle!.dealLabel : null;
    final stock = product.stock;
    final stockLabel = stock == 0
        ? 'Out of stock'
        : stock == 1
        ? 'Last one'
        : stock != null && stock > 1 && stock <= product.lowStockThreshold
        ? 'Only $stock left'
        : null;
    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _photoContent(),
            if (product.isBundle)
              Positioned(
                top: 6,
                left: 6,
                child: _badge(
                  'Bundle',
                  icon: LucideIcons.package,
                  badgeKey: ValueKey('product-bundle-badge-${product.id}'),
                ),
              )
            else if (isNew)
              Positioned(
                top: 6,
                left: 6,
                right: 44,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _badge('New'),
                ),
              ),
            if (dealLabel != null)
              Positioned(
                top: 6,
                right: 6,
                child: _badge(
                  dealLabel,
                  gold: true,
                  badgeKey: ValueKey('product-bundle-deal-${product.id}'),
                ),
              ),
            if (stockLabel != null)
              Positioned(
                bottom: 6,
                left: 6,
                right: dealLabel != null ? 44 : 6,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _badge(stockLabel, stock: true, empty: stock == 0),
                ),
              ),
            // Move heart to bottom-right when a bundle deal badge sits top-right.
            Positioned(
              top: dealLabel != null ? null : FavoriteHeartButton.inset,
              bottom: dealLabel != null ? FavoriteHeartButton.inset : null,
              right: FavoriteHeartButton.inset,
              child: _favorite(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cart(BuildContext context) => Tooltip(
    message: 'Add to cart',
    child: Semantics(
      button: true,
      label: _screen._adding ? 'Adding to cart' : 'Add to cart',
      child: InkWell(
        key: ValueKey('product-cart-${product.id}'),
        onTap: () => _addToCart(context),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Ink(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: HomeAppColors.navy,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: ExcludeSemantics(
                child: _screen._adding
                    ? const SizedBox.square(
                        key: ValueKey('product-cart-progress'),
                        dimension: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: HomeAppColors.white,
                        ),
                      )
                    : const CartPlusIcon(),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buildView(BuildContext context) => RepaintBoundary(
    child: Container(
      key: ValueKey('product-card-${product.id}'),
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: HomeAppColors.white,
        border: Border.all(color: HomeAppColors.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onOpen,
          borderRadius: BorderRadius.circular(10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _photo(),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      product.name,
                      key: ValueKey('product-name-${product.id}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _text(
                        14,
                        color: HomeAppColors.navy,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (product.soldCount > 0) ...[
                    const SizedBox(width: 4),
                    Text(
                      '${product.soldCount} sold',
                      key: ValueKey('product-sold-${product.id}'),
                      style: _text(11),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              if (_isOwn)
                Align(
                  alignment: Alignment.centerLeft,
                  child: OwnProductChip(
                    key: ValueKey('product-own-${product.id}'),
                  ),
                )
              else
                Text(
                  product.seller.trim().isEmpty
                      ? 'Campus Marketplace'
                      : product.seller,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _text(12),
                ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child:
                        product.isBundle &&
                            product.bundle!.savings > 0 &&
                            product.bundle!.regularPrice != null
                        ? Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 4,
                            runSpacing: 1,
                            children: [
                              Text(
                                _price,
                                key: ValueKey('product-price-${product.id}'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _text(
                                  15,
                                  color: HomeAppColors.navy,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                ProductItem.formatPeso(
                                  product.bundle!.regularPrice!,
                                ),
                                key: ValueKey(
                                  'product-regular-price-${product.id}',
                                ),
                                maxLines: 1,
                                style: _text(11).copyWith(
                                  decoration: TextDecoration.lineThrough,
                                  decorationColor: HomeAppColors.ink,
                                ),
                              ),
                            ],
                          )
                        : Text(
                            _price,
                            key: ValueKey('product-price-${product.id}'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _text(
                              15,
                              color: HomeAppColors.navy,
                              weight: FontWeight.w600,
                            ),
                          ),
                  ),
                  if (!_isOwn && product.isPurchasable) _cart(context),
                ],
              ),
              if (product.reviewsCount > 0 && product.rating != null) ...[
                const SizedBox(height: 4),
                Row(
                  key: ValueKey('product-rating-${product.id}'),
                  children: [
                    const Icon(
                      LucideIcons.star,
                      size: 14,
                      color: Color(0xFFFCB316),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      product.rating!.toStringAsFixed(1),
                      style: _text(11, weight: FontWeight.w600),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '(${product.reviewsCount} reviews)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _text(11),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
