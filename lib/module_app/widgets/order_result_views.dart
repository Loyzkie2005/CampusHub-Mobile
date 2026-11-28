import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'order_summary_widgets.dart';

/// Result screens shown after Place Order: confirmed, or not confirmed because
/// the connection dropped. Copy and data come from the server response.
abstract final class OrderResultColors {
  static const navy = OrderSummaryConstants.navy;
  static const gold = Color(0xFFFCB315);
  static const iconTint = Color(0xFFEEF0F8);
  static const text = OrderSummaryConstants.secondaryText;
  static const muted = Color(0xFF667085);
  static const border = OrderSummaryConstants.outline;
}

/// Builds the "Order placed" copy from the confirmed server orders, using the
/// checkout line items only as a fallback for seller/pickup details.
class OrderPlacedView extends StatelessWidget {
  const OrderPlacedView({
    super.key,
    required this.orders,
    required this.items,
    required this.fallbackTotal,
    required this.fulfillmentMethod,
    required this.destination,
    required this.onViewOrder,
    required this.onContinueShopping,
    this.notice,
  });

  final List<Map<String, dynamic>> orders;
  final List<OrderSummaryLineItem> items;
  final double fallbackTotal;
  final String fulfillmentMethod;
  final String destination;
  final VoidCallback onViewOrder;
  final VoidCallback onContinueShopping;
  final String? notice;

  bool get _isMeetup => fulfillmentMethod == 'seller_delivery';

  String get _title => orders.length > 1 ? 'Orders placed' : 'Order placed';

  String get _orderLabel {
    final ids = [for (final order in orders) '#${order['id']}'];
    if (ids.isEmpty) return 'Order';
    if (ids.length == 1) return 'Order ${ids.single}';
    if (ids.length <= 3) return 'Orders ${ids.join(', ')}';
    return '${ids.length} orders';
  }

  double get _total {
    var sum = 0.0;
    for (final order in orders) {
      final value = double.tryParse('${order['total_price']}');
      if (value == null) return fallbackTotal;
      sum += value;
    }
    return orders.isEmpty ? fallbackTotal : sum;
  }

  String get _summary =>
      '$_orderLabel · ${formatCurrency(_total)} · '
      '${_isMeetup ? 'Pay cash on hand-over' : 'Pay in cash'}';

  List<String> get _sellers {
    final names = <String>{};
    for (var i = 0; i < orders.length; i++) {
      final name = '${orders[i]['seller_name'] ?? ''}'.trim();
      if (name.isNotEmpty) {
        names.add(name);
      } else if (i < items.length && items[i].sellerName.trim().isNotEmpty) {
        names.add(items[i].sellerName.trim());
      }
    }
    if (names.isEmpty) {
      names.addAll(
        items.map((item) => item.sellerName.trim()).where((n) => n.isNotEmpty),
      );
    }
    return names.toList(growable: false);
  }

  String get _locationTitle {
    if (_isMeetup) {
      final spot = destination.trim();
      return spot.isEmpty ? 'Meet-up with the seller' : 'Meet at $spot';
    }
    if (_sellers.length > 1) return 'Pick up from ${_sellers.length} sellers';
    final serverSpot = orders.isEmpty
        ? ''
        : '${orders.first['pickup_location'] ?? ''}'.trim();
    final spot = serverSpot.isNotEmpty
        ? serverSpot
        : (items.isEmpty ? '' : items.first.pickupSpot.trim());
    return spot.isEmpty
        ? 'Pickup spot will be confirmed by the seller.'
        : 'Pick up at $spot';
  }

  String get _sellerLine {
    final sellers = _sellers;
    if (sellers.isEmpty) return '';
    return sellers.length == 1
        ? 'Seller: ${sellers.single}'
        : 'Sellers: ${sellers.join(', ')}';
  }

  List<String> get _steps => _isMeetup
      ? const [
          'The seller reviews and confirms your order.',
          'Meet the seller at your meet-up spot.',
          'Pay in cash when the seller hands over your item.',
        ]
      : const [
          'The seller reviews and confirms your order.',
          'Go to the pickup spot when the seller says it is ready.',
          'Pay in cash when you collect your item.',
        ];

