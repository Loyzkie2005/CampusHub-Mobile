import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_typography.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../models/cart_item.dart';
import '../controllers/cart_controller.dart';
import '../services/order_service.dart';
import '../services/meetup_message_service.dart';
import '../controllers/checkout_quote_controller.dart';
import '../controllers/session_controller.dart';
import '../widgets/order_result_views.dart';
import '../widgets/order_summary_widgets.dart';
import '../widgets/product_image.dart';
import 'checkout_screen.dart';
import 'profile_details_pages.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/cart_screen_controllers.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  static const Color navy = Color(0xFF1A1851);
  static const Color gold = Color(0xFFFCB315);
  static const Color pageBg = Color(0xFFF5F7FB);

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(CartController.instance.load());
  }

  Future<void> _checkoutItem(CartItem item) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          productId: item.productId,
          productName: item.productName,
          basePrice: item.basePrice,
          selection: item.buySelection,
          imageUrl: item.imageUrl,
          category: item.category,
          sellerName: item.sellerName,
          sellerContact: item.sellerContact,
          sellerRef: item.sellerRef,
          pickupSpot: item.pickupSpot,
          onOrderPlaced: () => CartController.instance.removeItem(item.id),
          onStockAdjusted: (stock) =>
              CartController.instance.updateStockLimit(item.id, stock),
        ),
      ),
    );
  }

  Future<void> _checkoutAll() async {
    final items = List<CartItem>.from(CartController.instance.items);
    if (items.isEmpty) return;

    final placed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => _CartBulkCheckoutScreen(items: items)),
    );

    if (placed == true && mounted) {
      await CartController.instance.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CartScreen.pageBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: CartScreen.navy,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Cart',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          GetBuilder<CartController>(
            init: CartController.instance,
            global: false,
            autoRemove: false,
            builder: (controller) {
              if (CartController.instance.isEmpty) {
                return const SizedBox.shrink();
              }
              return TextButton(
                onPressed: () => CartController.instance.clear(),
                child: const Text(
                  'Clear',
                  style: TextStyle(
                    color: Color(0xFFDC2626),
                    fontWeight: FontWeight.w800,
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
        builder: (controller) {
          final items = CartController.instance.items;
          if (items.isEmpty) return const _EmptyCartView();

          return Column(
            children: [
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return _CartItemCard(
                      item: item,
                      onQuantityChanged: (qty) =>
                          CartController.instance.updateQuantity(item.id, qty),
                      onRemove: () =>
                          CartController.instance.removeItem(item.id),
                      onCheckout: () => _checkoutItem(item),
                    );
                  },
                ),
              ),
              _CartSummaryBar(
                subtotal: CartController.instance.subtotal,
                itemCount: CartController.instance.itemCount,
                onCheckoutAll: _checkoutAll,
              ),
            ],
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
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFE6EBF2)),
              ),
              child: const Icon(
                LucideIcons.shoppingBag,
                size: 42,
                color: Color(0xFF94A3B8),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Your cart is empty',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Browse marketplace products and add items to your cart.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF64748B), height: 1.4),
            ),
            const SizedBox(height: 22),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                foregroundColor: CartScreen.navy,
                side: const BorderSide(color: CartScreen.navy),
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Continue Shopping',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartItemCard extends StatelessWidget {
  const _CartItemCard({
    required this.item,
    required this.onQuantityChanged,
    required this.onRemove,
    required this.onCheckout,
  });

  final CartItem item;
  final ValueChanged<int> onQuantityChanged;
  final VoidCallback onRemove;
  final VoidCallback onCheckout;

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
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE6EBF2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: ProductImage(imageUrl: item.imageUrl),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.productName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    if (lines.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      for (final line in lines)
                        Text(
                          line,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF17172A),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      item.unitPriceLabel,
                      style: const TextStyle(
                        color: Color(0xFF1A56DB),
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onRemove,
                icon: const Icon(Icons.delete_outline_rounded),
                color: const Color(0xFFDC2626),
                tooltip: 'Remove',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _CartQuantityStepper(
                quantity: item.quantity,
                maxQuantity: item.maxQuantity,
                onMinus: () => onQuantityChanged(item.quantity - 1),
                onPlus: () => onQuantityChanged(item.quantity + 1),
              ),
              const Spacer(),
              Text(
                item.totalPriceLabel,
                style: const TextStyle(
                  color: Color(0xFF0F172A),
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: onCheckout,
              style: OutlinedButton.styleFrom(
                foregroundColor: CartScreen.navy,
                side: const BorderSide(color: Color(0xFFCBD5E1)),
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Checkout Item',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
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
  final VoidCallback onMinus, onPlus;

  @override
  Widget build(BuildContext context) {
    final atMax = maxQuantity != null && quantity >= maxQuantity!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _StepperButton(icon: LucideIcons.minus, onTap: onMinus),
              SizedBox(
                width: 36,
                child: Text(
                  '$quantity',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
              _StepperButton(
                icon: LucideIcons.plus,
                onTap: atMax ? null : onPlus,
              ),
            ],
          ),
        ),
        if (atMax)
          Text(
            'Max $maxQuantity',
            style: const TextStyle(color: Color(0xFF17172A), fontSize: 12),
          ),
      ],
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: SizedBox(
      width: 34,
      height: 32,
      child: Icon(
        icon,
        size: 16,
        color: const Color(
          0xFF142B47,
        ).withValues(alpha: onTap == null ? .35 : 1),
      ),
    ),
  );
}

class _CartSummaryBar extends StatelessWidget {
  const _CartSummaryBar({
    required this.subtotal,
    required this.itemCount,
    required this.onCheckoutAll,
  });

  final double subtotal;
  final int itemCount;
  final VoidCallback onCheckoutAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE6EBF2))),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(
                  'Subtotal ($itemCount item${itemCount == 1 ? '' : 's'})',
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  '₱${subtotal.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: onCheckoutAll,
                style: ElevatedButton.styleFrom(
                  backgroundColor: CartScreen.navy,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Checkout All',
                  style: TextStyle(fontWeight: FontWeight.w900),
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
    if (!mounted) return;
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

    for (var index = 0; index < _screen._items.length; index++) {
      final item = _screen._items[index];
      _screen._requestKeys.putIfAbsent(index, OrderService.requestKey);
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
    for (var index = 0; index < _screen._items.length; index++) {
      if (_screen._confirmedOrders.contains(index)) continue;
      final result = await OrderService.submitOrder(
        order: _screen._submittedOrders[index]!,
        operationKey: _screen._requestKeys[index],
      );
      if (result.confirmed) {
        _screen._confirmedOrders.add(index);
        if (result.order != null) _screen._placedOrders[index] = result.order!;
        if (_screen._fulfillmentMethod == 'seller_delivery') {
          final reference = '${result.order?['seller_ref'] ?? ''}'.trim();
          if (reference.isEmpty) _screen._chatNoticeNeeded = true;
          // Remember the spot even if this order cannot start a chat.
          unawaited(_afterConfirmedMeetup(result.order!, index));
        }
      } else {
        if (!mounted) return;
        final unlock = !result.uncertain && _screen._confirmedOrders.isEmpty;
        _screen.change(() {
          _screen._isPlacing = false;
          if (result.uncertain) {
            // Keep keys and details: "Try Again" must find any saved order.
            _screen._keysMayHaveOrders = true;
            _screen._showUncertain = true;
          } else {
            _screen._showUncertain = false;
            _screen._submitError = _screen._confirmedOrders.isEmpty
                ? result.message
                : '${_screen._confirmedOrders.length} of ${_screen._items.length} orders '
                      'placed. ${result.message}';
            if (unlock) {
              _screen._submittedOrders.clear();
              // Nothing was created; after an uncertain attempt keep the keys.
              if (!_screen._keysMayHaveOrders) _screen._requestKeys.clear();
            }
          }
        });
        if (unlock) _refreshQuote();
        return;
      }
    }

    if (!mounted) return;
    _screen.change(() {
      _screen._isPlacing = false;
      _screen._showUncertain = false;
      _screen._showPlacedOrders = true;
    });
  }

  void _continueShopping() => Navigator.of(context).pop(true);

  void _viewOrder() => Navigator.of(context).pushReplacement(
    MaterialPageRoute(builder: (_) => const ProfileOrdersPage()),
    result: true,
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
