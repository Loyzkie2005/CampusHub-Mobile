import 'package:get/get.dart';
import 'controller_registry.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/cart_item.dart';
import '../models/product_customization.dart';
import '../models/product_item.dart';
import '../services/product_service.dart';
import '../widgets/add_to_cart_feedback.dart';

class CartController extends GetxController {
  CartController();

  static CartController get instance => permanentController(CartController.new);

  /// Attach to the app-bar cart icon for badge positioning.
  static final GlobalKey cartIconKey = GlobalKey();

  static const String _storageKey = 'campushub_cart_items';

  final List<CartItem> _items = [];
  bool _loaded = false;

  List<CartItem> get items => List.unmodifiable(_items);

  int get lineCount => _items.length;

  int get itemCount => _items.fold(0, (sum, item) => sum + item.quantity);

  double get subtotal => _items.fold(0, (sum, item) => sum + item.totalPrice);

  bool get isEmpty => _items.isEmpty;

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      _items
        ..clear()
        ..addAll(CartItem.decodeList(raw));
      // Legacy display summaries can resolve to the same selection identity.
      final canonical = <String, CartItem>{};
      for (final item in _items) {
        final previous = canonical[item.id];
        canonical[item.id] = previous == null
            ? item
            : previous.copyWith(
                quantity: previous.quantity + item.quantity,
                maxQuantity: previous.maxQuantity ?? item.maxQuantity,
                addonGroups: {...previous.addonGroups, ...item.addonGroups},
              );
      }
      _items
        ..clear()
        ..addAll(canonical.values);
    }
    _loaded = true;
    update();
  }

  Future<void> quickAdd({
    required BuildContext context,
    required ProductItem product,
    BuySelection? selection,
  }) async {
    if (!product.isPurchasable) return;

    final unitPrice = selection?.unitPrice ?? product.basePrice;
    final original = selection;
    final buySelection = BuySelection(
      maxQuantity:
          original?.maxQuantity ??
          maxQuantityForSelections(
            product.customization,
            original?.selections ?? const [],
            product.stock,
          ),
      addonGroups: original?.addonGroups.isNotEmpty == true
          ? original!.addonGroups
          : {
              for (final group in product.customization.groups)
                if (group.isAddon) group.name,
            },
      quantity: original?.quantity ?? 1,
      selections: original?.selections ?? const [],
      summary: original?.summary ?? '',
      unitPrice: unitPrice,
    );

    try {
      await addFromProduct(
        productId: product.id,
        productName: product.name,
        imageUrl: product.imageUrl,
        category: product.category,
        sellerName: product.seller,
        sellerContact: product.sellerContact,
        sellerRef: product.sellerRef,
        pickupSpot: product.pickupSpot,
        basePrice: product.basePrice,
        selection: buySelection,
      );
    } catch (error) {
      // Same centered card, with an alert instead of the check.
      debugPrint('Add to cart failed: $error');
      if (context.mounted) AddToCartFeedback.show(context, success: false);
      return;
    }

    // Shown only after the add succeeded (the card button spins until then).
    if (!context.mounted) return;
    AddToCartFeedback.show(context);
  }

  Future<void> addFromProduct({
    required int? productId,
    required String productName,
    required String imageUrl,
    required String category,
    required String sellerName,
    required String sellerContact,
    String? sellerRef,
    String pickupSpot = '',
    required double basePrice,
    required BuySelection selection,
  }) async {
    await ProductService.ensureBuyerIntent(productId, 'cart');
    await load();
    if (selection.maxQuantity != null && selection.maxQuantity! < 1) {
      throw StateError('This product is unavailable.');
    }
    final incoming = CartItem.fromProduct(
      productId: productId,
      productName: productName,
      imageUrl: imageUrl,
      category: category,
      sellerName: sellerName,
      sellerContact: sellerContact,
      sellerRef: sellerRef,
      pickupSpot: pickupSpot,
      basePrice: basePrice,
      selection: selection,
    );

    final index = _items.indexWhere((item) => item.id == incoming.id);
    if (index >= 0) {
      final existing = _items[index];
      final limit = incoming.maxQuantity ?? existing.maxQuantity;
      if (limit != null && limit < 1) {
        throw StateError('This product is unavailable.');
      }
      _items[index] = existing.copyWith(
        quantity: limit == null
            ? existing.quantity + incoming.quantity
            : (existing.quantity + incoming.quantity).clamp(1, limit),
        maxQuantity: limit,
        addonGroups: incoming.addonGroups.isEmpty
            ? existing.addonGroups
            : incoming.addonGroups,
      );
    } else {
      _items.insert(
        0,
        incoming.maxQuantity == null
            ? incoming
            : incoming.copyWith(
                quantity: incoming.quantity.clamp(1, incoming.maxQuantity!),
              ),
      );
    }

    await _persist();
    update();
  }

  Future<void> updateQuantity(String id, int quantity) async {
    final index = _items.indexWhere((item) => item.id == id);
    if (index < 0) return;
    if (quantity <= 0) {
      await removeItem(id);
      return;
    }
    final limit = _items[index].maxQuantity;
    if (limit == 0) return;
    _items[index] = _items[index].copyWith(
      quantity: limit == null ? quantity : quantity.clamp(1, limit),
    );
    await _persist();
    update();
  }

  /// Accept a fresh server limit without changing saved order payloads.
  Future<void> updateStockLimit(String id, int available) async {
    final index = _items.indexWhere((item) => item.id == id);
    if (index < 0 || available < 0) return;
    final item = _items[index];
    final qty = available > 0 && item.quantity > available
        ? available
        : item.quantity;
    _items[index] = item.copyWith(quantity: qty, maxQuantity: available);
    await _persist();
    update();
  }

  Future<void> removeItem(String id) async {
    _items.removeWhere((item) => item.id == id);
    await _persist();
    update();
  }

  Future<void> clear() async {
    _items.clear();
    await _persist();
    update();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, CartItem.encodeList(_items));
  }
}
