import 'package:campushub/module_app/theme/app_typography.dart';
import 'package:campushub/module_app/theme/marketplace_colors.dart'
    show ProductDetailsColors;
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/product_customization.dart';
import '../services/auth_service.dart';
import '../controllers/session_controller.dart';
import '../controllers/checkout_quote_controller.dart';
import 'product_image.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/order_summary_widgets_controllers.dart';

/// Checkout reuses the app font while preserving its existing sizing and colors.
abstract final class CheckoutTypography {
  static TextStyle text({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    double? letterSpacing,
  }) => TextStyle(
    fontFamily: AppTypography.family,
    fontVariations: [
      FontVariation('wght', (fontWeight ?? FontWeight.w400).value.toDouble()),
    ],
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    height: height,
    letterSpacing: letterSpacing,
  );
  static TextStyle? _font(TextStyle? style) => style?.copyWith(
    fontFamily: AppTypography.family,
    fontVariations: [
      FontVariation(
        'wght',
        (style.fontWeight ?? FontWeight.w400).value.toDouble(),
      ),
    ],
  );
  static TextTheme textTheme(TextTheme base) => TextTheme(
    displayLarge: _font(base.displayLarge),
    displayMedium: _font(base.displayMedium),
    displaySmall: _font(base.displaySmall),
    headlineLarge: _font(base.headlineLarge),
    headlineMedium: _font(base.headlineMedium),
    headlineSmall: _font(base.headlineSmall),
    titleLarge: _font(base.titleLarge),
    titleMedium: _font(base.titleMedium),
    titleSmall: _font(base.titleSmall),
    bodyLarge: _font(base.bodyLarge),
    bodyMedium: _font(base.bodyMedium),
    bodySmall: _font(base.bodySmall),
    labelLarge: _font(base.labelLarge),
    labelMedium: _font(base.labelMedium),
    labelSmall: _font(base.labelSmall),
  );
}

class OrderSummaryConstants {
  static const gold = Color(0xFFFCB316);
  static const navy = Color(0xFF1A1851);
  static const pageBg = Colors.white;
  static const checkoutBg = Color(0xFFF7F8FC);
  static const secondaryText = Color(0xFF17172A);
  static const outline = Color(0xFFE2E8F0);
}

const _fieldBorder = Color(0xFFE8EAF0);
const _fieldError = Color(0xFFB42318);

InputDecoration checkoutFieldDecoration(String hint) => InputDecoration(
  hintText: hint,
  hintStyle: CheckoutTypography.text(
    color: const Color(0xFF5A5B6E),
    fontSize: 14,
  ),
  filled: true,
  fillColor: Colors.white,
  isDense: true,
  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
  counterText: '',
  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: _fieldBorder),
  ),
  focusedBorder: const OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(12)),
    borderSide: BorderSide(width: 1.8, color: OrderSummaryConstants.navy),
  ),
  errorStyle: CheckoutTypography.text(color: _fieldError, fontSize: 12),
  errorBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: _fieldError),
  ),
  focusedErrorBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: _fieldError, width: 1.8),
  ),
);

class CheckoutFieldLabel extends StatelessWidget {
  const CheckoutFieldLabel(
    this.text, {
    super.key,
    this.required = false,
    this.trailing,
  });

  final String text;
  final bool required;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 2,
        children: [
          Text.rich(
            TextSpan(
              text: text,
              children: [
                if (required)
                  const TextSpan(
                    text: ' *',
                    style: TextStyle(color: _fieldError),
                  ),
              ],
            ),
            style: CheckoutTypography.text(
              color: OrderSummaryConstants.navy,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: CheckoutTypography.text(
                color: OrderSummaryConstants.secondaryText,
                fontSize: 12,
              ),
            ),
        ],
      ),
    ),
  );
}

class CheckoutRoundQtyButton extends StatefulWidget {
  const CheckoutRoundQtyButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    this.onTap,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  State<CheckoutRoundQtyButton> createState() => _CheckoutRoundQtyButtonState();
}

class _CheckoutRoundQtyButtonState extends State<CheckoutRoundQtyButton> {
  late final CheckoutRoundQtyButtonController _screen =
      CheckoutRoundQtyButtonController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<CheckoutRoundQtyButtonController>(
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

  @override
  void didUpdateWidget(covariant CheckoutRoundQtyButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onTap == null && (_screen._hovered || _screen._pressed)) {
      _screen._hovered = false;
      _screen._pressed = false;
    }
  }

