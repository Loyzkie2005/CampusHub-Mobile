import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/product_customization.dart';
import '../models/cart_item.dart';
import '../controllers/cart_controller.dart';
import '../services/order_service.dart';
import '../services/meetup_message_service.dart';
import '../controllers/checkout_quote_controller.dart';
import '../controllers/session_controller.dart';
import '../widgets/order_result_views.dart';
import '../widgets/order_summary_widgets.dart';
import 'profile_details_pages.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/checkout_screen_controllers.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({
    super.key,
    required this.productId,
    required this.productName,
    required this.basePrice,
    required this.selection,
    required this.imageUrl,
    required this.category,
    required this.sellerName,
    required this.sellerContact,
    this.sellerRef,
    this.pickupSpot = '',
    this.onOrderPlaced,
    this.onStockAdjusted,
  });

  final int? productId;
  final String productName;
  final double basePrice;
  final BuySelection selection;
  final String imageUrl;
  final String category;
  final String sellerName;
  final String sellerContact;
  final String? sellerRef;
  final String pickupSpot;
  final VoidCallback? onOrderPlaced;
  final ValueChanged<int>? onStockAdjusted;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  late final CheckoutScreenController _screen = CheckoutScreenController(
    () => widget,
  );

  @override
  Widget build(BuildContext context) => GetBuilder<CheckoutScreenController>(
    init: _screen,
    global: false,
    autoRemove: false,
    builder: (_) => _buildView(context),
  );

  // The last submit could not be confirmed (timeout / dropped connection).

  // Set once any attempt with the current key was uncertain: keep that key.

  // A definite failure (nothing was created), shown inline above Place Order.

  final _sellerMessageController = TextEditingController();

  final _validation = CheckoutQuoteController();

  double get _subtotal => _validation.ready
      ? _validation.subtotal
      : widget.selection.unitPrice * _screen._quantity;

  double get _grandTotal => _subtotal;

  @override
  void initState() {
    super.initState();
    _validation.addListener(_quoteChanged);
    _refreshQuote();
  }

  void _quoteChanged() {
    if (!mounted) return;
    final available =
        _validation.availableQuantities[widget.productId] ??
        (_validation.ready
            ? int.tryParse('${_validation.quotes.first['available']}')
            : null);
    var clamped = false;
    final message = _validation.error;
    _screen.change(() {
      if (available != null && available >= 0) {
        _screen._maxQuantity = available;
        if (available > 0 && _screen._quantity > available) {
          _screen._quantity = available;
          clamped = true;
        }
        widget.onStockAdjusted?.call(available);
      }
      _screen._lineItems = [
        OrderSummaryLineItem(
          productName: widget.productName,
          sellerName: widget.sellerName,
          sellerRef: widget.sellerRef,
          pickupSpot: widget.pickupSpot,
          imageUrl: widget.imageUrl,
          quantity: _screen._quantity,
          unitPrice: _validation.ready
              ? double.parse('${_validation.quotes.first['unit_price']}')
              : widget.selection.unitPrice,
          selections: widget.selection.selections,
          maxQuantity: _screen._maxQuantity,
          addonGroups: widget.selection.addonGroups,
        ),
      ];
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

  void _refreshQuote() => _validation.refreshQuotes([
    {
      'product_id': widget.productId,
      'quantity': _screen._quantity,
      'customization': widget.selection.customizationPayload,
    },
  ]);

  void _updateQuantity(int newQty) {
    if (newQty < 1 ||
        (_screen._maxQuantity != null && newQty > _screen._maxQuantity!) ||
        _screen._isPlacing ||
        _screen._submittedOrder != null) {
      return;
    }
    _screen.change(() {
      _screen._quantity = newQty;
      _screen._lineItems = [
        OrderSummaryLineItem(
          productName: widget.productName,
          sellerName: widget.sellerName,
          sellerRef: widget.sellerRef,
          pickupSpot: widget.pickupSpot,
          imageUrl: widget.imageUrl,
          quantity: newQty,
          unitPrice: widget.selection.unitPrice,
          selections: widget.selection.selections,
          maxQuantity: _screen._maxQuantity,
          addonGroups: widget.selection.addonGroups,
        ),
      ];
    });
    _refreshQuote();
  }

  @override
  void dispose() {
    _screen.onDelete();
    _sellerMessageController.dispose();
    _validation.dispose();
    super.dispose();
  }

  Future<void> _placeOrder() async {
    if (_screen._isPlacing || _screen._showPlacedOrders) return;
    if (_screen._submittedOrder == null &&
        _screen._fulfillmentMethod == 'seller_delivery' &&
        !CheckoutQuoteController.validLocation(_screen._deliveryDestination)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Enter a meet-up spot')));
      return;
    }
    if (_screen._submittedOrder == null &&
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
    _screen._submittedOrder ??= {
      'fulfillment_method': _screen._fulfillmentMethod,
      'payment_method': _screen._fulfillmentMethod == 'pickup'
          ? 'cash_on_pickup'
          : 'cash_on_delivery',
      'expected_unit_price': _validation.quotes.first['unit_price'],
      'delivery_destination': _screen._fulfillmentMethod == 'seller_delivery'
          ? _screen._deliveryDestination.trim()
          : '',
      'product_id': widget.productId,
      'product_name': widget.productName,
      'category': widget.category,
      'buyer_user_id': user?.id,
      'buyer_name': user?.fullName ?? user?.studentId ?? '',
      'buyer_email': user?.email ?? '',
      'seller_name': widget.sellerName,
      'seller_contact': widget.sellerContact,
      'message_to_seller': _sellerMessageController.text.trim(),
      'option': widget.selection.summary,
      'customization': widget.selection.customizationPayload,
      'quantity': _screen._quantity,
      'unit_price': double.parse('${_validation.quotes.first['unit_price']}'),
      'total_price': _grandTotal,
      'image_url': widget.imageUrl,
    };
    final purchasedId = CartItem.selectionId(
      widget.productId,
      widget.productName,
      widget.selection,
    );
    final result = await OrderService.submitOrder(
      operationKey: _screen._requestKey,
      order: _screen._submittedOrder!,
    );
    if (result.confirmed) {
      await CartController.instance.removePurchased(
        {purchasedId},
        buyerId: _screen._submittedOrder!['buyer_user_id'] as int?,
      );
    }
    if (!mounted) return;
    if (!result.confirmed) {
      _screen.change(() {
        _screen._isPlacing = false;
        if (result.uncertain) {
          // Keep the same key and details: "Try Again" must find this order.
          _screen._keyMayHaveOrder = true;
          _screen._showUncertain = true;
          _screen._submitError = result.message;
        } else {
          _screen._showUncertain = false;
          _screen._submitError = result.message;
          _screen._submittedOrder = null;
          // Nothing was created, so a fresh key is safe. After an uncertain
          // attempt, keep the key in case that earlier order did save.
          if (!_screen._keyMayHaveOrder) {
            _screen._requestKey = OrderService.requestKey();
          }
        }
      });
      if (!result.uncertain) _refreshQuote();
      return;
    }
    _screen._placedOrder = result.order;
    widget.onOrderPlaced?.call();
    if (_screen._fulfillmentMethod == 'seller_delivery') {
      final reference = '${result.order?['seller_ref'] ?? ''}'.trim();
      if (reference.isEmpty) _screen._chatNoticeNeeded = true;
      // Save the last spot even when the response has no seller chat key.
      unawaited(_afterConfirmedMeetup(result.order!));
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

  Future<void> _afterConfirmedMeetup(Map<String, dynamic> order) async {
    final userId = _screen._submittedOrder?['buyer_user_id'];
    try {
      if (userId != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'last_meetup_spot_$userId',
          _screen._deliveryDestination.trim(),
        );
      }
    } catch (_) {
      /* Saving a preference must not undo a confirmed order. */
    }
    final sent = await MeetupMessageService.sendMeetupMessage(
      sellerRef: '${order['seller_ref'] ?? ''}',
      sellerName: '${order['seller_name'] ?? widget.sellerName}',
      orderId: int.tryParse('${order['id']}') ?? 0,
      firstItemName: widget.productName,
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
          // Back to the locked checkout; Place Order retries the same key.
          _screen.change(() => _screen._showUncertain = false);
        }
      },
      child: Scaffold(
        backgroundColor: showResult
            ? OrderSummaryConstants.pageBg
            : OrderSummaryConstants.checkoutBg,
        appBar: showResult
            ? null
            : buildCheckoutAppBar(context, itemCount: _screen._quantity),
        body: Theme(
          data: Theme.of(context).copyWith(
            textTheme: CheckoutTypography.textTheme(
              Theme.of(context).textTheme,
            ),
          ),
          child: _screen._showPlacedOrders
              ? OrderPlacedView(
                  orders: [?_screen._placedOrder],
                  items: _screen._lineItems,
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
                  onTryAgain: _placeOrder,
                )
              : SafeArea(
                  top: false,
                  bottom: false,
                  child: _CheckoutSummaryView(
                    items: _screen._lineItems,
                    subtotal: _subtotal,
                    fulfillmentMethod: _screen._fulfillmentMethod,
                    sellerMessageController: _sellerMessageController,
                    isPlacing: _screen._isPlacing,
                    locked:
                        _screen._isPlacing || _screen._submittedOrder != null,
                    validation: _validation,
                    onRetryValidation: _refreshQuote,
                    canPlace:
                        _screen._submittedOrder != null || _validation.ready,
                    onPlaceOrder: _placeOrder,
                    errorMessage: _screen._submitError,
                    onQuantityChanged: _updateQuantity,
                    onMeetupMessageChanged: (value) =>
                        _screen._meetupMessage = value,
                    onFulfillmentChanged: (method, destination) {
                      _screen.change(() {
                        _screen._fulfillmentMethod = method;
                        _screen._deliveryDestination = destination;
                      });
                    },
                  ),
                ),
        ),
      ),
    );
  }
}

class _CheckoutSummaryView extends StatelessWidget {
  const _CheckoutSummaryView({
    required this.items,
    required this.subtotal,
    required this.fulfillmentMethod,
    required this.sellerMessageController,
    required this.isPlacing,
    required this.locked,
    required this.onPlaceOrder,
    required this.validation,
    required this.onRetryValidation,
    required this.canPlace,
    this.errorMessage,
    this.onQuantityChanged,
    this.onFulfillmentChanged,
    this.onMeetupMessageChanged,
  });

  final String? errorMessage;

  final List<OrderSummaryLineItem> items;
  final double subtotal;
  final String fulfillmentMethod;
  final TextEditingController sellerMessageController;
  final bool isPlacing;
  final bool locked;
  final CheckoutQuoteController validation;
  final VoidCallback onRetryValidation;
  final bool canPlace;
  final VoidCallback onPlaceOrder;
  final ValueChanged<int>? onQuantityChanged;
  final void Function(String, String)? onFulfillmentChanged;
  final ValueChanged<String>? onMeetupMessageChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: [
              const CheckoutBuyerDetails(),
              OrderSummaryCard(
                locked: locked,
                deliverySupported: validation.deliverySupported,
                validation: validation,
                onRetryValidation: onRetryValidation,
                showCheckoutHeader: true,
                items: items,
                subtotal: subtotal,
                onFulfillmentChanged: onFulfillmentChanged,
                onMeetupMessageChanged: onMeetupMessageChanged,
                sellerMessageController: sellerMessageController,
                onQuantityChanged: onQuantityChanged != null
                    ? (_, qty) => onQuantityChanged!(qty)
                    : null,
              ),
            ],
          ),
        ),
        CheckoutPlaceOrderBar(
          subtotal: subtotal,
          fulfillmentMethod: fulfillmentMethod,
          isLoading: isPlacing,
          checking: validation.loading,
          onPressed: canPlace ? onPlaceOrder : null,
          errorMessage: errorMessage,
        ),
      ],
    );
  }
}
