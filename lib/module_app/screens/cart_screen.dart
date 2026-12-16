import 'dart:async';

import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_typography.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../models/cart_item.dart';
import '../models/product_item.dart';
import '../controllers/cart_controller.dart';
import '../controllers/favorites_controller.dart';
import '../services/order_service.dart';
import '../services/product_service.dart';
import '../services/meetup_message_service.dart';
import '../controllers/checkout_quote_controller.dart';
import '../controllers/session_controller.dart';
import '../widgets/order_result_views.dart';
import '../widgets/order_summary_widgets.dart';
import '../widgets/product_image.dart';
import '../widgets/add_to_cart_feedback.dart';
import '../widgets/home/home_preview_cards.dart' show openMarketplaceProduct;
import '../widgets/marketplace/product_option_sheet.dart';
import 'profile_details_pages.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/cart_screen_controllers.dart';

abstract final class _CartColors {
  static const Color navy = Color(0xFF1A1851);
  static const Color ink = Color(0xFF17172A);
  static const Color gold = Color(0xFFFCB315);
  static const Color lightNavy = Color(0xFFEEF0F8);
  static const Color border = Color(0xFFE2E8F0);
  static const Color white = Color(0xFFFFFFFF);
  static const Color red = Color(0xFFB42318);
  static const Color unavailableBg = Color(0xFFFFF4D6);
  static const Color unavailableText = Color(0xFF7A5200);
}

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  static const Color navy = _CartColors.navy;
  static const Color gold = _CartColors.gold;
  static const Color pageBg = _CartColors.white;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final Set<String> _selectedIds = <String>{};
  bool _bulkActionMode = false;
  bool _checkingOptions = false;
  late final VoidCallback _stopCartListener;

  @override
  void initState() {
    super.initState();
    final cart = CartController.instance;
    var buyer = cart.buyerId;
    _stopCartListener = cart.addListener(() {
      if (buyer == cart.buyerId) return;
      if (buyer != null && mounted) {
        ScaffoldMessenger.maybeOf(context)?.removeCurrentSnackBar();
      }
      buyer = cart.buyerId;
      _selectedIds.clear();
      _bulkActionMode = false;
    });
    unawaited(cart.load());
  }

  @override
  void dispose() {
    _stopCartListener();
    super.dispose();
  }

  static bool _isAvailable(CartItem item) =>
      item.maxQuantity == null || item.maxQuantity! > 0;

  bool _isSelected(CartItem item) =>
      _isAvailable(item) && _selectedIds.contains(item.id);

  void _toggleItemSelected(CartItem item) {
    if (!_isAvailable(item)) return;
    setState(() {
      if (_selectedIds.contains(item.id)) {
        _selectedIds.remove(item.id);
      } else {
        _selectedIds.add(item.id);
      }
    });
  }

  void _toggleSellerSelected(List<CartItem> group) {
    final available = group.where(_isAvailable).toList();
    if (available.isEmpty) return;
    final allSelected = available.every((i) => _selectedIds.contains(i.id));
    setState(() {
      if (allSelected) {
        _selectedIds.removeAll(available.map((i) => i.id));
      } else {
        _selectedIds.addAll(available.map((i) => i.id));
      }
    });
  }

  void _toggleSelectAll(List<CartItem> availableItems) {
    if (availableItems.isEmpty) return;
    final allSelected = availableItems.every(
      (i) => _selectedIds.contains(i.id),
    );
    setState(() {
      _bulkActionMode = true;
      if (allSelected) {
        _selectedIds.clear();
      } else {
        _selectedIds.addAll(availableItems.map((i) => i.id));
      }
    });
  }

  Future<void> _moveSelectedToFavorites(List<CartItem> selectedItems) async {
    if (selectedItems.isEmpty) return;
    final buyer = CartController.instance.buyerId;
    await FavoritesController.instance.load();
    for (final item in selectedItems) {
      if (buyer != CartController.instance.buyerId) return;
      final key = favoriteKeyForProduct(
        id: item.productId,
        name: item.productName,
      );
      if (!FavoritesController.instance.isFavorite(key)) {
        await FavoritesController.instance.toggle(key);
      }
      if (buyer != CartController.instance.buyerId) return;
      _selectedIds.remove(item.id);
      await CartController.instance.removeItem(item.id);
    }
    if (!mounted) return;
    setState(() => _bulkActionMode = false);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: _CartColors.navy,
        content: Text(
          'Moved ${selectedItems.length} item${selectedItems.length == 1 ? '' : 's'} to Favorites',
          style: const TextStyle(color: _CartColors.white),
        ),
      ),
    );
  }

  Future<void> _deleteSelected(List<CartItem> selectedItems) async {
    if (selectedItems.isEmpty) return;
    final buyer = CartController.instance.buyerId;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _CartColors.white,
        title: const Text(
          'Delete Selected Items?',
          style: TextStyle(
            color: _CartColors.navy,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Text(
          'Remove ${selectedItems.length} item${selectedItems.length == 1 ? '' : 's'} from your cart?',
          style: const TextStyle(color: _CartColors.ink, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: _CartColors.navy),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Delete',
              style: TextStyle(
                color: _CartColors.red,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    for (final item in selectedItems) {
      if (buyer != CartController.instance.buyerId) return;
      _selectedIds.remove(item.id);
      await CartController.instance.removeItem(item.id);
    }
    if (mounted) {
      setState(() => _bulkActionMode = false);
    }
  }

  static String _sellerKey(CartItem item) {
    final ref = (item.sellerRef ?? '').trim();
    if (ref.isNotEmpty) return 'ref:$ref';
    final name = item.sellerName.trim().toLowerCase();
    return name.isEmpty ? 'default' : 'name:$name';
  }

  static List<List<CartItem>> _groupBySeller(List<CartItem> items) {
    final groups = <String, List<CartItem>>{};
    for (final item in items) {
      groups.putIfAbsent(_sellerKey(item), () => <CartItem>[]).add(item);
    }
    return groups.values.toList(growable: false);
  }

  void _showCartMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // A cart line contains only the chosen options, not the full seller menu.
  Future<void> _openProduct(CartItem item) async {
    if (_checkingOptions) return;
    try {
      final products = await ProductService.fetchApproved(
        includeOutOfStock: true,
      );
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final product = products.where((p) => p.id == item.productId).firstOrNull;
      if (product == null) {
        _showCartMessage('This product is no longer available.');
        return;
      }
      await openMarketplaceProduct(context, product);
    } on ProductLoadException catch (error) {
      _showCartMessage(error.message);
    }
  }

  Future<bool> _completeMissingOptions(List<CartItem> selected) async {
    final unchecked = selected.where((line) => line.needsOptionCheck).toList();
    if (unchecked.isEmpty) return true;
    setState(() => _checkingOptions = true);
    try {
      final catalog = <int, ProductItem>{
        for (final product in await ProductService.fetchApproved(
          includeOutOfStock: true,
        ))
          if (product.id != null) product.id!: product,
      };
      for (final line in unchecked) {
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) return false;
        final product = catalog[line.productId];
        if (product == null || !product.isPurchasable) {
          _showCartMessage(
            '${line.productName} is unavailable. Review your cart.',
          );
          return false;
        }
        final config = product.customization;
        if (!config.hasOptions ||
            !config.groups.any((group) => group.required)) {
          continue;
        }
        final choice = await showProductOptionSheet(
          context,
          product,
          quantity: line.quantity,
          updatingCart: true,
        );
        if (!mounted || choice == null) return false;
        final cart = CartController.instance;
        final previousCount = cart.lineCount;
        final updated = await cart.completeOptions(line, product, choice);
        if (!mounted) return false;
        setState(() {
          _selectedIds.remove(line.id);
          _selectedIds.add(updated.id);
        });
        if (cart.lineCount < previousCount) {
          _showCartMessage(
            'Matching items combined. Review your cart before checkout.',
          );
          return false;
        }
        if (updated.quantity != line.quantity) {
          _showCartMessage(
            'Quantity updated. Review your cart before checkout.',
          );
          return false;
        }
      }
      return true;
    } on ProductLoadException catch (error) {
      _showCartMessage(error.message);
      return false;
    } catch (_) {
      _showCartMessage('Could not update your options. Please try again.');
      return false;
    } finally {
      if (mounted) setState(() => _checkingOptions = false);
    }
  }

  Future<void> _checkoutSelected(List<CartItem> selectedItems) async {
    if (selectedItems.isEmpty || _checkingOptions) return;
    final buyer = CartController.instance.buyerId;
    if (!await _completeMissingOptions(selectedItems) || !mounted) return;
    if (buyer == null || buyer != CartController.instance.buyerId) return;
    selectedItems = CartController.instance.items.where(_isSelected).toList();
    if (selectedItems.isEmpty) return;

    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _CartBulkCheckoutScreen(items: selectedItems),
      ),
    );

    if (mounted) {
      _selectedIds.retainAll(
        CartController.instance.items.map((item) => item.id),
      );
    }
  }

  Future<void> _handleRemoveItem(
    CartItem item, {
    required bool isLastInSellerGroup,
  }) async {
    final cart = CartController.instance;
    final buyer = cart.buyerId;
    if (isLastInSellerGroup) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: _CartColors.white,
          title: const Text(
            'Remove Item?',
            style: TextStyle(
              color: _CartColors.navy,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          content: Text(
            'Remove ${item.productName} from your cart?',
            style: const TextStyle(color: _CartColors.ink, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text(
                'Cancel',
                style: TextStyle(color: _CartColors.navy),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(
                'Remove',
                style: TextStyle(
                  color: _CartColors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || buyer != cart.buyerId) return;
      await cart.removeItem(item.id);
      return;
    }

    final previousIndex = cart.items.indexWhere(
      (existing) => existing.id == item.id,
    );
    await cart.removeItem(item.id);
    if (!mounted || buyer != cart.buyerId) return;
    AddToCartFeedback.showNotice(
      context,
      'Removed ${item.productName}',
      onUndo: () {
        if (buyer != cart.buyerId) return;
        unawaited(
          cart.restoreItem(
            item,
            index: previousIndex >= 0 ? previousIndex : null,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _CartColors.white,
      appBar: AppBar(
        backgroundColor: _CartColors.white,
        foregroundColor: _CartColors.navy,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: const BackButton(color: _CartColors.navy),
        title: GetBuilder<CartController>(
          init: CartController.instance,
          global: false,
          autoRemove: false,
          builder: (_) => Text(
            'My Cart (${CartController.instance.itemCount})',
            style: const TextStyle(
              color: _CartColors.navy,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        actions: [
          GetBuilder<CartController>(
            init: CartController.instance,
            global: false,
            autoRemove: false,
            builder: (_) {
              final items = CartController.instance.items;
              if (items.isEmpty) {
                return const SizedBox.shrink();
              }
              final availableItems = items.where(_isAvailable).toList();
              final allSelected =
                  availableItems.isNotEmpty &&
                  availableItems.every(_isSelected);
              return TextButton(
                onPressed: availableItems.isNotEmpty
                    ? () => _toggleSelectAll(availableItems)
                    : null,
                child: Text(
                  allSelected ? 'Deselect All' : 'Select All',
                  style: const TextStyle(
                    color: _CartColors.navy,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: GetBuilder<CartController>(
        init: CartController.instance,
        global: false,
        autoRemove: false,
        builder: (_) {
          final items = CartController.instance.items;
          if (items.isEmpty) return const _EmptyCartView();

          final groups = _groupBySeller(items);
          final availableItems = items.where(_isAvailable).toList();
          final selectedItems = availableItems.where(_isSelected).toList();
          final allSelected =
              availableItems.isNotEmpty &&
              selectedItems.length == availableItems.length;
          final selectedTotal = selectedItems.fold<double>(
            0,
            (sum, item) => sum + item.totalPrice,
          );

          return AbsorbPointer(
            absorbing: _checkingOptions,
            child: Column(
              children: [
                if (_checkingOptions)
                  const LinearProgressIndicator(minHeight: 2),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: groups.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final group = groups[index];
                      return _SellerCartGroupCard(
                        items: group,
                        isAvailable: _isAvailable,
                        isSelected: _isSelected,
                        onToggleSeller: () => _toggleSellerSelected(group),
                        onToggleItem: _toggleItemSelected,
                        onOpenProduct: _openProduct,
                        onQuantityChanged: (item, qty) => CartController
                            .instance
                            .updateQuantity(item.id, qty),
                        onRemove: (item) => _handleRemoveItem(
                          item,
                          isLastInSellerGroup: group.length == 1,
                        ),
                      );
                    },
                  ),
                ),
                _CartSummaryBar(
                  total: selectedTotal,
                  allSelected: allSelected,
                  bulkActionMode: _bulkActionMode,
                  onCheckout: selectedItems.isNotEmpty
                      ? () => _checkoutSelected(selectedItems)
                      : null,
                  onMoveToFavorites: selectedItems.isNotEmpty
                      ? () => _moveSelectedToFavorites(selectedItems)
                      : null,
                  onDeleteSelected: selectedItems.isNotEmpty
                      ? () => _deleteSelected(selectedItems)
                      : null,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _EmptyCartView extends StatelessWidget {
  const _EmptyCartView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: _CartColors.lightNavy,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Iconsax.shopping_cart_copy,
                size: 20,
                color: _CartColors.navy,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Your Cart Is Empty',
              style: TextStyle(
                color: _CartColors.navy,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Add products from the marketplace to see them here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _CartColors.ink,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: _CartColors.navy,
                foregroundColor: _CartColors.white,
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Browse Products',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SellerCartGroupCard extends StatelessWidget {
  const _SellerCartGroupCard({
    required this.items,
    required this.isAvailable,
    required this.isSelected,
    required this.onToggleSeller,
    required this.onToggleItem,
    required this.onOpenProduct,
    required this.onQuantityChanged,
    required this.onRemove,
  });

  final List<CartItem> items;
  final bool Function(CartItem) isAvailable;
  final bool Function(CartItem) isSelected;
  final VoidCallback onToggleSeller;
  final ValueChanged<CartItem> onToggleItem;
  final ValueChanged<CartItem> onOpenProduct;
  final void Function(CartItem item, int qty) onQuantityChanged;
  final ValueChanged<CartItem> onRemove;

  @override
  Widget build(BuildContext context) {
    final sellerName = items.first.sellerName.trim().isEmpty
        ? 'Campus Marketplace'
        : items.first.sellerName.trim();
    final availableItems = items.where(isAvailable).toList();
    final allSellerSelected =
        availableItems.isNotEmpty && availableItems.every(isSelected);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _CartColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _CartColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _CartCheckbox(
                value: allSellerSelected,
                enabled: availableItems.isNotEmpty,
                semanticLabel: 'Select all from $sellerName',
                onChanged: (_) => onToggleSeller(),
              ),
              const SizedBox(width: 4),
              const Icon(Iconsax.shop_copy, size: 18, color: _CartColors.navy),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  sellerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _CartColors.navy,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 20,
                thickness: 1,
                color: _CartColors.border,
              ),
            _CartItemRow(
              item: items[i],
              available: isAvailable(items[i]),
              selected: isSelected(items[i]),
              onToggleSelected: () => onToggleItem(items[i]),
              onOpenProduct: () => onOpenProduct(items[i]),
              onQuantityChanged: (qty) => onQuantityChanged(items[i], qty),
              onRemove: () => onRemove(items[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _CartCheckbox extends StatelessWidget {
  const _CartCheckbox({
    required this.value,
    required this.enabled,
    required this.semanticLabel,
    required this.onChanged,
  });

  final bool value;
  final bool enabled;
  final String semanticLabel;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      checked: value,
      child: SizedBox(
        width: 40,
        height: 40,
        child: Checkbox(
          value: value,
          onChanged: enabled ? onChanged : null,
          activeColor: _CartColors.navy,
          checkColor: _CartColors.white,
          side: BorderSide(
            color: enabled ? _CartColors.navy : _CartColors.border,
            width: 1.5,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
  }
}

class _CartItemRow extends StatelessWidget {
  const _CartItemRow({
    required this.item,
    required this.available,
    required this.selected,
    required this.onToggleSelected,
    required this.onOpenProduct,
    required this.onQuantityChanged,
    required this.onRemove,
  });

  final CartItem item;
  final bool available;
  final bool selected;
  final VoidCallback onToggleSelected;
  final VoidCallback onOpenProduct;
  final ValueChanged<int> onQuantityChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final lines = [
      ...formatCustomizationLines(
        item.selections,
        addonGroups: item.addonGroups,
      ),
    ];
    if (lines.isEmpty && item.summary.isNotEmpty) {
      lines.add(item.summary.replaceAll(RegExp(r'\+\x50(?=\d)'), '+\u20b1'));
    }
    final variantText = lines.join(' \u00b7 ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 16, right: 4),
              child: _CartCheckbox(
                value: selected,
                enabled: available,
                semanticLabel: 'Select ${item.productName}',
                onChanged: (_) => onToggleSelected(),
              ),
            ),
            GestureDetector(
              onTap: onOpenProduct,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: ProductImage(imageUrl: item.imageUrl),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: onOpenProduct,
                          child: Text(
                            item.productName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _CartColors.navy,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: onRemove,
                        icon: const Icon(Iconsax.trash_copy, size: 20),
                        color: _CartColors.red,
                        tooltip: 'Remove',
                        alignment: Alignment.topRight,
                        style: IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(24, 24),
                        ),
                      ),
                    ],
                  ),
                  if (!available) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _CartColors.unavailableBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'Unavailable',
                        style: TextStyle(
                          color: _CartColors.unavailableText,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  if (variantText.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      variantText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _CartColors.ink,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  SizedBox(
                    height: variantText.isNotEmpty || !available ? 6 : 2,
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item.unitPriceLabel,
                          style: const TextStyle(
                            color: _CartColors.ink,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _CartQuantityStepper(
                        quantity: item.quantity,
                        maxQuantity: item.maxQuantity,
                        onMinus: () {
                          if (item.quantity > 1) {
                            onQuantityChanged(item.quantity - 1);
                          }
                        },
                        onPlus: () => onQuantityChanged(item.quantity + 1),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Spacer(),
            Text(
              item.totalPriceLabel,
              style: const TextStyle(
                color: _CartColors.navy,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CartQuantityStepper extends StatelessWidget {
  const _CartQuantityStepper({
    required this.quantity,
    required this.onMinus,
    required this.onPlus,
    this.maxQuantity,
  });

  final int quantity;
  final int? maxQuantity;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  void _showMaxSnackBar(BuildContext context) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: _CartColors.navy,
        content: Text(
          'Only $maxQuantity left in stock.',
          style: const TextStyle(color: _CartColors.white),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final atMax = maxQuantity != null && quantity >= maxQuantity!;
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: _CartColors.lightNavy,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepperButton(
            icon: LucideIcons.minus,
            label: 'Decrease quantity',
            onTap: onMinus,
          ),
          SizedBox(
            width: 24,
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _CartColors.navy,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          _StepperButton(
            icon: LucideIcons.plus,
            label: 'Increase quantity',
            chipColor: atMax ? _CartColors.border : null,
            onTap: atMax ? () => _showMaxSnackBar(context) : onPlus,
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.chipColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? chipColor;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 32, minHeight: 34),
        child: Center(
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(color: chipColor, shape: BoxShape.circle),
            child: Icon(icon, size: 15, color: _CartColors.navy),
          ),
        ),
      ),
    ),
  );
}

class _CartSummaryBar extends StatelessWidget {
  const _CartSummaryBar({
    required this.total,
    required this.allSelected,
    required this.bulkActionMode,
    required this.onCheckout,
    required this.onMoveToFavorites,
    required this.onDeleteSelected,
  });

  final double total;
  final bool allSelected;
  final bool bulkActionMode;
  final VoidCallback? onCheckout;
  final VoidCallback? onMoveToFavorites;
  final VoidCallback? onDeleteSelected;

  @override
  Widget build(BuildContext context) {
    final amount = '₱${total.toStringAsFixed(2)}';
    final checkoutLabel = allSelected
        ? 'Checkout All ($amount)'
        : 'Checkout ($amount)';
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: const BoxDecoration(
        color: _CartColors.white,
        border: Border(top: BorderSide(color: _CartColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: bulkActionMode
            ? Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: OutlinedButton(
                        onPressed: onMoveToFavorites,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _CartColors.navy,
                          side: BorderSide(
                            color: onMoveToFavorites != null
                                ? _CartColors.navy
                                : _CartColors.border,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Move to Favorites',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: onDeleteSelected,
                        style: FilledButton.styleFrom(
                          backgroundColor: _CartColors.red,
                          foregroundColor: _CartColors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Delete',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Total',
                        style: TextStyle(
                          color: _CartColors.navy,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        amount,
                        style: const TextStyle(
                          color: _CartColors.navy,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: onCheckout,
                      style: FilledButton.styleFrom(
                        backgroundColor: _CartColors.navy,
                        foregroundColor: _CartColors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        checkoutLabel,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _CartBulkCheckoutScreen extends StatefulWidget {
  const _CartBulkCheckoutScreen({required this.items});

  final List<CartItem> items;

  @override
  State<_CartBulkCheckoutScreen> createState() =>
      _CartBulkCheckoutScreenState();
}

class _CartBulkCheckoutScreenState extends State<_CartBulkCheckoutScreen> {
  final _buyerId = CartController.instance.buyerId;
  late final _CartBulkCheckoutScreenController _screen =
      _CartBulkCheckoutScreenController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<_CartBulkCheckoutScreenController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );

  final _validation = CheckoutQuoteController();

  // An item's submit could not be confirmed (timeout / dropped connection).

  // Once any attempt was uncertain, keep the per-item keys for retries.

  // A definite failure (nothing created for that item), shown inline.

  final _sellerMessageController = TextEditingController();

  double get _subtotal => _validation.ready
      ? _validation.subtotal
      : _screen._items.fold(0, (sum, item) => sum + item.totalPrice);

  @override
  void initState() {
    super.initState();
    _validation.addListener(_quoteChanged);
    _refreshQuote();
  }

  void _quoteChanged() {
    if (!mounted || _buyerId != CartController.instance.buyerId) return;
    var clamped = false;
    final message = _validation.error;
    _screen.change(() {
      for (var i = 0; i < _screen._items.length; i++) {
        final available =
            _validation.availableQuantities[_screen._items[i].productId] ??
            (_validation.ready
                ? int.tryParse('${_validation.quotes[i]['available']}')
                : null);
        if (available == null || available < 0) continue;
        final item = _screen._items[i];
        final quantity = available > 0 && item.quantity > available
            ? available
            : item.quantity;
        clamped |= quantity != item.quantity;
        _screen._items[i] = item.copyWith(
          quantity: quantity,
          maxQuantity: available,
        );
        unawaited(CartController.instance.updateStockLimit(item.id, available));
      }
    });
    if (clamped) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (message != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(message)));
        }
        _refreshQuote();
      });
    }
  }

  void _refreshQuote() => _validation.refreshQuotes(
    _screen._items
        .map(
          (item) => <String, dynamic>{
            'product_id': item.productId,
            'quantity': item.quantity,
            'customization': item.buySelection.customizationPayload,
          },
        )
        .toList(),
  );

  @override
  void dispose() {
    _screen.onDelete();
    _validation.dispose();
    _sellerMessageController.dispose();
    super.dispose();
  }

  List<OrderSummaryLineItem> get _summaryItems => _screen._items
      .map(
        (item) => OrderSummaryLineItem(
          productName: item.productName,
          imageUrl: item.imageUrl,
          quantity: item.quantity,
          unitPrice: _validation.ready
              ? double.parse(
                  '${_validation.quotes[_screen._items.indexOf(item)]['unit_price']}',
                )
              : item.unitPrice,
          sellerName: item.sellerName,
          sellerRef: item.sellerRef,
          pickupSpot: item.pickupSpot,
          selections: item.buySelection.selections,
          maxQuantity: item.maxQuantity,
          addonGroups: item.addonGroups,
        ),
      )
      .toList(growable: false);

  void _updateItemQuantity(int index, int newQty) {
    if (newQty < 1 ||
        index >= _screen._items.length ||
        _screen._isPlacing ||
        _screen._submittedOrders.isNotEmpty) {
      return;
    }
    final max = _screen._items[index].maxQuantity;
    if (max != null && newQty > max) return;
    _screen.change(() {
      _screen._items[index] = _screen._items[index].copyWith(quantity: newQty);
    });
    _refreshQuote();
  }

  Future<void> _placeAllOrders() async {
    if (_screen._isPlacing || _screen._showPlacedOrders) return;
    if (_screen._submittedOrders.isEmpty &&
        _screen._fulfillmentMethod == 'seller_delivery' &&
        !CheckoutQuoteController.validLocation(_screen._deliveryDestination)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Enter a meet-up spot')));
      return;
    }
    if (_screen._submittedOrders.isEmpty &&
        !_validation.canSubmit(
          _screen._fulfillmentMethod,
          _screen._deliveryDestination,
        )) {
      return;
    }
    _screen.change(() {
      _screen._isPlacing = true;
      _screen._submitError = null;
    });
    final user = await SessionController.instance.loadUser();
    if (!mounted) return;
    if (_buyerId == null ||
        _buyerId != user?.id ||
        _buyerId != CartController.instance.buyerId) {
      Navigator.of(context).pop();
      return;
    }
    for (var index = 0; index < _screen._items.length; index++) {
      final item = _screen._items[index];
      _screen._submittedOrders.putIfAbsent(
        index,
        () => {
          'fulfillment_method': _screen._fulfillmentMethod,
          'payment_method': _screen._fulfillmentMethod == 'pickup'
              ? 'cash_on_pickup'
              : 'cash_on_delivery',
          'expected_unit_price': _validation.quotes[index]['unit_price'],
          'delivery_destination':
              _screen._fulfillmentMethod == 'seller_delivery'
              ? _screen._deliveryDestination.trim()
              : '',
          'product_id': item.productId,
          'product_name': item.productName,
          'category': item.category,
          'buyer_user_id': user?.id,
          'buyer_name': user?.fullName ?? user?.studentId ?? '',
          'buyer_email': user?.email ?? '',
          'seller_name': item.sellerName,
          'seller_contact': item.sellerContact,
          'message_to_seller': _sellerMessageController.text.trim(),
          'option': item.summary,
          'customization': item.buySelection.customizationPayload,
          'quantity': item.quantity,
          'unit_price': double.parse(
            '${_validation.quotes[index]['unit_price']}',
          ),
          'total_price': double.parse('${_validation.quotes[index]['total']}'),
          'image_url': item.imageUrl,
        },
      );
    }
    final purchasedIds = {for (final item in _screen._items) item.id};
    final result = await OrderService.submitCart(
      items: _screen._submittedOrders.values.toList(growable: false),
      operationKey: _screen._checkoutKey,
    );
    if (result.orders.isNotEmpty) {
      await CartController.instance.removePurchased(
        purchasedIds,
        buyerId: _buyerId,
      );
    }
    if (!mounted || _buyerId != CartController.instance.buyerId) return;
    if (result.orders.isEmpty) {
      _screen.change(() {
        _screen._isPlacing = false;
        _screen._showUncertain = result.uncertain;
        _screen._submitError = result.message;
        if (!result.uncertain) {
          _screen._submittedOrders.clear();
          _screen._checkoutKey = OrderService.requestKey();
        }
      });
      if (!result.uncertain) _refreshQuote();
      return;
    }
    for (var index = 0; index < result.orders.length; index++) {
      final order = result.orders[index];
      _screen._placedOrders[index] = order;
      if (_screen._fulfillmentMethod == 'seller_delivery') {
        final reference = '${order['seller_ref'] ?? ''}'.trim();
        if (reference.isEmpty) _screen._chatNoticeNeeded = true;
        unawaited(_afterConfirmedMeetup(order, index));
      }
    }
    _screen.change(() {
      _screen._isPlacing = false;
      _screen._showUncertain = false;
      _screen._showPlacedOrders = true;
    });
  }

  void _continueShopping() => Navigator.of(context).pop();

  void _viewOrder() => Navigator.of(context).pushReplacement(
    MaterialPageRoute(builder: (_) => const ProfileOrdersPage()),
  );

  void _checkPurchases() => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const ProfileOrdersPage()));

  Future<void> _afterConfirmedMeetup(
    Map<String, dynamic> order,
    int index,
  ) async {
    try {
      final user = await SessionController.instance.loadUser();
      if (user != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'last_meetup_spot_${user.id}',
          _screen._deliveryDestination.trim(),
        );
      }
    } catch (_) {
      /* Preference storage is independent of an accepted order. */
    }
    final sent = await MeetupMessageService.sendMeetupMessage(
      sellerRef: '${order['seller_ref'] ?? ''}',
      sellerName: '${order['seller_name'] ?? _screen._items[index].sellerName}',
      orderId: int.tryParse('${order['id']}') ?? 0,
      firstItemName: _screen._items[index].productName,
      spot: _screen._deliveryDestination.trim(),
      note: _screen._meetupMessage,
    );
    if (!sent && mounted) {
      _screen.change(() => _screen._chatNoticeNeeded = true);
    }
  }

  Widget _buildView(BuildContext context) {
    final showResult = _screen._showPlacedOrders || _screen._showUncertain;
    return PopScope(
      canPop: !showResult,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_screen._showPlacedOrders) {
          _continueShopping();
        } else if (_screen._showUncertain && !_screen._isPlacing) {
          // Back to the locked checkout; Place Order retries the same keys.
          _screen.change(() => _screen._showUncertain = false);
        }
      },
      child: Scaffold(
        backgroundColor: showResult
            ? OrderSummaryConstants.pageBg
            : OrderSummaryConstants.checkoutBg,
        appBar: showResult
            ? null
            : buildCheckoutAppBar(
                context,
                itemCount: _screen._items.fold<int>(
                  0,
                  (sum, item) => sum + item.quantity,
                ),
              ),
        body: Theme(
          data: Theme.of(context).copyWith(
            textTheme: AppTypography.textTheme(Theme.of(context).textTheme),
          ),
          child: _screen._showPlacedOrders
              ? OrderPlacedView(
                  orders: [
                    for (final index
                        in _screen._placedOrders.keys.toList()..sort())
                      _screen._placedOrders[index]!,
                  ],
                  items: _summaryItems,
                  fallbackTotal: _subtotal,
                  fulfillmentMethod: _screen._fulfillmentMethod,
                  destination: _screen._deliveryDestination,
                  notice: _screen._chatNoticeNeeded
                      ? 'Message the seller from your order to share details.'
                      : null,
                  onViewOrder: _viewOrder,
                  onContinueShopping: _continueShopping,
                )
              : _screen._showUncertain
              ? OrderUncertainView(
                  retrying: _screen._isPlacing,
                  detail: _screen._submitError,
                  onCheckPurchases: _checkPurchases,
                  onTryAgain: _placeAllOrders,
                )
              : SafeArea(
                  top: false,
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.zero,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            children: [
                              const CheckoutBuyerDetails(),
                              OrderSummaryCard(
                                locked:
                                    _screen._isPlacing ||
                                    _screen._submittedOrders.isNotEmpty,
                                deliverySupported:
                                    _validation.deliverySupported,
                                validation: _validation,
                                onRetryValidation: _refreshQuote,
                                showCheckoutHeader: true,
                                items: _summaryItems,
                                subtotal: _subtotal,
                                sellerMessageController:
                                    _sellerMessageController,
                                onQuantityChanged: _updateItemQuantity,
                                onMeetupMessageChanged: (value) =>
                                    _screen._meetupMessage = value,
                                onFulfillmentChanged: (method, destination) {
                                  _screen.change(() {
                                    _screen._fulfillmentMethod = method;
                                    _screen._deliveryDestination = destination;
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                        CheckoutPlaceOrderBar(
                          subtotal: _subtotal,
                          fulfillmentMethod: _screen._fulfillmentMethod,
                          isLoading: _screen._isPlacing,
                          checking: _validation.loading,
                          errorMessage: _screen._submitError,
                          onPressed:
                              _screen._submittedOrders.isNotEmpty ||
                                  _validation.ready
                              ? _placeAllOrders
                              : null,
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