  Widget _buildView(BuildContext context) {
    final enabled = widget.onTap != null;
    const navy = OrderSummaryConstants.navy;
    final overlay = WidgetStateProperty.resolveWith<Color?>((states) {
      if (!enabled) return Colors.transparent;
      if (states.contains(WidgetState.pressed)) {
        return navy.withValues(alpha: .18);
      }
      if (states.contains(WidgetState.hovered) ||
          states.contains(WidgetState.focused)) {
        return navy.withValues(alpha: .10);
      }
      return null;
    });
    final fillColor = !enabled
        ? Colors.white
        : _screen._pressed
        ? navy
        : _screen._hovered
        ? Color.alphaBlend(navy.withValues(alpha: .10), Colors.white)
        : Colors.white;
    final iconColor = !enabled
        ? navy.withValues(alpha: .3)
        : _screen._pressed
        ? Colors.white
        : navy;

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      excludeSemantics: true,
      child: InkResponse(
        onTap: widget.onTap,
        radius: 20,
        overlayColor: overlay,
        splashColor: navy.withValues(alpha: .22),
        highlightColor: navy.withValues(alpha: .16),
        hoverColor: navy.withValues(alpha: .10),
        onHover: enabled
            ? (hovering) {
                if (_screen._hovered != hovering) {
                  _screen.change(() => _screen._hovered = hovering);
                }
              }
            : null,
        onHighlightChanged: enabled
            ? (highlighted) {
                if (_screen._pressed != highlighted) {
                  _screen.change(() => _screen._pressed = highlighted);
                }
              }
            : null,
        child: SizedBox.square(
          dimension: 36, // tap target
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: fillColor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: enabled ? navy : navy.withValues(alpha: .25),
                  width: 1.5,
                ),
              ),
              child: Icon(widget.icon, size: 14, color: iconColor),
            ),
          ),
        ),
      ),
    );
  }
}

class OrderSummaryLineItem {
  const OrderSummaryLineItem({
    required this.productName,
    required this.imageUrl,
    required this.quantity,
    required this.unitPrice,
    required this.selections,
    this.sellerName = '',
    this.sellerRef,
    this.pickupSpot = '',
    this.maxQuantity,
    this.addonGroups = const {},
  });

  final String productName;
  final String imageUrl;
  final int quantity;
  final double unitPrice;
  final List<SelectedCustomization> selections;
  final String sellerName;
  final String? sellerRef;
  final String pickupSpot;
  final int? maxQuantity;
  final Set<String> addonGroups;

  double get lineTotal => unitPrice * quantity;

  OrderSummaryLineItem copyWith({int? quantity}) {
    return OrderSummaryLineItem(
      productName: productName,
      imageUrl: imageUrl,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice,
      selections: selections,
      sellerName: sellerName,
      sellerRef: sellerRef,
      pickupSpot: pickupSpot,
      maxQuantity: maxQuantity,
      addonGroups: addonGroups,
    );
  }
}

List<String> formatCustomizationLines(
  List<SelectedCustomization> selections, {
  Set<String> addonGroups = const {},
}) {
  if (selections.isEmpty) return const [];

  final grouped = <String, List<SelectedCustomization>>{};

  for (final item in selections) {
    grouped.putIfAbsent(item.group, () => []).add(item);
  }

  final entries = grouped.entries.toList()
    ..sort((left, right) {
      final l = addonGroups.contains(left.key);
      final r = addonGroups.contains(right.key);
      return l == r ? 0 : (l ? 1 : -1);
    });
  return entries
      .map((entry) {
        if (addonGroups.isNotEmpty) {
          final names = addonGroups.contains(entry.key)
              ? entry.value.map((item) => item.option).join(', ')
              : entry.value.first.option;
          return '${addonGroups.contains(entry.key) ? 'Add-ons' : entry.key}: $names';
        }
        if (entry.value.length == 1) {
          final item = entry.value.first;

          final suffix = item.extraPrice > 0
              ? ' (+₱${item.extraPrice.toStringAsFixed(2)})'
              : '';

          return '${entry.key}: ${item.option}$suffix';
        }

        final options = entry.value.map((item) => item.option).join(', ');

        return '${entry.key}: $options';
      })
      .toList(growable: false);
}

String formatCurrency(double value) {
  return '₱${value.toStringAsFixed(2)}';
}

String _formatPhilippineContact(String raw) {
  final clean = raw.trim();
  if (clean.isEmpty) return '';
  var digits = clean.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('63') && digits.length == 12) {
    digits = digits.substring(2);
  }
  if (digits.startsWith('0') && digits.length == 11) {
    digits = digits.substring(1);
  }
  if (digits.length == 10 && digits.startsWith('9')) {
    return '+63 ${digits.substring(0, 3)} ${digits.substring(3, 6)} ${digits.substring(6)}';
  }
  return clean; // unknown format: show as entered
}