  @override
  Widget build(BuildContext context) {
    final sellerLine = _sellerLine;
    return _ResultLayout(
      key: const ValueKey('order-placed-view'),
      actions: [
        _PrimaryButton(label: 'View Order', onPressed: onViewOrder),
        const SizedBox(height: 10),
        _OutlinedButton(
          label: 'Continue Shopping',
          onPressed: onContinueShopping,
        ),
      ],
      children: [
        const _SuccessMark(),
        const SizedBox(height: 20),
        _Title(_title),
        const SizedBox(height: 8),
        Text(
          _summary,
          key: const ValueKey('order-placed-summary'),
          textAlign: TextAlign.center,
          style: CheckoutTypography.text(
            color: OrderResultColors.text,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 24),
        Container(
          key: const ValueKey('order-placed-location'),
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: OrderResultColors.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                _isMeetup ? Icons.handshake_outlined : LucideIcons.mapPin,
                color: OrderResultColors.navy,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _locationTitle,
                      style: CheckoutTypography.text(
                        color: OrderResultColors.navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (sellerLine.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        sellerLine,
                        style: CheckoutTypography.text(
                          color: OrderResultColors.muted,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (notice != null && notice!.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            notice!,
            style: CheckoutTypography.text(
              color: OrderResultColors.text,
              fontSize: 12.5,
            ),
          ),
        ],
        const SizedBox(height: 24),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'What happens next',
            style: CheckoutTypography.text(
              color: OrderResultColors.navy,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < _steps.length; i++)
          _Step(number: i + 1, text: _steps[i], last: i == _steps.length - 1),
      ],
    );
  }
}

/// Shown when the POST may or may not have been saved (timeout / dropped
/// connection). "Try Again" must reuse the same operation key.
class OrderUncertainView extends StatelessWidget {
  const OrderUncertainView({
    super.key,
    required this.retrying,
    required this.onCheckPurchases,
    required this.onTryAgain,
  });

  final bool retrying;
  final VoidCallback onCheckPurchases;
  final VoidCallback onTryAgain;

  @override
  Widget build(BuildContext context) {
    return _ResultLayout(
      key: const ValueKey('order-uncertain-view'),
      actions: [
        _PrimaryButton(
          label: 'Check My Purchases',
          onPressed: retrying ? null : onCheckPurchases,
        ),
        const SizedBox(height: 10),
        _OutlinedButton(
          label: 'Try Again',
          loading: retrying,
          onPressed: retrying ? null : onTryAgain,
        ),
      ],
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: const BoxDecoration(
            color: OrderResultColors.iconTint,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            LucideIcons.wifiOff,
            color: OrderResultColors.navy,
            size: 30,
          ),
        ),
        const SizedBox(height: 20),
        const _Title("We couldn't confirm your order"),
        const SizedBox(height: 8),
        Text(
          'Your connection was interrupted. The order may already be placed, '
          'so check before trying again.',
          textAlign: TextAlign.center,
          style: CheckoutTypography.text(
            color: OrderResultColors.text,
            fontSize: 14,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}

class _ResultLayout extends StatelessWidget {
  const _ResultLayout({
    super.key,
    required this.children,
    required this.actions,
  });

  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 40, 20, 16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(children: children),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: actions,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SuccessMark extends StatelessWidget {
  const _SuccessMark();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Order placed',
      child: Container(
        width: 80,
        height: 80,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: OrderResultColors.gold, width: 3),
        ),
        child: const DecoratedBox(
          decoration: BoxDecoration(
            color: OrderResultColors.navy,
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.check_rounded, color: Colors.white, size: 36),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: CheckoutTypography.text(
        color: OrderResultColors.navy,
        fontSize: 22,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text, required this.last});
  final int number;
  final String text;
  final bool last;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: last ? 0 : 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: OrderResultColors.navy),
          ),
          child: Text(
            '$number',
            style: CheckoutTypography.text(
              color: OrderResultColors.navy,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              text,
              style: CheckoutTypography.text(
                color: OrderResultColors.text,
                fontSize: 13.5,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: OrderResultColors.navy,
        foregroundColor: Colors.white,
        disabledBackgroundColor: OrderResultColors.navy.withValues(alpha: .45),
        disabledForegroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Text(
        label,
        style: CheckoutTypography.text(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}

class _OutlinedButton extends StatelessWidget {
  const _OutlinedButton({
    required this.label,
    required this.onPressed,
    this.loading = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: OrderResultColors.navy,
        side: const BorderSide(color: OrderResultColors.navy),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: loading
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: OrderResultColors.navy,
              ),
            )
          : Text(
              label,
              style: CheckoutTypography.text(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
    ),
  );
}
