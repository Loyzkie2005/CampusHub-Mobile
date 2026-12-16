import 'package:get/get.dart';
import 'controller_registry.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/cart_item.dart';
import '../models/product_customization.dart';
import '../models/product_item.dart';
import '../services/product_service.dart';
import '../services/product_ownership.dart';
import '../services/buyer_recommendation_signals.dart';
import '../session/session_service.dart';
import '../widgets/add_to_cart_feedback.dart';
import '../widgets/marketplace/product_option_sheet.dart';

class CartController extends GetxController {
  CartController();

  static CartController get instance => permanentController(CartController.new);

  /// Attach to the app-bar cart icon for badge positioning.
  static final GlobalKey cartIconKey = GlobalKey();

  // The old device-wide list has no buyer ID. Never assign it to a login.
  static String _storageKey(int buyerId) =>
      'campushub_cart_items:mobile:$buyerId';

  final List<CartItem> _items = [];
  SharedPreferences? _preferences;
  int? _buyerId;
  int _generation = 0;
  int? get buyerId => _buyerId;

  List<CartItem> get items => List.unmodifiable(_items);

  int get lineCount => _items.length;

  int get itemCount => _items.fold(0, (sum, item) => sum + item.quantity);

  double get subtotal => _items.fold(0, (sum, item) => sum + item.totalPrice);

  bool get isEmpty => _items.isEmpty;

  Future<void> load() async {
    final generation = _generation;
    final prefs = await SharedPreferences.getInstance();
    final viewer = await authenticatedProductViewer();
    if (generation == _generation) selectAccount(viewer, prefs);
  }

  /// Switch the badge, visible rows and write destination together.
  void selectAccount(int? userId, SharedPreferences prefs) {
    final id = userId != null && userId > 0 ? userId : null;
    if (_buyerId == id && identical(_preferences, prefs)) return;
    _generation++;
    _buyerId = id;
    _preferences = prefs;
    _items.clear();
    if (id != null) {
      final raw = prefs.getString(_storageKey(id)) ?? '[]';
      // Legacy display summaries can resolve to the same selection identity.
      final canonical = <String, CartItem>{};
      for (final item in CartItem.decodeList(raw)) {
        if (ownsProduct(id, sellerRef: item.sellerRef) == true) continue;
        final previous = canonical[item.id];
        canonical[item.id] = previous == null
            ? item
            : previous.copyWith(
                quantity: previous.quantity + item.quantity,
                maxQuantity: previous.maxQuantity ?? item.maxQuantity,
                addonGroups: {...previous.addonGroups, ...item.addonGroups},
              );
      }
      _items.addAll(canonical.values);
    }
    update();
  }