/// Shared AppBar for single-item and bulk-cart checkout screens.
PreferredSizeWidget buildCheckoutAppBar(
  BuildContext context, {
  required int itemCount,
}) => AppBar(
  backgroundColor: Colors.white,
  foregroundColor: OrderSummaryConstants.navy,
  elevation: 0,
  scrolledUnderElevation: 0,
  surfaceTintColor: Colors.transparent,
  automaticallyImplyLeading: false,
  leadingWidth: 64,
  leading: Padding(
    padding: const EdgeInsets.only(left: 12),
    child: Center(
      child: IconButton(
        key: const ValueKey('checkout-back'),
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(LucideIcons.chevronLeft, size: 22),
        style: IconButton.styleFrom(
          foregroundColor: ProductDetailsColors.navy,
          backgroundColor: ProductDetailsColors.headerControlSurface,
          fixedSize: const Size(44, 44),
          minimumSize: const Size(44, 44),
          shape: const CircleBorder(),
        ),
      ),
    ),
  ),
  centerTitle: true,
  title: Text(
    'Checkout',
    key: const ValueKey('checkout-title'),
    style: CheckoutTypography.text(
      color: OrderSummaryConstants.navy,
      fontSize: 16,
      fontWeight: FontWeight.w600,
    ),
  ),
  actions: [
    Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Center(
        child: Text(
          '$itemCount item${itemCount == 1 ? '' : 's'}',
          style: CheckoutTypography.text(
            color: OrderSummaryConstants.secondaryText,
            fontSize: 12,
          ),
        ),
      ),
    ),
  ],
);

class OrderSummaryCard extends StatefulWidget {
  const OrderSummaryCard({
    super.key,
    required this.items,
    required this.subtotal,
    this.showCheckoutHeader = false,
    this.sellerMessageController,
    this.onQuantityChanged,
    this.onPaymentMethodChanged,
    this.onFulfillmentChanged,
    this.onMeetupMessageChanged,
    this.locked = false,
    this.deliverySupported = false,
    this.validation,
    this.onRetryValidation,
    this.showPaymentChoices = true,
  });

  final List<OrderSummaryLineItem> items;
  final double subtotal;
  final bool showCheckoutHeader;
  final TextEditingController? sellerMessageController;
  final void Function(int index, int newQuantity)? onQuantityChanged;
  final ValueChanged<String>? onPaymentMethodChanged;
  final void Function(String method, String destination)? onFulfillmentChanged;
  final ValueChanged<String>? onMeetupMessageChanged;
  final bool locked;
  final bool deliverySupported;
  final CheckoutQuoteController? validation;
  final VoidCallback? onRetryValidation;
  final bool showPaymentChoices;

  double get total => subtotal;

  @override
  State<OrderSummaryCard> createState() => _OrderSummaryCardState();
}

class _OrderSummaryCardState extends State<OrderSummaryCard> {
  late final OrderSummaryCardController _screen = OrderSummaryCardController(
    () => widget,
  );

  @override
  Widget build(BuildContext context) => GetBuilder<OrderSummaryCardController>(
    init: _screen,
    global: false,
    autoRemove: false,
    builder: (_) => _buildView(context),
  );

  final _destinationController = TextEditingController();
  final _meetupMessageController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _prefillMeetupSpot();
  }

  Future<void> _prefillMeetupSpot() async {
    final user = await SessionController.instance.loadUser();
    if (user == null) return;
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || _destinationController.text.isNotEmpty) return;
    final spot = prefs.getString('last_meetup_spot_${user.id}') ?? '';
    if (spot.trim().isEmpty) return;
    _screen.change(() {
      _destinationController.text = spot;
      _screen._deliveryDestination = spot;
    });
    if (_screen._fulfillmentMethod == 'seller_delivery') {
      widget.onFulfillmentChanged?.call(_screen._fulfillmentMethod, spot);
    }
  }

  @override
  void dispose() {
    _screen.onDelete();
    _destinationController.dispose();
    _meetupMessageController.dispose();
    super.dispose();
  }

  void _selectPayment(String method) {
    if (widget.locked ||
        (method == 'seller_delivery' && !widget.deliverySupported)) {
      return;
    }
    _screen.change(() => _screen._fulfillmentMethod = method);
    widget.onPaymentMethodChanged?.call(
      method == 'pickup' ? 'cash_on_pickup' : 'cash_on_delivery',
    );
    widget.onFulfillmentChanged?.call(
      method,
      method == 'seller_delivery' ? _screen._deliveryDestination : '',
    );
  }

  Widget _buildView(BuildContext context) {
    final sellerGroups = <String, List<int>>{};
    for (var i = 0; i < widget.items.length; i++) {
      final item = widget.items[i];
      final key = item.sellerRef?.isNotEmpty == true
          ? item.sellerRef!
          : item.sellerName.trim();
      sellerGroups.putIfAbsent(key, () => <int>[]).add(i);
    }
    final multipleSellers = sellerGroups.length > 1;
    final numberOfItems = widget.items.fold<int>(
      0,
      (sum, item) => sum + item.quantity,
    );
    final spots = <String>{
      for (final item in widget.items)
        if (item.pickupSpot.trim().isNotEmpty) item.pickupSpot.trim(),
    };
    final sellerCount = {
      for (final item in widget.items)
        (item.sellerRef?.isNotEmpty == true)
            ? item.sellerRef!
            : item.sellerName.trim(),
    }.length;
    final spotLabel = sellerCount > 1
        ? '$sellerCount pickup spots'
        : spots.isNotEmpty
        ? spots.first
        : 'Spot to be confirmed';
    final decoration = BoxDecoration(
      color: Colors.white,
      borderRadius: widget.showCheckoutHeader ? null : BorderRadius.circular(8),
      border: Border.all(color: OrderSummaryConstants.outline),
    );

    return IgnorePointer(
      ignoring: widget.locked,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // =========================================================
          // SELLER AND ITEM DETAILS
          // =========================================================
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: decoration,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final group in sellerGroups.values) ...[
                  if (group != sellerGroups.values.first)
                    const Divider(
                      height: 24,
                      color: OrderSummaryConstants.outline,
                    ),
                  for (final i in group) ...[
                    if (i != group.first) const SizedBox(height: 12),
                    _OrderSummaryItemRow(
                      key: ValueKey('order-item-$i'),
                      item: widget.items[i],
                      showSellerPickup: multipleSellers && i == group.first,
                      showSellerHeader: i == group.first,
                      sellerMessageController:
                          group == sellerGroups.values.first && i == group.first
                          ? widget.sellerMessageController
                          : null,
                      onQuantityChanged: widget.onQuantityChanged == null
                          ? null
                          : (value) => widget.onQuantityChanged!(i, value),
                    ),
                  ],
                ],

                if (multipleSellers) ...[
                  const Divider(
                    height: 20,
                    color: OrderSummaryConstants.outline,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Subtotal ($numberOfItems items)',
                          style: CheckoutTypography.text(
                            color: OrderSummaryConstants.navy,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Text(
                        formatCurrency(widget.subtotal),
                        style: CheckoutTypography.text(
                          color: OrderSummaryConstants.navy,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // =========================================================
          // PAYMENT METHODS
          // =========================================================
          if (widget.showPaymentChoices) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: decoration,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pickup or meet-up',
                    style: CheckoutTypography.text(
                      color: OrderSummaryConstants.navy,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),

                  RadioGroup<String>(
                    groupValue: _screen._fulfillmentMethod,
                    onChanged: (method) {
                      if (method != null) _selectPayment(method);
                    },
                    child: Column(
                      children: [
                        Material(
                          type: MaterialType.transparency,
                          child: RadioListTile<String>(
                            key: const ValueKey('checkout-cash-pickup'),
                            value: 'pickup',
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.trailing,
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            visualDensity: VisualDensity.standard,
                            enabled: !widget.locked,
                            activeColor: OrderSummaryConstants.navy,
                            secondary: const Icon(
                              LucideIcons.store,
                              color: OrderSummaryConstants.navy,
                            ),
                            title: Text(
                              'Cash on pickup',
                              style: CheckoutTypography.text(
                                color: OrderSummaryConstants.navy,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Pay in cash when you pick it up',
                                  style: CheckoutTypography.text(
                                    color: OrderSummaryConstants.secondaryText,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  key: const ValueKey('checkout-pickup-spot'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        LucideIcons.mapPin,
                                        size: 12,
                                        color: Color(0xFF1A1851),
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          spotLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: CheckoutTypography.text(
                                            color: OrderSummaryConstants.navy,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Material(
                          type: MaterialType.transparency,
                          child: RadioListTile<String>(
                            key: const ValueKey('checkout-cash-delivery'),
                            value: 'seller_delivery',
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.trailing,
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            visualDensity: VisualDensity.standard,
                            activeColor: OrderSummaryConstants.navy,
                            enabled: widget.deliverySupported && !widget.locked,
                            secondary: Icon(
                              Icons.handshake_outlined,
                              color: widget.deliverySupported
                                  ? OrderSummaryConstants.navy
                                  : OrderSummaryConstants.secondaryText,
                            ),
                            title: Text(
                              'Campus meet-up',
                              style: CheckoutTypography.text(
                                color: OrderSummaryConstants.navy,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              widget.deliverySupported
                                  ? 'The seller brings it to you on campus. Pay cash on hand-over.'
                                  : "Not available. A seller in this order doesn't offer meet-ups.",
                              style: CheckoutTypography.text(
                                color: OrderSummaryConstants.secondaryText,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_screen._fulfillmentMethod == 'seller_delivery') ...[
                    const SizedBox(height: 12),
                    Theme(
                      data: Theme.of(context).copyWith(
                        textSelectionTheme: const TextSelectionThemeData(
                          cursorColor: Color(0xFF1A1851),
                          selectionHandleColor: Color(0xFF1A1851),
                          selectionColor: Color(0x331A1851),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.only(left: 28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const CheckoutFieldLabel(
                              'Meet-up spot',
                              required: true,
                            ),
                            TextFormField(
                              key: const ValueKey(
                                'checkout-delivery-destination',
                              ),
                              controller: _destinationController,
                              maxLength: 180,
                              autovalidateMode:
                                  AutovalidateMode.onUserInteraction,
                              textCapitalization: TextCapitalization.sentences,
                              style: CheckoutTypography.text(
                                color: OrderSummaryConstants.secondaryText,
                                fontSize: 14,
                              ),
                              cursorColor: OrderSummaryConstants.navy,
                              validator: (value) =>
                                  CheckoutQuoteController.validLocation(
                                    value ?? '',
                                  )
                                  ? null
                                  : 'Enter a meet-up spot',
                              decoration:
                                  checkoutFieldDecoration(
                                    'e.g. MSC -01',
                                  ).copyWith(
                                    prefixIcon: const Icon(
                                      LucideIcons.mapPin,
                                      size: 16,
                                      color: OrderSummaryConstants.navy,
                                    ),
                                    prefixIconConstraints: const BoxConstraints(
                                      minWidth: 40,
                                    ),
                                  ),
                              onChanged: (value) {
                                _screen.change(
                                  () => _screen._deliveryDestination = value,
                                );
                                widget.onFulfillmentChanged?.call(
                                  _screen._fulfillmentMethod,
                                  value,
                                );
                              },
                            ),
                            const SizedBox(height: 14),
                            const CheckoutFieldLabel(
                              'Message to seller (optional)',
                            ),
                            TextFormField(
                              key: const ValueKey('checkout-meetup-message'),
                              controller: _meetupMessageController,
                              maxLength: 200,
                              minLines: 2,
                              maxLines: 4,
                              textCapitalization: TextCapitalization.sentences,
                              style: CheckoutTypography.text(
                                color: OrderSummaryConstants.secondaryText,
                                fontSize: 14,
                              ),
                              cursorColor: OrderSummaryConstants.navy,
                              decoration: checkoutFieldDecoration(
                                'Anything to ask the seller?',
                              ),
                              onChanged: (value) => widget
                                  .onMeetupMessageChanged
                                  ?.call(value.trim()),
                            ),
                            const SizedBox(height: 4),
                            ValueListenableBuilder<TextEditingValue>(
                              valueListenable: _meetupMessageController,
                              builder: (context, value, _) => Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  '${value.text.length}/200',
                                  key: const ValueKey(
                                    'checkout-meetup-counter',
                                  ),
                                  style: CheckoutTypography.text(
                                    color: OrderSummaryConstants.secondaryText,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (widget.validation != null &&
                      !widget.validation!.loading &&
                      widget.validation!.error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      key: const ValueKey('checkout-validation-error'),
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3F2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            LucideIcons.alertCircle,
                            size: 16,
                            color: Color(0xFFB42318),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              widget.validation!.error!,
                              semanticsLabel: widget.validation!.error,
                              style: CheckoutTypography.text(
                                color: const Color(0xFFB42318),
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: widget.onRetryValidation,
                            child: Text(
                              'Retry',
                              style: CheckoutTypography.text(
                                color: OrderSummaryConstants.navy,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 16),

            // =========================================================
          ],
          // =========================================================
          // ORDER SUMMARY
          // =========================================================
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: decoration,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Order summary',
                  key: const ValueKey('order-summary-title'),
                  style: CheckoutTypography.text(
                    color: OrderSummaryConstants.navy,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Semantics(
                  button: true,
                  expanded: _screen._itemsExpanded,
                  label:
                      'Subtotal, $numberOfItems item${numberOfItems == 1 ? '' : 's'}, '
                      '${formatCurrency(widget.subtotal)}. ${_screen._itemsExpanded ? 'Hide' : 'Show'} items',
                  excludeSemantics: true,
                  child: InkWell(
                    key: const ValueKey('summary-items-toggle'),
                    onTap: () => _screen.change(
                      () => _screen._itemsExpanded = !_screen._itemsExpanded,
                    ),
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    'Subtotal ($numberOfItems item${numberOfItems == 1 ? '' : 's'})',
                                    key: const ValueKey(
                                      'order-summary-heading',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: CheckoutTypography.text(
                                      color:
                                          OrderSummaryConstants.secondaryText,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                AnimatedRotation(
                                  turns: _screen._itemsExpanded
                                      ? 0.25
                                      : 0, // › → ⌄
                                  duration:
                                      MediaQuery.disableAnimationsOf(context)
                                      ? Duration.zero
                                      : const Duration(milliseconds: 200),
                                  child: const Icon(
                                    LucideIcons.chevronRight,
                                    size: 16,
                                    color: OrderSummaryConstants.navy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formatCurrency(widget.subtotal),
                            key: const ValueKey('order-summary-subtotal-price'),
                            style: CheckoutTypography.text(
                              color: OrderSummaryConstants.secondaryText,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                AnimatedSize(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  alignment: Alignment.topCenter,
                  child: _screen._itemsExpanded
                      ? Padding(
                          key: const ValueKey('summary-item-list'),
                          padding: const EdgeInsets.only(
                            left: 10,
                            top: 2,
                            bottom: 4,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (var i = 0; i < widget.items.length; i++) ...[
                                _summaryItemEntry(widget.items[i]),
                                if (i < widget.items.length - 1)
                                  const SizedBox(height: 6),
                              ],
                            ],
                          ),
                        )
                      : const SizedBox(width: double.infinity),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(
                    height: 1,
                    thickness: 0.5,
                    color: Color(0xFFE2E8F0),
                  ),
                ),
                // Total
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Total',
                        style: CheckoutTypography.text(
                          color: OrderSummaryConstants.secondaryText,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Semantics(
                      liveRegion: true,
                      child: AnimatedOpacity(
                        opacity: widget.validation?.loading == true ? 0.45 : 1,
                        duration: const Duration(milliseconds: 150),
                        child: Text(
                          formatCurrency(widget.total),
                          style: CheckoutTypography.text(
                            color: OrderSummaryConstants.navy,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryItemEntry(OrderSummaryLineItem item) {
    final optionLines = formatCustomizationLines(
      item.selections,
      addonGroups: item.addonGroups,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: item.productName,
                      style: CheckoutTypography.text(
                        color: OrderSummaryConstants.secondaryText,
                        fontSize: 12.5,
                      ),
                    ),
                    TextSpan(
                      text: ' \u00d7 ${item.quantity}',
                      style: CheckoutTypography.text(
                        color: OrderSummaryConstants.navy,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatCurrency(item.lineTotal),
              style: CheckoutTypography.text(
                color: OrderSummaryConstants.secondaryText,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
        if (optionLines.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              optionLines.join(' · '),
              style: CheckoutTypography.text(
                color: OrderSummaryConstants.secondaryText,
                fontSize: 11.5,
              ),
            ),
          ),
      ],
    );
  }
}

class CheckoutBuyerDetails extends StatefulWidget {
  const CheckoutBuyerDetails({super.key});

  @override
  State<CheckoutBuyerDetails> createState() => _CheckoutBuyerDetailsState();
}

class _CheckoutBuyerDetailsState extends State<CheckoutBuyerDetails> {
  final _screen = CheckoutBuyerDetailsController();

  @override
  void dispose() {
    _screen.onDelete();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      GetBuilder<CheckoutBuyerDetailsController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );

  Widget _buildView(BuildContext context) {
    return FutureBuilder<AuthUser?>(
      future: _screen.buyer,
      builder: (context, snapshot) {
        final user = snapshot.data;

        if (user == null) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Sign in to see your buyer details and place an order.',
            ),
          );
        }

        final name = user.fullName.trim().isNotEmpty
            ? user.fullName.trim()
            : '${user.firstName} ${user.lastName}'.trim();

        final rawStudentId = user.userType == 'student'
            ? user.profileStudentId.trim()
            : '';
        final studentId = rawStudentId.isNotEmpty
            ? rawStudentId.toUpperCase().startsWith('ID')
                  ? rawStudentId.replaceFirst(
                      RegExp(r'^ID[: ]*', caseSensitive: false),
                      'ID ',
                    )
                  : 'ID $rawStudentId'
            : '';
        final rawContact = user.contactNumber.trim();
        final formattedContact = _formatPhilippineContact(rawContact);
        final displayContact =
            formattedContact.isEmpty ||
                (formattedContact.startsWith('(') &&
                    formattedContact.endsWith(')'))
            ? formattedContact
            : '($formattedContact)';

        return Container(
          key: const ValueKey('checkout-buyer-card'),
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: OrderSummaryConstants.outline),
          ),
          child: Semantics(
            container: true,
            label: [
              'Your details: $name',
              if (studentId.isNotEmpty) studentId,
              if (displayContact.isNotEmpty) displayContact,
            ].join(', '),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF0F8),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(
                    LucideIcons.user,
                    size: 16,
                    color: Color(0xFF1A1851),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (name.isNotEmpty)
                        Text(
                          name,
                          key: const ValueKey('checkout-buyer-name'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CheckoutTypography.text(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: OrderSummaryConstants.navy,
                          ),
                        ),
                      if (displayContact.isNotEmpty || studentId.isNotEmpty)
                        Text(
                          [
                            studentId,
                            displayContact,
                          ].where((s) => s.isNotEmpty).join(' · '),
                          key: const ValueKey('checkout-buyer-contact'),
                          style: CheckoutTypography.text(
                            fontSize: 12,
                            color: OrderSummaryConstants.secondaryText,
                          ),
                        ),
                      if (name.isEmpty || rawContact.isEmpty)
                        const Text(
                          'Complete your name and contact number in your account profile before arranging your order.',
                        ),
                    ],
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

class _OrderSummaryItemRow extends StatefulWidget {
  const _OrderSummaryItemRow({
    super.key,
    required this.item,
    this.onQuantityChanged,
    this.sellerMessageController,
    this.showSellerHeader = true,
    this.showSellerPickup = false,
  });

  final bool showSellerHeader;
  final bool showSellerPickup;
  final OrderSummaryLineItem item;
  final ValueChanged<int>? onQuantityChanged;
  final TextEditingController? sellerMessageController;

  @override
  State<_OrderSummaryItemRow> createState() => _OrderSummaryItemRowState();
}

class _OrderSummaryItemRowState extends State<_OrderSummaryItemRow> {
  void _openNoteSheet() {
    final controller = widget.sellerMessageController;
    if (controller == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Bottom sheet handle
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFCBD5E1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),

                    const SizedBox(height: 18),

                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            controller.text.trim().isNotEmpty
                                ? 'Edit note'
                                : 'Add note',
                            style: CheckoutTypography.text(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: OrderSummaryConstants.navy,
                            ),
                          ),
                        ),

                        IconButton(
                          onPressed: () {
                            Navigator.of(sheetContext).pop();
                          },
                          icon: const Icon(
                            Icons.close_rounded,
                            color: OrderSummaryConstants.navy,
                          ),
                        ),
                      ],
                    ),

                    Text(
                      'Leave an optional message for the seller.',
                      style: CheckoutTypography.text(
                        fontSize: 13,
                        color: OrderSummaryConstants.secondaryText,
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextField(
                      controller: controller,
                      autofocus: true,
                      minLines: 3,
                      maxLines: 5,
                      maxLength: 300,
                      textCapitalization: TextCapitalization.sentences,
                      style: CheckoutTypography.text(
                        fontSize: 13,
                        color: const Color(0xFF0F172A),
                      ),
                      decoration: InputDecoration(
                        hintText: 'Write your note here...',
                        hintStyle: CheckoutTypography.text(
                          fontSize: 13,
                          color: OrderSummaryConstants.secondaryText,
                        ),
                        counterStyle: CheckoutTypography.text(
                          color: OrderSummaryConstants.secondaryText,
                          fontSize: 11,
                        ),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.all(14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: OrderSummaryConstants.outline,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: OrderSummaryConstants.outline,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: OrderSummaryConstants.navy,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          setState(() {});
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: OrderSummaryConstants.navy,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          'Done',
                          style: CheckoutTypography.text(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;

    final lines = formatCustomizationLines(
      item.selections,
      addonGroups: item.addonGroups,
    );
    final canEdit = widget.onQuantityChanged != null;
    final canMinus = canEdit && item.quantity > 1;
    final canPlus =
        canEdit &&
        (item.maxQuantity == null || item.quantity < item.maxQuantity!);
    final quantityStepper = Row(
      key: const ValueKey('checkout-qty-stepper'),
      mainAxisSize: MainAxisSize.min,
      children: [
        CheckoutRoundQtyButton(
          icon: LucideIcons.minus,
          semanticLabel: 'Decrease quantity',
          onTap: canMinus
              ? () => widget.onQuantityChanged!(item.quantity - 1)
              : null,
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 24),
          child: Text(
            '${item.quantity}',
            textAlign: TextAlign.center,
            semanticsLabel: 'Quantity ${item.quantity}',
            style: CheckoutTypography.text(
              color: OrderSummaryConstants.navy,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        CheckoutRoundQtyButton(
          icon: LucideIcons.plus,
          semanticLabel: 'Increase quantity',
          onTap: canPlus
              ? () => widget.onQuantityChanged!(item.quantity + 1)
              : null,
        ),
      ],
    );

    final maxReached =
        item.maxQuantity != null && item.quantity >= item.maxQuantity!;
    final limitedStepper = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        quantityStepper,
        if (maxReached)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Text(
              'Max ${item.maxQuantity}',
              style: CheckoutTypography.text(
                color: const Color(0xFF854F0B),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
    final hasNoteText =
        widget.sellerMessageController?.text.trim().isNotEmpty ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.showSellerHeader && item.sellerName.trim().isNotEmpty) ...[
          Row(
            children: [
              const Icon(
                LucideIcons.store,
                size: 18,
                color: OrderSummaryConstants.navy,
              ),

              const SizedBox(width: 6),

              Expanded(
                child: Text(
                  'Seller: ${item.sellerName.trim()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CheckoutTypography.text(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: OrderSummaryConstants.navy,
                  ),
                ),
              ),

              // =================
              // ADD NOTE TEXT - RIGHT SIDE (SLIDE UP SHEET)
              // ===================================================
              if (widget.sellerMessageController != null)
                InkWell(
                  onTap: _openNoteSheet,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          hasNoteText ? 'Edit note' : 'Add note',
                          style: CheckoutTypography.text(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: OrderSummaryConstants.navy,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: OrderSummaryConstants.navy,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),

          if (widget.showSellerPickup) ...[
            const SizedBox(height: 4),
            Text(
              item.pickupSpot.isEmpty
                  ? 'Pickup spot will be confirmed by the seller.'
                  : 'Pick up at ${item.pickupSpot}',
              style: CheckoutTypography.text(
                color: OrderSummaryConstants.secondaryText,
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 12),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 56,
                height: 56,
                child: ProductImage(imageUrl: item.imageUrl),
              ),
            ),

            const SizedBox(width: 14),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.productName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: CheckoutTypography.text(
                      color: OrderSummaryConstants.navy,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  if (lines.isNotEmpty) ...[
                    const SizedBox(height: 4),

                    ...lines.map(
                      (line) => Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          line,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CheckoutTypography.text(
                            color: const Color(0xFF17172A),
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 2),

                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: [
                        Text(
                          formatCurrency(item.unitPrice),
                          style: CheckoutTypography.text(
                            color: OrderSummaryConstants.navy,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (lines.isNotEmpty)
                          TextButton(
                            onPressed: () => Navigator.of(context).maybePop(),
                            child: Text(
                              'Edit',
                              style: CheckoutTypography.text(
                                color: OrderSummaryConstants.navy,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 12),

            // Quantity stepper
            limitedStepper,
          ],
        ),

        // NOTE PREVIEW ROW IF SET
        if (hasNoteText) ...[
          const SizedBox(height: 10),
          InkWell(
            onTap: _openNoteSheet,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: OrderSummaryConstants.outline),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.edit_note_rounded,
                    size: 16,
                    color: OrderSummaryConstants.navy,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      widget.sellerMessageController!.text.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CheckoutTypography.text(
                        fontSize: 12,
                        color: OrderSummaryConstants.navy,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class PlacedOrdersReviewView extends StatelessWidget {
  const PlacedOrdersReviewView({
    super.key,
    required this.items,
    required this.subtotal,
    required this.onDone,
    this.successTitle = 'Order Placed',
    this.successMessage = 'Your order was sent to the admin orders section.',
    this.doneLabel = 'Done',
    this.paymentMethodLabel,
  });

  final List<OrderSummaryLineItem> items;
  final double subtotal;
  final VoidCallback onDone;
  final String successTitle;
  final String successMessage;
  final String doneLabel;
  final String? paymentMethodLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: OrderSummaryConstants.navy.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_rounded,
                color: OrderSummaryConstants.navy,
                size: 24,
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    successTitle,
                    style: CheckoutTypography.text(
                      color: OrderSummaryConstants.navy,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 2),

                  Text(
                    successMessage,
                    style: CheckoutTypography.text(
                      color: OrderSummaryConstants.secondaryText,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        Text(
          'Your Orders',
          style: CheckoutTypography.text(
            color: OrderSummaryConstants.navy,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 12),

        Expanded(
          child: ListView(
            children: [
              if (paymentMethodLabel != null)
                Text(
                  paymentMethodLabel!,
                  style: CheckoutTypography.text(
                    color: OrderSummaryConstants.navy,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              OrderSummaryCard(
                items: items,
                subtotal: subtotal,
                showPaymentChoices: false,
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: onDone,
            style: ElevatedButton.styleFrom(
              backgroundColor: OrderSummaryConstants.navy,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              doneLabel,
              style: CheckoutTypography.text(
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class CheckoutPlaceOrderBar extends StatelessWidget {
  const CheckoutPlaceOrderBar({
    super.key,
    required this.subtotal,
    required this.isLoading,
    required this.onPressed,
    this.fulfillmentMethod = 'pickup',
    this.checking = false,
    this.errorMessage,
  });
  final double subtotal;
  final bool isLoading;
  final VoidCallback? onPressed;
  final String fulfillmentMethod;
  final bool checking;

  /// A definite (not "maybe placed") submit failure, shown above the button.
  final String? errorMessage;
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.white,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (errorMessage != null && errorMessage!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Semantics(
                  liveRegion: true,
                  child: Row(
                    key: const ValueKey('checkout-submit-error'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        LucideIcons.alertCircle,
                        color: Color(0xFFB42318),
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          errorMessage!,
                          style: CheckoutTypography.text(
                            color: const Color(0xFFB42318),
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            _bar(),
          ],
        ),
      ),
    ),
  );

  Widget _bar() {
    final paymentLabel = Text(
      'Total · Cash',
      key: const ValueKey('checkout-bar-payment'),
      style: CheckoutTypography.text(
        color: OrderSummaryConstants.secondaryText,
        fontSize: 13,
      ),
    );
    final totalLabel = Semantics(
      liveRegion: true,
      child: AnimatedOpacity(
        opacity: checking ? 0.45 : 1,
        duration: const Duration(milliseconds: 150),
        child: Text(
          formatCurrency(subtotal),
          key: const ValueKey('checkout-bar-total'),
          style: CheckoutTypography.text(
            color: OrderSummaryConstants.navy,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 260 ||
                MediaQuery.textScalerOf(context).scale(14) > 20) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [paymentLabel, const SizedBox(height: 2), totalLabel],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: paymentLabel),
                const SizedBox(width: 12),
                totalLabel,
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        OrderSummaryPrimaryButton(
          label: 'Place Order',
          isLoading: isLoading,
          onPressed: onPressed,
        ),
      ],
    );
  }
}

class OrderSummaryPrimaryButton extends StatelessWidget {
  const OrderSummaryPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 52),
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: OrderSummaryConstants.gold,
          foregroundColor: OrderSummaryConstants.navy,
          disabledBackgroundColor: OrderSummaryConstants.gold.withValues(
            alpha: .45,
          ),
          disabledForegroundColor: OrderSummaryConstants.secondaryText,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: OrderSummaryConstants.navy,
                ),
              )
            : Text(
                label,
                style: CheckoutTypography.text(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
      ),
    );
  }
}