  Future<void> quickAdd({
    required BuildContext context,
    required ProductItem product,
  }) async {
    if (!product.isPurchasable) return;
    final generation = _generation;

    final selection = product.customization.hasOptions
        ? await showProductOptionSheet(context, product)
        : BuySelection(
            quantity: 1,
            selections: const [],
            summary: '',
            unitPrice: product.basePrice,
            maxQuantity: product.stock,
          );
    if (selection == null || !context.mounted || generation != _generation) {
      return;
    }

    try {
      final added = await addFromProduct(
        productId: product.id,
        productName: product.name,
        imageUrl: product.imageUrl,
        category: product.category,
        sellerName: product.seller,
        sellerContact: product.sellerContact,
        sellerRef: product.sellerRef,
        pickupSpot: product.pickupSpot,
        basePrice: product.optionBasePrice,
        selection: selection,
      );
      if (!added) {
        if (context.mounted) {
          AddToCartFeedback.alreadyInCart(context, product.name);
        }
        return;
      }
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

  /// Replace an old optionless line in place. Never add a second copy on retry.
  Future<CartItem> completeOptions(
    CartItem original,
    ProductItem product,
    BuySelection selection,
  ) async {
    final buyer = _buyerId;
    final generation = _generation;
    if (buyer == null ||
        ownsProduct(buyer, sellerRef: product.sellerRef) == true ||
        !original.needsOptionCheck ||
        product.id != original.productId ||
        !product.isPurchasable ||
        selection.quantity < 1) {
      throw StateError('Invalid cart update');
    }
    await ProductService.ensureBuyerIntent(product.id, 'cart');
    final index = _items.indexOf(original);
    if (generation != _generation || index < 0) {
      throw StateError('Cart changed');
    }
    var updated = CartItem.fromProduct(
      productId: product.id,
      productName: product.name,
      imageUrl: product.imageUrl,
      category: product.category,
      sellerName: product.seller,
      sellerContact: product.sellerContact,
      sellerRef: product.sellerRef,
      pickupSpot: product.pickupSpot,
      basePrice: product.optionBasePrice,
      selection: selection,
    );
    final duplicate = _items.indexWhere((item) => item.id == updated.id);
    final next = [..._items];
    if (duplicate >= 0 && duplicate != index) {
      final combined = updated.quantity + next[duplicate].quantity;
      final limit = updated.maxQuantity;
      updated = updated.copyWith(
        quantity: limit != null && combined > limit ? limit : combined,
      );
      next[duplicate] = updated;
      next.removeAt(index);
    } else {
      next[index] = updated;
    }
    if (!await _preferences!.setString(
      _storageKey(buyer),
      CartItem.encodeList(next),
    )) {
      throw StateError('Could not save the cart');
    }
    if (generation != _generation) throw StateError('Cart changed');
    _items
      ..clear()
      ..addAll(next);
    update();
    return updated;
  }

  /// Returns false for a repeated product with exactly the same options.
  Future<bool> addFromProduct({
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
    final startingBuyer = _buyerId;
    await load();
    final buyerId = _buyerId;
    final generation = _generation;
    if (startingBuyer != null && startingBuyer != buyerId) {
      throw StateError('Cart account changed');
    }
    if (buyerId == null) {
      throw const ProductLoadException('Sign in to add to your cart.');
    }
    if (ownsProduct(buyerId, sellerRef: sellerRef) == true) {
      throw const ProductLoadException('You cannot add your own product.');
    }
    await ProductService.ensureBuyerIntent(productId, 'cart');
    if (await authenticatedProductViewer() != buyerId ||
        generation != _generation) {
      throw StateError('Cart account changed');
    }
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
      if (limit != null && limit != existing.maxQuantity) {
        await updateStockLimit(existing.id, limit);
      }
      return false;
    }
    _items.insert(
      0,
      incoming.maxQuantity == null
          ? incoming
          : incoming.copyWith(
              quantity: incoming.quantity.clamp(1, incoming.maxQuantity!),
            ),
    );

    await _persist();
    update();
    if (generation == _generation &&
        productId != null &&
        (await SessionService.loadUser())?.id == buyerId) {
      try {
        await BuyerRecommendationSignals.recordCart(buyerId, productId);
      } catch (_) {}
    }
    return true;
  }

  /// Commit all confirmed lines in one write, independent of route navigation.
  Future<void> removePurchased(Set<String> ids, {required int? buyerId}) async {
    if (buyerId == null || buyerId <= 0) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      // A late confirmation still belongs to the original buyer.
      if (_buyerId != buyerId) {
        final key = _storageKey(buyerId);
        final saved = CartItem.decodeList(prefs.getString(key) ?? '[]');
        final remaining = saved
            .where((item) => !ids.contains(item.id))
            .toList();
        if (remaining.length != saved.length) {
          await prefs.setString(key, CartItem.encodeList(remaining));
        }
        return;
      }
      final before = _items.length;
      _items.removeWhere((item) => ids.contains(item.id));
      if (_items.length == before) return;
      update();
      await _persist();
    } catch (error) {
      // A local storage failure must never prompt another order submission.
      debugPrint('Could not save the cart after checkout: $error');
    }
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

  Future<void> restoreItem(CartItem item, {int? index}) async {
    if (_buyerId == null ||
        ownsProduct(_buyerId, sellerRef: item.sellerRef) == true) {
      return;
    }
    if (_items.any((existing) => existing.id == item.id)) return;
    final target = index == null ? 0 : index.clamp(0, _items.length);
    _items.insert(target, item);
    await _persist();
    update();
  }

  Future<void> clear() async {
    await load();
    _items.clear();
    await _persist();
    update();
  }

  Future<void> _persist() async {
    final buyer = _buyerId;
    if (buyer == null) return;
    await _preferences!.setString(
      _storageKey(buyer),
      CartItem.encodeList(_items),
    );
  }
}
