import 'dart:async';
import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/app_typography.dart';

import '../widgets/home/home_preview_cards.dart';
import '../widgets/navigation/seller_drawer.dart';
import '../widgets/product_image.dart';
import '../widgets/seller/seller_sales_trend.dart';
import '../widgets/seller/seller_recent_orders.dart';
import '../widgets/seller/seller_bundle_card.dart';
import '../widgets/seller/seller_inventory_alert.dart';
import '../widgets/seller/seller_shop_card.dart';
import '../widgets/profile/profile_widgets.dart';
import '../services/seller_application_service.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/seller_workspace_content_controllers.dart';

/// Presentation only: all totals, stock, recipes and qualifying pairs come from Django.
class SellerWorkspaceContent extends StatefulWidget {
  const SellerWorkspaceContent({
    super.key,
    required this.destination,
    required this.data,
    required this.onNavigate,
    required this.onAddProduct,
    required this.onCreateBundle,
    required this.onReload,
    required this.onPeriod,
    required this.onOrdersPage,
    required this.sellerFirstName,
    this.homeHighlightsOnly = false,
    this.productSearchOpen = false,
    this.onOrderProgress,
    this.afterSalesTrend,
    this.afterInventoryAlerts,
    this.salesRefreshing = false,
    this.salesError,
    this.onSalesRetry,
    this.onDismissRecommendation,
    this.onDeclineRecommendation,
    this.onAcceptRecommendation,
    this.recommendationLoadingSources = const {},
    this.onRecommendationSource,
    this.recommendationsLoading = false,
  });
  final SellerDestination destination;
  final Map<String, dynamic> data;
  final ValueChanged<SellerDestination> onNavigate;
  final VoidCallback onAddProduct, onReload;
  final FutureOr<void> Function(Map<String, dynamic>) onCreateBundle;
  final Future<void> Function(Map<String, dynamic>)? onDismissRecommendation;
  final Future<void> Function(Map<String, dynamic>, String?)?
  onDeclineRecommendation;
  final Future<void> Function(Map<String, dynamic>)? onAcceptRecommendation;
  final Set<String> recommendationLoadingSources;
  final Future<void> Function(String)? onRecommendationSource;
  final bool recommendationsLoading;
  final ValueChanged<String> onPeriod;
  final ValueChanged<int> onOrdersPage;
  final String sellerFirstName;
  final bool homeHighlightsOnly;
  final bool productSearchOpen;
  final Future<void> Function(int, String)? onOrderProgress;
  final Widget? afterSalesTrend;
  final Widget? afterInventoryAlerts;
  final bool salesRefreshing;
  final String? salesError;
  final VoidCallback? onSalesRetry;

  @override
  State<SellerWorkspaceContent> createState() => _SellerWorkspaceContentState();
}

class _SellerWorkspaceContentState extends State<SellerWorkspaceContent> {
  late final SellerWorkspaceContentController _screen =
      SellerWorkspaceContentController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<SellerWorkspaceContentController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );

  Widget? get _banner => widget.afterSalesTrend ?? widget.afterInventoryAlerts;

  Future<void> _setDelivery(bool enabled) async {
    if (_screen._savingDelivery) return;
    _screen.change(() => _screen._savingDelivery = true);
    try {
      final saved = await const SellerApplicationService().setSellerDelivery(
        enabled,
      );
      if (!mounted) return;
      _screen.change(() => _screen._savedDelivery = saved);
      widget.onReload();
    } catch (failure) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            failure is SellerApplicationException
                ? failure.message
                : 'Unable to confirm delivery settings. Refresh and retry.',
          ),
        ),
      );
      widget.onReload();
    } finally {
      if (mounted) _screen.change(() => _screen._savingDelivery = false);
    }
  }

  Widget _deliverySetting() => SwitchListTile.adaptive(
    key: const ValueKey('seller-enable-delivery'),
    contentPadding: EdgeInsets.zero,
    title: Text('Offer Campus meet-up', style: _text(14, weight: 600)),
    subtitle: Text(
      _screen._savingDelivery
          ? 'Saving…'
          : 'Bring orders to buyers at an agreed campus spot. Buyers pay cash on hand-over.',
      style: _text(12, color: ProfileStyle.secondary),
    ),
    value:
        _screen._savedDelivery ??
        (widget.data['seller'] is Map &&
            widget.data['seller']['seller_delivery_enabled'] == true),
    onChanged: _screen._savingDelivery ? null : _setDelivery,
  );
  bool get _homeTypography =>
      widget.homeHighlightsOnly ||
      widget.destination == SellerDestination.overview;

  TextStyle _text(
    double size, {
    int weight = 400,
    Color color = ProfileStyle.navy,
  }) => _homeTypography
      ? InterTypography.sized(size, weight: weight, color: color)
      : ProfileStyle.text(size, weight: weight, color: color);
  static const _salesPeriods = {
    'day': 'Daily',
    '7': 'Weekly',
    'month': 'Monthly',
  };
  static const _homeSalesPeriods = {
    ..._salesPeriods,
    '30': 'Last 30 days',
    '90': 'Last 90 days',
  };

  final _productSearchController = TextEditingController();

  @override
  void didUpdateWidget(covariant SellerWorkspaceContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.data, widget.data)) _screen._savedDelivery = null;
    if ((!widget.productSearchOpen && oldWidget.productSearchOpen) ||
        (oldWidget.destination != widget.destination &&
            widget.destination == SellerDestination.products)) {
      _screen._productSearch = '';
      _productSearchController.clear();
    }
  }

  @override
  void dispose() {
    _screen.onDelete();
    _productSearchController.dispose();
    super.dispose();
  }

  Future<void> _receiveStock(Map<String, dynamic> row) async {
    const service = SellerApplicationService();
    final draft = await service.pendingReceipt(row['sku_id']);
    if (!mounted) return;
    final quantity = TextEditingController(text: '${draft?['quantity'] ?? ''}');
    final reference = TextEditingController(
      text: '${draft?['reference'] ?? ''}',
    );
    final notes = TextEditingController(text: '${draft?['notes'] ?? ''}');
    var date =
        DateTime.tryParse('${draft?['received_at']}')?.toLocal() ??
        DateTime.now();
    var method =
        '${draft?['inventory_method'] ?? row['inventory_method'] ?? 'simple'}';
    var busy = false;
    String? error;
    final form = GlobalKey<FormState>();
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) => PopScope(
          canPop: !busy,
          child: AlertDialog(
            title: const Text('Receive Stock'),
            content: SingleChildScrollView(
              child: Form(
                key: form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${row['product_name']} · ${row['sku']}'),
                    if ('${row['name'] ?? ''}'.isNotEmpty)
                      Text('${row['name']}'),
                    TextFormField(
                      controller: quantity,
                      enabled: !busy,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Quantity received',
                      ),
                      validator: (value) => (int.tryParse(value ?? '') ?? 0) > 0
                          ? null
                          : 'Enter a positive whole quantity.',
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: method,
                      decoration: const InputDecoration(
                        labelText: 'Stock method',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'simple',
                          child: Text('Simple stock'),
                        ),
                        DropdownMenuItem(
                          value: 'fifo',
                          child: Text('FIFO batches'),
                        ),
                      ],
                      onChanged: busy
                          ? null
                          : (value) => update(() => method = value!),
                    ),
                    if (method == 'fifo')
                      const Text(
                        'FIFO uses the oldest stock first. Existing units become an undated opening balance without adding stock.',
                      ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () async {
                              final day = await showDatePicker(
                                context: context,
                                initialDate: date,
                                firstDate: DateTime(2000),
                                lastDate: DateTime.now(),
                              );
                              if (day == null || !context.mounted) return;
                              final time = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay.fromDateTime(date),
                              );
                              if (time != null && context.mounted) {
                                update(
                                  () => date = DateTime(
                                    day.year,
                                    day.month,
                                    day.day,
                                    time.hour,
                                    time.minute,
                                  ),
                                );
                              }
                            },
                      child: Text(
                        'Received: ${date.toString().substring(0, 16)} (device time)',
                      ),
                    ),
                    TextFormField(
                      controller: reference,
                      enabled: !busy,
                      maxLength: 150,
                      decoration: const InputDecoration(
                        labelText: 'Reference (optional)',
                      ),
                    ),
                    TextFormField(
                      controller: notes,
                      enabled: !busy,
                      maxLength: 500,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Notes (optional)',
                      ),
                    ),
                    if (error != null) Text(error!, semanticsLabel: error),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (!form.currentState!.validate()) return;
                        update(() {
                          busy = true;
                          error = null;
                        });
                        try {
                          await service.receiveStock({
                            'sku': row['sku_id'],
                            'quantity': quantity.text.trim(),
                            'reference': reference.text.trim(),
                            'received_at': date.toUtc().toIso8601String(),
                            'notes': notes.text.trim(),
                            'inventory_method': method,
                          });
                          if (!dialogContext.mounted) return;
                          Navigator.pop(dialogContext);
                          widget.onReload();
                        } catch (failure) {
                          if (dialogContext.mounted) {
                            update(() {
                              busy = false;
                              error = failure is SellerApplicationException
                                  ? failure.message
                                  : 'Unable to record receipt. Retry the same draft.';
                            });
                          }
                        }
                      },
                child: Text(busy ? 'Recording…' : 'Record Receipt'),
              ),
            ],
          ),
        ),
      ),
    );
    await Navigator.of(context, rootNavigator: true).push(route);
    await route.completed;
    quantity.dispose();
    reference.dispose();
    notes.dispose();
  }

  Future<void> _advanceOrder(Map<String, dynamic> row, String action) async {
    if (_screen._orderActionPending) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          action == 'delivered'
              ? 'Confirm seller delivery'
              : 'Update fulfillment',
        ),
        content: Text(
          action == 'delivered'
              ? 'Confirm that you personally delivered this order. Payment remains unchanged; cancellation is unavailable after delivery.'
              : 'Record this fulfillment step for your order?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _screen.change(() => _screen._orderActionPending = true);
    try {
      final id = int.parse('${row['id']}');
      if (widget.onOrderProgress != null) {
        await widget.onOrderProgress!(id, action);
      } else {
        await const SellerApplicationService().orderProgress(id, action);
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onReload();
    } catch (error) {
      if (mounted) {
        if (error is SellerApplicationException &&
            [401, 403].contains(error.statusCode)) {
          Navigator.of(context).pop();
          widget.onReload();
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is SellerApplicationException
                  ? error.message
                  : 'Unable to confirm progress. Refresh this order before retrying.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) _screen.change(() => _screen._orderActionPending = false);
    }
  }

  Widget _orderProgressAction(Map<String, dynamic> row) {
    final status = '${row['status_key'] ?? ''}';
    final delivery = row['fulfillment_method'] == 'seller_delivery';
    final String? action = status == 'pending'
        ? 'start_processing'
        : status == 'processing'
        ? 'ready'
        : status == 'ready_for_pickup' &&
              delivery &&
              row['delivered_at'] == null
        ? (row['delivery_started_at'] == null ? 'start_delivery' : 'delivered')
        : null;
    if (action == null) return const SizedBox.shrink();
    final label = switch (action) {
      'start_processing' => 'Start Processing',
      'ready' => delivery ? 'Ready for Seller Delivery' : 'Ready for Pickup',
      'start_delivery' => 'Start Seller Delivery',
      _ => 'Confirm Delivered',
    };
    var pending = false;
    return StatefulBuilder(
      builder: (context, setLocalState) => TextButton(
        onPressed: pending
            ? null
            : () async {
                setLocalState(() => pending = true);
                await _advanceOrder(row, action);
                if (context.mounted) setLocalState(() => pending = false);
              },
        child: Text(label),
      ),
    );
  }

  static const actionText = TextStyle(
    fontFamily: AppTypography.family,
    fontSize: 12,
    fontWeight: FontWeight.w600,
  );
  ButtonStyle get actionStyle => TextButton.styleFrom(
    textStyle: _homeTypography
        ? InterTypography.sized(12, weight: 500)
        : actionText,
    minimumSize: const Size(48, 48),
  );
  Widget get _seeAllLabel => const Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 4,
    children: [
      Text('See All'),
      Icon(Icons.arrow_forward_ios_rounded, size: 11, color: ProfileStyle.navy),
    ],
  );

  List<Map<String, dynamic>> rows(String key) => maps(widget.data[key]);
  static List<Map<String, dynamic>> maps(dynamic value) => value is List
      ? value
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList()
      : [];
  Map<String, dynamic> get analytics =>
      Map<String, dynamic>.from(widget.data['analytics'] as Map);
  Map<String, dynamic> get recommendations =>
      Map<String, dynamic>.from(widget.data['recommendations'] as Map);

  String money(dynamic amount) => formatSellerMoney(amount);

  String quantity(dynamic value) => value == null ? '—' : '$value';

  String date(dynamic raw) {
    final value = DateTime.tryParse('$raw')?.toLocal();
    if (value == null) return 'Not recorded';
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
    return '${months[value.month - 1]} ${value.day}, ${value.year}';
  }

  Widget heading(String title) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 12),
    child: Text(title, style: _text(16, weight: _homeTypography ? 600 : 700)),
  );

  Widget message(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 20),
    child: Text(text, style: _text(13, color: ProfileStyle.secondary)),
  );

  Widget line(String label, dynamic value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(label, style: _text(12, color: ProfileStyle.secondary)),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            '$value',
            textAlign: TextAlign.right,
            style: _text(13, weight: 600),
          ),
        ),
      ],
    ),
  );

  Widget card({
    String? title,
    String? subtitle,
    Widget? child,
    VoidCallback? onTap,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: HomeAppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title != null)
                Text(
                  title,
                  style: _text(14, weight: _homeTypography ? 600 : 700),
                ),
              if (subtitle != null && subtitle.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(subtitle, style: _text(12, color: ProfileStyle.secondary)),
              ],
              if (child != null) ...[const SizedBox(height: 12), child],
            ],
          ),
        ),
      ),
    ),
  );

  void detail(BuildContext context, String title, List<Widget> children) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ProfileDetailScaffold(
          title: title,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: children,
          ),
        ),
      ),
    );
  }

  String approval(Map<String, dynamic> product) =>
      product['is_archived'] == true
      ? 'Archived'
      : switch (product['approval_status']) {
          'approved' => 'Approved',
          'rejected' => 'Rejected',
          'archived' => 'Archived',
          _ => 'Pending Review',
        };

  Widget searchField(
    String hint,
    String currentVal,
    ValueChanged<String> onChanged, {
    TextEditingController? controller,
    bool autofocus = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller:
          controller ??
          (TextEditingController(text: currentVal)
            ..selection = TextSelection.collapsed(offset: currentVal.length)),
      autofocus: autofocus,
      style: const TextStyle(fontFamily: AppTypography.family, fontSize: 13),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(
          fontFamily: AppTypography.family,
          fontSize: 13,
          color: HomeAppColors.secondaryText,
        ),
        prefixIcon: const Icon(
          Icons.search_rounded,
          size: 20,
          color: HomeAppColors.secondaryText,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 10,
        ),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: HomeAppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: HomeAppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: HomeAppColors.navy),
        ),
      ),
      onChanged: onChanged,
    ),
  );

  Widget filterChips({
    required List<(String label, String value)> options,
    required String selected,
    required ValueChanged<String> onSelected,
    bool solidSelected = false,
  }) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      children: [
        for (final (label, val) in options) ...[
          Padding(
            padding: EdgeInsets.only(right: solidSelected ? 6 : 8),
            child: ChoiceChip(
              label: Text(label),
              padding: solidSelected ? EdgeInsets.zero : null,
              labelPadding: solidSelected
                  ? const EdgeInsets.symmetric(horizontal: 8)
                  : null,
              selected: selected == val,
              onSelected: (_) => onSelected(val),
              showCheckmark: solidSelected ? false : null,
              selectedColor: solidSelected
                  ? HomeAppColors.navy
                  : HomeAppColors.navy.withValues(alpha: 0.12),
              backgroundColor: Colors.white,
              labelStyle: TextStyle(
                fontFamily: AppTypography.family,
                fontSize: 12,
                fontWeight: selected == val ? FontWeight.w600 : FontWeight.w500,
                color: selected == val && solidSelected
                    ? Colors.white
                    : selected == val
                    ? HomeAppColors.navy
                    : HomeAppColors.secondaryText,
              ),
              side: BorderSide(
                color: selected == val
                    ? HomeAppColors.navy
                    : HomeAppColors.border,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
        ],
      ],
    ),
  );

  void _showProductDetails(
    BuildContext context,
    Map<String, dynamic> product,
  ) => detail(context, '${product['name']}', [
    line('Approval Status', approval(product)),
    line('Category', product['category']),
    line('Price', product['price_display'] ?? money(product['price'])),
    line('Available', quantity(product['stock'])),
    if (product['product_type'] == 'bundle') ...[
      heading('Bundle Components'),
      for (final component in maps((product['bundle'] as Map?)?['components']))
        card(
          title: '${component['product_name']}',
          child: line('Required quantity', component['required_quantity']),
        ),
    ],
    if ('${product['description'] ?? ''}'.isNotEmpty) ...[
      heading('Description'),
      Text('${product['description']}'),
    ],
  ]);

  String _productStatus(Map<String, dynamic> product) =>
      product['is_archived'] == true
      ? 'archived'
      : '${product['approval_status'] ?? 'pending'}'.toLowerCase();

  Widget _productRow(BuildContext context, Map<String, dynamic> product) {
    final bundle = product['product_type'] == 'bundle';
    final variants = int.tryParse('${product['variant_count']}') ?? 0;
    return Container(
      key: ValueKey('seller-product-${product['id']}'),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: HomeAppColors.border),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            InkWell(
              onTap: () => _showProductDetails(context, product),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox.square(
                        dimension: 76,
                        child: ProductImage(
                          imageUrl: '${product['image_url'] ?? ''}',
                          fallbackIcon: Iconsax.box_1_copy,
                          fallbackColor: HomeAppColors.navy,
                          fallbackSize: 24,
                          backgroundColor: HomeAppColors.appBackground,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 28),
                            child: Text(
                              '${product['name']}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: _text(14, weight: 600),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Padding(
                            padding: const EdgeInsets.only(right: 24),
                            child: Text(
                              '${product['category'] ?? ''} · ${bundle ? 'Bundle Product' : 'Single Product'}',
                              style: _text(
                                12,
                                color: HomeAppColors.secondaryText,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: _productStatus(product) == 'pending'
                                  ? HomeAppColors.gold.withValues(alpha: .18)
                                  : HomeAppColors.navy.withValues(alpha: .06),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              approval(product),
                              style: _text(11, weight: 500),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              spacing: 12,
                              runSpacing: 4,
                              children: [
                                Text(
                                  '${product['price_display'] ?? money(product['price'])}',
                                  style: _text(13, weight: 700),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${quantity(product['stock'])} ${bundle ? 'bundles' : 'pcs'}',
                                      style: _text(12, weight: 600),
                                    ),
                                    if (variants > 0)
                                      Text(
                                        '$variants variants',
                                        style: _text(
                                          11,
                                          color: HomeAppColors.secondaryText,
                                        ),
                                      ),
                                    if (product['quantity_status'] ==
                                            'low_stock' ||
                                        product['quantity_status'] ==
                                            'out_of_stock')
                                      Text(
                                        product['quantity_status'] ==
                                                'low_stock'
                                            ? 'Low Stock'
                                            : 'Out of Stock',
                                        style: _text(11, weight: 500),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: PopupMenuButton<String>(
                tooltip: 'Product actions',
                color: Colors.white,
                surfaceTintColor: Colors.transparent,
                icon: const RotatedBox(
                  quarterTurns: 1,
                  child: Icon(
                    Iconsax.more_copy,
                    size: 18,
                    color: HomeAppColors.navy,
                  ),
                ),
                onSelected: (action) {
                  if (action == 'view') {
                    _showProductDetails(context, product);
                  } else {
                    widget.onNavigate(SellerDestination.inventory);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'view', child: Text('View Details')),
                  PopupMenuItem(
                    value: 'inventory',
                    child: Text('View Inventory'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _myProducts(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Back to Dashboard',
              onPressed: () => widget.onNavigate(SellerDestination.overview),
              icon: const Icon(
                Iconsax.arrow_left_2_copy,
                size: 20,
                color: HomeAppColors.navy,
              ),
            ),
            Expanded(
              child: Semantics(
                header: true,
                child: Text('My Products', style: _text(18, weight: 700)),
              ),
            ),
            const SizedBox(width: 8),
            PopupMenuButton<String>(
              key: const ValueKey('seller-add-product'),
              tooltip: 'Add product',
              color: Colors.white,
              surfaceTintColor: Colors.transparent,
              onSelected: (action) {
                if (action == 'single') {
                  widget.onAddProduct();
                } else {
                  widget.onNavigate(SellerDestination.recommendations);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'single',
                  child: Text('Add Single Product'),
                ),
                PopupMenuItem(
                  value: 'bundle',
                  child: Text('Create Bundle Product'),
                ),
              ],
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: HomeAppColors.navy,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Iconsax.add_copy, size: 16, color: Colors.white),
                    const SizedBox(width: 6),
                    Text(
                      'Add',
                      style: _text(12, weight: 600, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(
          children: [
            if (widget.productSearchOpen)
              searchField(
                'Search my products',
                _screen._productSearch,
                (value) => _screen.change(() => _screen._productSearch = value),
                controller: _productSearchController,
                autofocus: true,
              ),
            filterChips(
              solidSelected: true,
              options: const [
                ('All', 'all'),
                ('Single', 'single'),
                ('Bundles', 'bundle'),
                ('Pending', 'pending'),
                ('Approved', 'approved'),
                ('Rejected', 'rejected'),
                ('Archived', 'archived'),
              ],
              selected: _screen._productFilter,
              onSelected: (value) =>
                  _screen.change(() => _screen._productFilter = value),
            ),
          ],
        ),
      ),
      Expanded(
        child: ListView(
          key: const PageStorageKey('seller-products'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [_deliverySetting(), ...productList(context)],
        ),
      ),
    ],
  );

  List<Widget> productList(BuildContext context, {bool bundles = false}) {
    var products = rows(
      'products',
    ).where((row) => !bundles || row['product_type'] == 'bundle').toList();
    if (_screen._productSearch.trim().isNotEmpty) {
      final query = _screen._productSearch.trim().toLowerCase();
      products = products
          .where(
            (product) =>
                '${product['name']}'.toLowerCase().contains(query) ||
                '${product['category']}'.toLowerCase().contains(query),
          )
          .toList();
    }
    if (!bundles && _screen._productFilter != 'all') {
      products = products
          .where(
            (product) => switch (_screen._productFilter) {
              'single' => product['product_type'] != 'bundle',
              'bundle' => product['product_type'] == 'bundle',
              _ => _productStatus(product) == _screen._productFilter,
            },
          )
          .toList();
    }
    return [
      if (bundles)
        Row(
          children: [
            Expanded(
              child: searchField(
                'Search bundles...',
                _screen._productSearch,
                (value) => _screen.change(() => _screen._productSearch = value),
                controller: _productSearchController,
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FilledButton.icon(
                key: const ValueKey('seller-create-bundle'),
                onPressed: () =>
                    widget.onNavigate(SellerDestination.recommendations),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Create Bundle'),
                style: FilledButton.styleFrom(
                  textStyle: actionText,
                  minimumSize: const Size(48, 48),
                  backgroundColor: HomeAppColors.navy,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      if (products.isEmpty)
        if (bundles)
          message('No bundles yet.')
        else if (rows('products').isEmpty)
          message(
            'No products yet. Add a product to submit it for marketplace approval.',
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('No matching products', style: _text(14, weight: 600)),
                const SizedBox(height: 6),
                Text(
                  'Try another search or filter.',
                  style: _text(12, color: HomeAppColors.secondaryText),
                ),
                TextButton(
                  onPressed: () => _screen.change(() {
                    _screen._productSearch = '';
                    _productSearchController.clear();
                    _screen._productFilter = 'all';
                  }),
                  child: const Text('Clear search and filters'),
                ),
              ],
            ),
          ),
      for (final product in products)
        if (!bundles)
          _productRow(context, product)
        else
          card(
            title: '${product['name']}',
            subtitle: '${product['category']} · ${approval(product)}',
            child: Column(
              children: [
                line(
                  'Price',
                  product['price_display'] ?? money(product['price']),
                ),
                line(
                  'Derived Availability',
                  '${quantity(product['stock'])} bundles',
                ),
              ],
            ),
            onTap: () => _showProductDetails(context, product),
          ),
    ];
  }

  Widget _inventorySummary(List<Map<String, dynamic>> all) {
    final total = all.length;
    final lowStock = all.where((i) => i['status'] == 'low_stock').length;
    final outOfStock = all.where((i) => i['status'] == 'out_of_stock').length;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: HomeAppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _statItem('Total Items', '$total'),
          _statDivider(),
          _statItem('Low Stock', '$lowStock'),
          _statDivider(),
          _statItem('Out of Stock', '$outOfStock'),
        ],
      ),
    );
  }

  Widget _statItem(String label, String value) => Column(
    children: [
      Text(label, style: _text(11, color: ProfileStyle.secondary)),
      const SizedBox(height: 2),
      Text(value, style: _text(16, weight: 700)),
    ],
  );

  Widget _statDivider() =>
      Container(height: 24, width: 1, color: HomeAppColors.border);

  List<Widget> inventory({bool attention = false}) {
    final allItems = rows('inventory');
    var items = allItems
        .where(
          (row) =>
              !attention ||
              ['low_stock', 'out_of_stock'].contains(row['status']),
        )
        .toList();

    if (attention) {
      return [
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              allItems.isEmpty
                  ? 'No inventory records yet.'
                  : 'No low-stock or out-of-stock alerts.',
              style: InterTypography.sized(13),
            ),
          ),
        for (final row in items.take(3)) _inventoryAttention(row),
      ];
    }

    if (!attention && _screen._inventorySearch.trim().isNotEmpty) {
      final q = _screen._inventorySearch.trim().toLowerCase();
      items = items
          .where(
            (i) =>
                '${i['product_name']}'.toLowerCase().contains(q) ||
                '${i['sku']}'.toLowerCase().contains(q),
          )
          .toList();
    }
    if (!attention && _screen._inventoryFilter != 'all') {
      items = items
          .where(
            (i) => '${i['status']}'.toLowerCase() == _screen._inventoryFilter,
          )
          .toList();
    }

    return [
      if (!attention) ...[
        _inventorySummary(allItems),
        searchField(
          'Search inventory by name or SKU...',
          _screen._inventorySearch,
          (v) {
            _screen.change(() => _screen._inventorySearch = v);
          },
        ),
        filterChips(
          options: const [
            ('All', 'all'),
            ('Low Stock', 'low_stock'),
            ('Out of Stock', 'out_of_stock'),
          ],
          selected: _screen._inventoryFilter,
          onSelected: (v) => _screen.change(() => _screen._inventoryFilter = v),
        ),
      ],
      if (items.isEmpty)
        message(
          attention && allItems.isNotEmpty
              ? 'Inventory levels are currently healthy.'
              : 'No inventory records yet.',
        ),
      for (final row in attention ? items.take(3) : items)
        card(
          title: '${row['product_name']}',
          subtitle:
              '${'${row['name'] ?? ''}'.isEmpty ? 'Single Product' : row['name']} · SKU: ${row['sku']}',
          child: Column(
            children: [
              line('On Hand', quantity(row['on_hand'])),
              line('Reserved', quantity(row['reserved'])),
              line(
                row['derived'] == true ? 'Available Bundles' : 'Available',
                quantity(row['available']),
              ),
              line('Threshold', quantity(row['threshold'])),
              line('Status', row['status_label']),
              line(
                'Stock Method',
                row['derived'] == true
                    ? 'Component stock'
                    : row['inventory_method'] == 'fifo'
                    ? 'FIFO batches'
                    : 'Simple stock',
              ),
              if (row['can_receive'] == true && row['sku_id'] != null)
                OutlinedButton(
                  onPressed: () => _receiveStock(row),
                  child: const Text('Receive Stock'),
                ),
            ],
          ),
        ),
    ];
  }

  Widget _inventoryAttention(Map<String, dynamic> row) =>
      SellerInventoryAlert(row: row, quantity: quantity);

  Widget _orderDetailItem(
    Map<String, dynamic> row,
    Map<String, dynamic> item,
    int index,
    bool fullProductDetails,
  ) {
    final preview = row['product_preview'] is Map
        ? row['product_preview'] as Map
        : const {};
    final image =
        [
              item['thumbnail_url'],
              item['image_url'],
              if (index == 0) preview['thumbnail_url'],
            ]
            .whereType<String>()
            .map((value) => value.trim())
            .firstWhere((value) => value.isNotEmpty, orElse: () => '');
    return card(
      title: '${item['product_name']}',
      child: Column(
        children: [
          if (fullProductDetails) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 72,
                height: 72,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ProductImage(
                    key: ValueKey('order-item-image-${row['id']}-$index'),
                    imageUrl: image,
                    fallbackIcon: Icons.inventory_2_outlined,
                    fallbackSize: 24,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          line('Quantity', item['quantity']),
          if (fullProductDetails)
            line('Variant', item['variant'] ?? 'Not recorded'),
          line('Subtotal', money(item['subtotal'])),
        ],
      ),
    );
  }

  void _showOrderDetails(
    BuildContext context,
    Map<String, dynamic> row, {
    bool fullProductDetails = false,
  }) => detail(context, 'Order ${row['code']}', [
    line(
      'Customer',
      '${row['buyer_full_name'] ?? row['buyer_name'] ?? ''}'.trim().isEmpty
          ? 'Not recorded'
          : row['buyer_full_name'] ?? row['buyer_name'],
    ),
    line('Order Status', row['status']),
    line('Payment Status', _recordedOrderValue(row['payment_status'])),
    line('Order Date', date(row['created_at'])),
    line('Receiving Method', _recordedOrderValue(row['fulfillment_label'])),
    line(
      'Receiving Progress',
      _recordedOrderValue(row['fulfillment_progress'] ?? row['status']),
    ),
    if (row['fulfillment_method'] == 'seller_delivery') ...[
      line(
        'Delivery Destination',
        _recordedOrderValue(row['delivery_destination']),
      ),
      line('Seller Delivery Started', date(row['delivery_started_at'])),
      line('Delivered', date(row['delivered_at'])),
    ],
    line('Pickup or meet-up', switch (row['fulfillment_method']) {
      'seller_delivery' => 'Campus meet-up',
      'pickup' => 'Cash on pickup',
      _ => _recordedOrderValue(row['payment_method_label']),
    }),
    line('Total', money(row['total'])),
    if (row['fulfillment_method'] != 'seller_delivery')
      line(
        'Pickup Location',
        '${row['pickup_location']}'.isEmpty
            ? 'Not recorded'
            : row['pickup_location'],
      ),
    heading('Items'),
    for (final entry in maps(row['items']).indexed)
      _orderDetailItem(row, entry.$2, entry.$1, fullProductDetails),
    _orderProgressAction(row),
  ]);

  String _recordedOrderValue(Object? value) =>
      '${value ?? ''}'.trim().isEmpty ? 'Not recorded' : '$value';

  List<Widget> orders(BuildContext context, {bool preview = false}) {
    final page = (widget.data['orders_page'] as num?)?.toInt() ?? 1;
    final pages = (widget.data['orders_pages'] as num?)?.toInt() ?? 1;
    var orderList = rows('orders');

    if (!preview && _screen._orderSearch.trim().isNotEmpty) {
      final q = _screen._orderSearch.trim().toLowerCase();
      orderList = orderList
          .where(
            (o) =>
                '${o['code']}'.toLowerCase().contains(q) ||
                '${o['buyer_name']}'.toLowerCase().contains(q) ||
                '${o['product_name']}'.toLowerCase().contains(q),
          )
          .toList();
    }
    if (!preview && _screen._orderFilter != 'all') {
      orderList = orderList
          .where(
            (o) =>
                '${o['status_key'] ?? o['status']}'.toLowerCase().replaceAll(
                  ' ',
                  '_',
                ) ==
                _screen._orderFilter,
          )
          .toList();
    }

    return [
      if (!preview) ...[
        searchField(
          'Search orders by code or customer...',
          _screen._orderSearch,
          (v) {
            _screen.change(() => _screen._orderSearch = v);
          },
        ),
        filterChips(
          options: const [
            ('All', 'all'),
            ('Pending', 'pending'),
            ('Processing', 'processing'),
            ('Ready', 'ready_for_pickup'),
            ('Completed', 'completed'),
            ('Cancelled', 'cancelled'),
          ],
          selected: _screen._orderFilter,
          onSelected: (v) => _screen.change(() => _screen._orderFilter = v),
        ),
      ],
      if (orderList.isEmpty) message('No orders yet.'),
      for (final row in preview ? orderList.take(3) : orderList)
        card(
          title: '${row['code']}',
          subtitle: '${row['product_name']} · ${row['status']}',
          child: Column(
            children: [
              line('Quantity', row['quantity']),
              line('Total', money(row['total'])),
              line('Payment', row['payment_status']),
              line(
                'Receiving Method',
                row['fulfillment_label'] ?? 'Not recorded',
              ),
              line('Placed', date(row['created_at'])),
            ],
          ),
          onTap: () => _showOrderDetails(context, row),
        ),
      if (!preview && pages > 1)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: 'Previous orders page',
              onPressed: page > 1 ? () => widget.onOrdersPage(page - 1) : null,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Text('$page / $pages'),
            IconButton(
              tooltip: 'Next orders page',
              onPressed: page < pages
                  ? () => widget.onOrdersPage(page + 1)
                  : null,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
    ];
  }

  Widget _bundleQueueEmpty() => Padding(
    key: const ValueKey('seller-bundle-suggestions-empty'),
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              border: Border.all(color: HomeAppColors.border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              LucideIcons.package,
              color: HomeAppColors.navy,
              size: 24,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'No suggestions yet',
          textAlign: TextAlign.center,
          style: InterTypography.sized(
            14,
            weight: 600,
            color: HomeAppColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Pairs show up here when the admin sends one or when customers buy your items together.',
          textAlign: TextAlign.center,
          style: InterTypography.sized(12, color: HomeAppColors.ink),
        ),
        const SizedBox(height: 16),
        for (final (number, label) in [
          (1, 'Customers order from your shop'),
          (2, 'The system finds items bought together'),
          (3, 'You review the pair and set a bundle price'),
        ]) ...[
          if (number > 1)
            const Divider(height: 1, color: HomeAppColors.bundleDivider),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Container(
                  constraints: const BoxConstraints(
                    minWidth: 20,
                    minHeight: 20,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  decoration: const BoxDecoration(
                    color: HomeAppColors.bundleDivider,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$number',
                    textAlign: TextAlign.center,
                    style: InterTypography.sized(
                      11,
                      weight: 600,
                      color: HomeAppColors.navy,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: InterTypography.sized(12, color: HomeAppColors.ink),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );

  Widget _bundleQueueGroup(
    String key,
    String title,
    int count, {
    bool review = false,
  }) => Padding(
    key: ValueKey('bundle-group-$key'),
    padding: const EdgeInsets.only(top: 12, bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: InterTypography.sized(
              13.5,
              weight: 600,
              color: HomeAppColors.navy,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: review
                ? HomeAppColors.bundlePaleGold
                : HomeAppColors.bundleDivider,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '$count',
            style: InterTypography.sized(
              12,
              weight: 600,
              color: review
                  ? HomeAppColors.todoAttentionText
                  : HomeAppColors.navy,
            ),
          ),
        ),
      ],
    ),
  );

  List<Widget> suggestions(BuildContext context, {bool preview = false}) {
    final sections = widget.data['recommendation_sections'] as Map? ?? {};
    final ownedIds = rows('products').map((p) => '${p['id']}').toSet();
    final bySource = <String, List<Map<String, dynamic>>>{};
    final errors = <String>[];
    var loadingAny = false;
    for (final source in ['admin', 'live', 'synthetic']) {
      final section = Map<String, dynamic>.from(
        sections[source] as Map? ??
            (recommendations['source'] == source ||
                    (source == 'live' && recommendations['source'] == null)
                ? recommendations
                : {'source': source, 'rows': [], 'error': false}),
      );
      final loading =
          widget.recommendationLoadingSources.contains(source) ||
          (widget.recommendationsLoading && source == 'live');
      loadingAny |= loading;
      if (!loading && section['error'] == true) errors.add(source);
      bySource[source] =
          loading ||
              section['error'] == true ||
              (source == 'synthetic' &&
                  ['not_generated', 'disabled'].contains(section['status']))
          ? []
          : maps(section['rows'])
                .where((row) {
                  final pair = maps(row['products']);
                  return pair.length == 2 &&
                      (source == 'synthetic' ||
                          pair.every((p) => ownedIds.contains('${p['id']}')));
                })
                .map((row) => {...row, 'source': source})
                .toList();
    }
    final admin = bySource['admin']!;
    final review = admin.where((row) => row['status'] == 'pending').toList();
    final ready = [
      ...admin.where((row) => row['status'] == 'accepted'),
      ...bySource['live']!,
    ];
    final history = admin
        .where((row) => ['declined', 'bundle_created'].contains(row['status']))
        .toList();
    final demo = bySource['synthetic']!;
    Widget bundleCard(
      Map<String, dynamic> row,
      SellerBundleCardVariant variant,
    ) => SellerBundleCard(
      key: ValueKey('bundle-card-${row['source']}-${row['id']}'),
      row: row,
      variant: variant,
      money: money,
      date: date,
      onAccept: widget.onAcceptRecommendation,
      onDecline: widget.onDeclineRecommendation,
      onCreate: widget.onCreateBundle,
      onDismiss: row['source'] == 'live'
          ? widget.onDismissRecommendation
          : null,
    );
    final result = <Widget>[
      if (loadingAny)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: LinearProgressIndicator(
            minHeight: 2,
            color: HomeAppColors.navy,
            backgroundColor: HomeAppColors.bundleDivider,
          ),
        ),
      for (final source in errors)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Unable to load ${source == 'admin' ? 'admin recommendations' : 'your suggestions'}.',
                  style: InterTypography.sized(12, color: HomeAppColors.ink),
                ),
              ),
              TextButton(
                key: ValueKey('bundle-retry-$source'),
                style: TextButton.styleFrom(
                  foregroundColor: HomeAppColors.navy,
                  textStyle: InterTypography.sized(
                    12,
                    weight: 600,
                    color: HomeAppColors.navy,
                  ),
                ),
                onPressed: () => widget.onRecommendationSource != null
                    ? widget.onRecommendationSource!(source)
                    : widget.onReload(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
    ];
    if (preview) {
      if (review.isNotEmpty) {
        result.add(bundleCard(review.first, SellerBundleCardVariant.review));
      } else if (ready.isNotEmpty) {
        result.add(bundleCard(ready.first, SellerBundleCardVariant.compact));
      } else if (demo.isNotEmpty) {
        result.add(bundleCard(demo.first, SellerBundleCardVariant.demo));
      } else {
        result.add(
          Container(
            key: const ValueKey('seller-bundle-preview-empty'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: HomeAppColors.bundleLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.package,
                  color: HomeAppColors.navy,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'No suggestions yet.',
                    style: InterTypography.sized(12, color: HomeAppColors.ink),
                  ),
                ),
              ],
            ),
          ),
        );
      }
      return result;
    }
    if (review.isEmpty && ready.isEmpty) {
      result.add(_bundleQueueEmpty());
      for (final row in demo.take(5)) {
        result.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: bundleCard(row, SellerBundleCardVariant.demo),
          ),
        );
      }
    } else {
      for (final (key, title, list, variant) in [
        ('review', 'Needs your review', review, SellerBundleCardVariant.review),
        ('ready', 'Ready to create', ready, SellerBundleCardVariant.compact),
      ]) {
        if (list.isEmpty) continue;
        result.add(
          _bundleQueueGroup(key, title, list.length, review: key == 'review'),
        );
        for (final row in list) {
          result.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: bundleCard(row, variant),
            ),
          );
        }
      }
    }
    // Completed decisions remain reachable after the last active task is handled.
    if (history.isNotEmpty) {
      result.add(const Divider(height: 1, color: HomeAppColors.bundleDivider));
      result.add(
        Semantics(
          expanded: _screen._showBundleHistory,
          child: TextButton(
            key: const ValueKey('bundle-group-history'),
            style: TextButton.styleFrom(
              foregroundColor: HomeAppColors.navy,
              padding: EdgeInsets.zero,
              minimumSize: const Size(48, 48),
            ),
            onPressed: () => _screen.change(
              () => _screen._showBundleHistory = !_screen._showBundleHistory,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'History',
                    style: InterTypography.sized(13.5, weight: 600),
                  ),
                ),
                Text(
                  '${history.length}',
                  style: InterTypography.sized(12, color: HomeAppColors.navy),
                ),
                const SizedBox(width: 8),
                Icon(
                  _screen._showBundleHistory
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  color: HomeAppColors.navy,
                ),
              ],
            ),
          ),
        ),
      );
      if (_screen._showBundleHistory) {
        for (final row in history) {
          result.add(bundleCard(row, SellerBundleCardVariant.history));
        }
      }
    }
    return result;
  }

  List<Map<String, dynamic>> get homeRecentOrders {
    if (widget.data['recent_orders'] is List) {
      return maps(widget.data['recent_orders']);
    }
    // Older endpoints already return the first order page newest first on Home.
    return rows('orders');
  }

  Widget _recentOrdersHeader() => Padding(
    key: const ValueKey('seller-section-orders'),
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Recent Orders',
                style: ProfileStyle.identityText(16, weight: 600),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  style: actionStyle.copyWith(
                    textStyle: WidgetStatePropertyAll(
                      ProfileStyle.identityText(14, weight: 500),
                    ),
                  ),
                  onPressed: () => widget.onNavigate(SellerDestination.orders),
                  child: _seeAllLabel,
                ),
              ),
            ),
          ],
        ),
        Text(
          'Latest orders received from buyers.',
          style: ProfileStyle.identityText(12, color: ProfileStyle.secondary),
        ),
      ],
    ),
  );

  Map get _overview => widget.data['overview'] is Map
      ? widget.data['overview'] as Map
      : const {};

  Map get _trendBadge => analytics['trend_badge'] is Map
      ? analytics['trend_badge'] as Map
      : const {};

  Widget _homeToDo() {
    final pending = _overview['pending_orders'] as int? ?? 0;
    final ready = _overview['ready_orders'] as int? ?? 0;
    final stock = _overview['stock_alerts'] as int? ?? 0;
    final days = _overview['oldest_pending_days'];
    final entries = [
      if (pending > 0)
        (
          title: 'Start preparing',
          subtitle: days == null
              ? 'Orders waiting to be prepared'
              : 'Oldest waiting $days ${days == 1 ? 'day' : 'days'}',
          count: pending,
          icon: Icons.schedule_outlined,
          destination: SellerDestination.orders,
          ready: false,
        ),
      if (ready > 0)
        (
          title: 'Ready for pickup',
          subtitle: 'Waiting for the customer',
          count: ready,
          icon: Icons.inventory_2_outlined,
          destination: SellerDestination.orders,
          ready: true,
        ),
      if (stock > 0)
        (
          title: 'Low or out of stock',
          subtitle: 'Restock to keep selling',
          count: stock,
          icon: Icons.warning_amber_rounded,
          destination: SellerDestination.inventory,
          ready: false,
        ),
    ];
    return Column(
      key: const ValueKey('seller-home-todo-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 8),
          child: Text('To do', style: InterTypography.sized(16, weight: 600)),
        ),
        Material(
          key: const ValueKey('seller-home-todo'),
          color: HomeAppColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: HomeAppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              if (entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        color: HomeAppColors.navy,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "You're all caught up",
                              style: InterTypography.sized(13, weight: 600),
                            ),
                            Text(
                              'New orders and stock alerts will show here.',
                              style: InterTypography.sized(
                                12,
                                color: HomeAppColors.secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              for (var i = 0; i < entries.length; i++) ...[
                if (i > 0)
                  const Divider(height: 1, color: HomeAppColors.border),
                InkWell(
                  key: ValueKey(
                    'seller-todo-${entries[i].destination.name}-$i',
                  ),
                  onTap: () => widget.onNavigate(entries[i].destination),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: entries[i].ready
                                ? HomeAppColors.trendNeutralBg
                                : HomeAppColors.warningBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            entries[i].icon,
                            size: 18,
                            color: entries[i].ready
                                ? HomeAppColors.navy
                                : HomeAppColors.todoAttentionText,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entries[i].title,
                                style: InterTypography.sized(13, weight: 600),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                entries[i].subtitle,
                                style: InterTypography.sized(
                                  12,
                                  color: HomeAppColors.secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: entries[i].ready
                                ? HomeAppColors.navy
                                : HomeAppColors.gold,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${entries[i].count}',
                            style: InterTypography.sized(
                              12,
                              weight: 600,
                              color: entries[i].ready
                                  ? HomeAppColors.white
                                  : HomeAppColors.todoAttentionText,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.chevron_right,
                          size: 16,
                          color: HomeAppColors.navy,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  static const _shortMonths = [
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

  String _formatShareDate(Object? iso) {
    final parsed = iso is String ? DateTime.tryParse(iso)?.toLocal() : null;
    if (parsed == null) return '';
    return 'Shared ${_shortMonths[parsed.month - 1]} ${parsed.day}';
  }

  Widget _insightStatCell(String label, String value) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: HomeAppColors.bundleLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: HomeAppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: InterTypography.sized(11.5, color: HomeAppColors.ink)),
          const SizedBox(height: 2),
          Text(
            value,
            style: InterTypography.sized(15, weight: 600, color: HomeAppColors.navy),
          ),
        ],
      ),
    ),
  );

  Widget _adminInsightEntry(Map<String, dynamic> share) {
    final summary = share['summary'] is Map
        ? Map<String, dynamic>.from(share['summary'] as Map)
        : const <String, dynamic>{};
    final sharedText = _formatShareDate(share['shared_at']);
    final periodLabel = (share['period_label'] ?? '').toString().trim();
    final subtitleParts = [
      if (sharedText.isNotEmpty) sharedText,
      if (periodLabel.isNotEmpty) periodLabel,
    ];
    final topProduct = summary['top_product'] is Map
        ? Map<String, dynamic>.from(summary['top_product'] as Map)
        : null;
    final topName = (topProduct?['name'] ?? '').toString().trim();
    final lowStock = summary['low_stock'] is List
        ? (summary['low_stock'] as List)
              .map((item) => item.toString().trim())
              .where((item) => item.isNotEmpty)
              .toList()
        : const <String>[];
    final expiring = summary['expiring'] is List
        ? (summary['expiring'] as List)
              .map((item) => item.toString().trim())
              .where((item) => item.isNotEmpty)
              .toList()
        : const <String>[];
    final note = (share['note'] ?? '').toString().trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (subtitleParts.isNotEmpty) ...[
          Text(
            subtitleParts.join(' · '),
            style: InterTypography.sized(12.5, color: HomeAppColors.ink),
          ),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            _insightStatCell('Revenue', money(summary['revenue'])),
            const SizedBox(width: 8),
            _insightStatCell(
              'Completed orders',
              '${summary['completed_orders'] ?? 0}',
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _insightStatCell('Units sold', '${summary['units_sold'] ?? 0}'),
            const SizedBox(width: 8),
            _insightStatCell(
              'Pending orders',
              '${summary['pending_orders'] ?? 0}',
            ),
          ],
        ),
        if (topName.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            'Top product: $topName · ${topProduct?['units'] ?? 0} sold',
            style: InterTypography.sized(12.5, color: HomeAppColors.ink),
          ),
        ],
        if (lowStock.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'Low stock: ${lowStock.join(', ')}',
            style: InterTypography.sized(12.5, color: HomeAppColors.ink),
          ),
        ],
        if (expiring.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'Expiring soon: ${expiring.join(', ')}',
            style: InterTypography.sized(12.5, color: HomeAppColors.ink),
          ),
        ],
        if (note.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFEEF0F8),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '"$note"',
              style: InterTypography.sized(12.5, color: HomeAppColors.ink),
            ),
          ),
        ],
      ],
    );
  }

  Widget _adminInsightsCard() {
    final raw = widget.data['admin_insights'];
    final shares = raw is List
        ? raw
              .whereType<Map>()
              .map((row) => Map<String, dynamic>.from(row))
              .toList()
        : const <Map<String, dynamic>>[];
    if (shares.isEmpty) return const SizedBox.shrink();
    final latest = shares.first;
    final earlier = shares.skip(1).take(2).toList();
    return Container(
      key: const ValueKey('seller-admin-insights-card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: HomeAppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: HomeAppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.sparkles,
                size: 18,
                color: HomeAppColors.navy,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'From CampusHub admin',
                  style: InterTypography.sized(
                    15,
                    weight: 600,
                    color: HomeAppColors.navy,
                  ),
                ),
              ),
              if (latest['is_new'] == true)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: HomeAppColors.bundlePaleGold,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'New',
                    style: InterTypography.sized(
                      11.5,
                      weight: 600,
                      color: HomeAppColors.todoAttentionText,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          _adminInsightEntry(latest),
          if (earlier.isNotEmpty) ...[
            const SizedBox(height: 10),
            InkWell(
              key: const ValueKey('seller-admin-insights-toggle'),
              onTap: () => _screen.change(
                () => _screen._showEarlierShares = !_screen._showEarlierShares,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _screen._showEarlierShares
                          ? 'Hide earlier shares'
                          : 'See earlier shares',
                      style: InterTypography.sized(
                        13,
                        weight: 600,
                        color: HomeAppColors.navy,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      _screen._showEarlierShares
                          ? Icons.expand_less
                          : Icons.expand_more,
                      size: 18,
                      color: HomeAppColors.navy,
                    ),
                  ],
                ),
              ),
            ),
            if (_screen._showEarlierShares)
              for (final share in earlier) ...[
                const Divider(height: 20, color: HomeAppColors.border),
                _adminInsightEntry(share),
              ],
          ],
        ],
      ),
    );
  }

  List<Widget> homeHighlights(BuildContext context) => [
    _homeToDo(),
    const SizedBox(height: 16),
    if (widget.data['admin_insights'] is List &&
        (widget.data['admin_insights'] as List).isNotEmpty) ...[
      _adminInsightsCard(),
      const SizedBox(height: 16),
    ],
    LayoutBuilder(
      key: const ValueKey('seller-sales-overview-header'),
      builder: (context, constraints) {
        final title = Text(
          'Sales Overview',
          style: InterTypography.sized(16, weight: 600),
        );
        final titlePainter = TextPainter(
          text: TextSpan(
            text: 'Sales Overview',
            style: DefaultTextStyle.of(context).style.merge(title.style),
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final fitsInOneRow =
            titlePainter.width + 8 + _salesPeriodWidth() <=
            constraints.maxWidth;
        titlePainter.dispose();
        if (!fitsInOneRow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title,
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: salesPeriod(compact: true),
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: title),
            const SizedBox(width: 8),
            salesPeriod(compact: true),
          ],
        );
      },
    ),
    const SizedBox(height: 12),
    _salesOverviewBanner(),
    const SizedBox(height: 12),
    Text(
      '${analytics['label']}',
      style: InterTypography.sized(12, color: HomeAppColors.secondaryText),
    ),
    const SizedBox(height: 8),
    LayoutBuilder(
      builder: (context, constraints) {
        final labelSize = MediaQuery.textScalerOf(context).scale(12);
        final columns = constraints.maxWidth >= 330 && labelSize <= 16
            ? 3
            : constraints.maxWidth >= 280 && labelSize <= 18
            ? 2
            : 1;
        final overview = widget.data['overview'] is Map
            ? widget.data['overview'] as Map
            : const {};
        final entries = <_SellerOverviewMetric>[
          _SellerOverviewMetric(
            title: 'Completed',
            value: '${analytics['completed_orders'] ?? 0}',
            icon: Iconsax.tick_circle_copy,
          ),
          _SellerOverviewMetric(
            title: 'Cancelled',
            value: '${analytics['cancelled_orders'] ?? 0}',
            icon: Icons.cancel_outlined,
          ),
          _SellerOverviewMetric(
            title: 'Pending now',
            value: '${overview['pending_orders'] ?? 0}',
            icon: Iconsax.clock_copy,
          ),
        ];
        final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
        double measured(String text, TextStyle style) {
          final painter = TextPainter(
            text: TextSpan(
              text: text,
              style: DefaultTextStyle.of(context).style.merge(style),
            ),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout(maxWidth: (width - 24).clamp(1, double.infinity));
          final height = painter.height;
          painter.dispose();
          return height;
        }

        final labelHeight = entries
            .map(
              (m) => measured(m.title, InterTypography.sized(12, weight: 500)),
            )
            .reduce((a, b) => a > b ? a : b);
        final valueHeight = entries
            .map(
              (m) => measured(m.value, InterTypography.sized(22, weight: 700)),
            )
            .reduce((a, b) => a > b ? a : b);
        final height = 24 + 20 + 8 + labelHeight + 8 + valueHeight;
        return Column(
          children: [
            for (var i = 0; i < entries.length; i += columns) ...[
              if (i > 0) const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (
                      var j = i;
                      j < i + columns && j < entries.length;
                      j++
                    ) ...[
                      if (j > i) const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: height,
                          child: _overviewMetricCard(entries[j], labelHeight),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    ),
    sectionHeader(
      'Suggested Product Bundles',
      SellerDestination.recommendations,
    ),
    ...suggestions(context, preview: true),
    _recentOrdersHeader(),
    SellerRecentOrders(
      orders: homeRecentOrders,
      money: money,
      date: date,
      onDetails: (row) =>
          _showOrderDetails(context, row, fullProductDetails: true),
    ),
    sectionHeader(
      'Inventory Alerts',
      SellerDestination.inventory,
      identity: true,
    ),
    ...inventory(attention: true),
    const SizedBox(height: 12),
    card(
      title: 'Sales Trend',
      child: SellerSalesTrend(
        trend: analytics['trend'] is Map ? analytics['trend'] as Map : const {},
      ),
    ),
    if (_banner != null) ...[const SizedBox(height: 16), _banner!],
  ];

  Widget _salesOverviewBanner() => Material(
    key: const ValueKey('seller-total-sales-banner'),
    color: HomeAppColors.navy,
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => widget.onNavigate(SellerDestination.analytics),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Iconsax.wallet_2_copy,
                  size: 20,
                  color: HomeAppColors.gold,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Total Sales',
                    style: InterTypography.sized(
                      14,
                      weight: 600,
                      color: Colors.white,
                    ),
                  ),
                ),
                SizedBox(
                  width: 24,
                  height: 20,
                  child: widget.salesRefreshing
                      ? const Center(
                          child: SizedBox(
                            key: ValueKey('seller-sales-loading'),
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                              semanticsLabel: 'Updating sales',
                            ),
                          ),
                        )
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  money(analytics['revenue']),
                  style: InterTypography.sized(
                    26,
                    weight: 700,
                    color: Colors.white,
                  ),
                ),
                _SalesTrendBadge(data: _trendBadge),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _trendBadge['visible'] == true
                  ? '${_trendBadge['comparison_text']} · completed and paid orders'
                  : '${analytics['label']} · Completed and paid orders',
              style: InterTypography.sized(12, color: Colors.white),
            ),
            if (analytics['completed_orders'] == 0) ...[
              const SizedBox(height: 8),
              Text(
                'No completed paid sales in this period.',
                style: InterTypography.sized(12, color: Colors.white),
              ),
            ],
            if (widget.salesError != null) _salesRefreshFeedback(dark: true),
          ],
        ),
      ),
    ),
  );

  Widget _salesRefreshFeedback({bool dark = false}) => Row(
    key: const ValueKey('seller-sales-refresh-feedback'),
    children: [
      if (widget.salesRefreshing)
        const Padding(
          padding: EdgeInsets.only(right: 8),
          child: SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              semanticsLabel: 'Updating sales',
            ),
          ),
        ),
      Expanded(
        child: Text(
          widget.salesError ?? 'Updating sales…',
          style: _text(12, color: dark ? Colors.white : HomeAppColors.navy),
        ),
      ),
      if (widget.salesError != null)
        TextButton(
          key: const ValueKey('seller-sales-retry'),
          onPressed: widget.onSalesRetry,
          style: TextButton.styleFrom(
            foregroundColor: dark ? Colors.white : HomeAppColors.navy,
          ),
          child: const Text('Retry'),
        ),
    ],
  );

  Widget _overviewMetricCard(
    _SellerOverviewMetric metric,
    double labelHeight,
  ) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: HomeAppColors.border),
    ),
    child: InkWell(
      onTap: () => widget.onNavigate(SellerDestination.orders),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Icon(metric.icon, size: 20, color: HomeAppColors.navy),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: labelHeight,
              child: Text(
                metric.title,
                style: InterTypography.sized(
                  12,
                  weight: 500,
                  color: HomeAppColors.secondaryText,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              metric.value,
              style: InterTypography.sized(
                22,
                weight: 700,
                color: HomeAppColors.navy,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  List<Widget> overview(BuildContext context) => [...homeHighlights(context)];

  Widget sectionHeader(
    String title,
    SellerDestination destination, {
    bool identity = false,
  }) => Padding(
    key: ValueKey('seller-section-${destination.name}'),
    padding: const EdgeInsets.only(top: 16, bottom: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: identity
                ? ProfileStyle.identityText(16, weight: 600)
                : InterTypography.sized(16, weight: 600),
          ),
        ),
        TextButton(
          style: identity
              ? actionStyle.copyWith(
                  textStyle: WidgetStatePropertyAll(
                    ProfileStyle.identityText(12, weight: 500),
                  ),
                )
              : actionStyle,
          onPressed: () => widget.onNavigate(destination),
          child: _seeAllLabel,
        ),
      ],
    ),
  );

  TextStyle get _salesPeriodLabelStyle =>
      _text(12, weight: 500).copyWith(letterSpacing: 0);

  double _salesPeriodWidth() {
    var width = 94.0;
    final label =
        _homeSalesPeriods['${analytics['period']}'] ?? '${analytics['label']}';
    for (final text in {..._homeSalesPeriods.values, label}) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: _salesPeriodLabelStyle),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      // Padding (24), chevron (16), gap (6), and rounding allowance (2).
      final requiredWidth = painter.width.ceilToDouble() + 48;
      if (requiredWidth > width) width = requiredWidth;
      painter.dispose();
    }
    return width;
  }

  Widget salesPeriod({bool compact = false}) {
    if (compact) {
      final label =
          _homeSalesPeriods['${analytics['period']}'] ??
          '${analytics['label']}';
      final labelStyle = _salesPeriodLabelStyle;
      final controlWidth = _salesPeriodWidth();
      final theme = Theme.of(context);
      return Theme(
        data: theme.copyWith(
          iconTheme: theme.iconTheme.copyWith(
            size: 14,
            color: HomeAppColors.navy,
          ),
          listTileTheme: theme.listTileTheme.copyWith(
            minLeadingWidth: 14,
            horizontalTitleGap: 6,
            minTileHeight: 48,
            minVerticalPadding: 0,
            iconColor: HomeAppColors.navy,
          ),
        ),
        child: Semantics(
          value: label,
          child: PopupMenuButton<String>(
            tooltip: 'Filter sales period',
            position: PopupMenuPosition.under,
            offset: const Offset(0, 8),
            color: Colors.white,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            menuPadding: EdgeInsets.zero,
            constraints: BoxConstraints.tightFor(width: controlWidth),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: HomeAppColors.border),
            ),
            onSelected: widget.onPeriod,
            itemBuilder: (_) => [
              for (final period in _homeSalesPeriods.entries)
                CheckedPopupMenuItem<String>(
                  value: period.key,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  checked: period.key == '${analytics['period']}',
                  child: Text(
                    period.value,
                    style: labelStyle,
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
            ],
            child: Container(
              key: const ValueKey('seller-sales-period-control'),
              width: controlWidth,
              constraints: const BoxConstraints(minWidth: 94, minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: HomeAppColors.border),
                borderRadius: BorderRadius.circular(50),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      style: labelStyle,
                      maxLines: 1,
                      softWrap: false,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Iconsax.arrow_down_1_copy,
                    size: 16,
                    color: HomeAppColors.navy,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return DropdownButtonFormField<String>(
      isExpanded: true,
      style: _text(13, weight: 500),
      initialValue: '${analytics['period']}',
      decoration: InputDecoration(
        labelText: 'Sales period',
        labelStyle: _text(12, weight: 500),
        border: const OutlineInputBorder(),
      ),
      items: [
        // A rolling period selected on Home must remain valid on this page.
        if (!_salesPeriods.containsKey('${analytics['period']}'))
          DropdownMenuItem(
            value: '${analytics['period']}',
            child: Text('${analytics['label']}'),
          ),
        for (final period in _salesPeriods.entries)
          DropdownMenuItem(value: period.key, child: Text(period.value)),
      ],
      onChanged: (value) {
        if (value != null) widget.onPeriod(value);
      },
    );
  }

  List<Widget> salesAnalytics() => [
    salesPeriod(),
    if (widget.salesRefreshing || widget.salesError != null)
      _salesRefreshFeedback(),
    heading('Completed and Paid Orders'),
    line('Marketplace Sales', money(analytics['revenue'])),
    line('Completed Orders', analytics['completed_orders']),
    line('Units Sold', analytics['units_sold']),
    line('Average Order Value', money(analytics['average_order_value'])),
    heading('Top Selling Products'),
    if (maps(analytics['top_products']).isEmpty)
      message('No completed paid sales in this period.'),
    for (final row in maps(analytics['top_products']))
      card(
        title: '${row['product']}',
        child: Column(
          children: [
            line('Units Sold', row['units']),
            line('Sales', row['sales']),
          ],
        ),
      ),
    heading('Sales by Day'),
    for (
      var i = 0;
      i < ((analytics['trend'] as Map)['labels'] as List).length;
      i++
    )
      line(
        '${(analytics['trend'] as Map)['labels'][i]}',
        money((analytics['trend'] as Map)['sales'][i]),
      ),
  ];

  Widget _buildView(BuildContext context) => Theme(
    data: _homeTypography
        ? InterTypography.theme(Theme.of(context))
        : Theme.of(context),
    child: _buildContent(context),
  );

  Widget _buildContent(BuildContext context) => widget.homeHighlightsOnly
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: homeHighlights(context),
        )
      : widget.destination == SellerDestination.products
      ? _myProducts(context)
      : ListView(
          key: PageStorageKey('seller-${widget.destination.name}'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: switch (widget.destination) {
            SellerDestination.overview => overview(context),
            SellerDestination.products => productList(context),
            SellerDestination.inventory => inventory(),
            SellerDestination.bundles => productList(context, bundles: true),
            SellerDestination.orders => orders(context),
            SellerDestination.recommendations => suggestions(context),
            SellerDestination.analytics => salesAnalytics(),
            _ => const <Widget>[],
          },
        );
}

class _SalesTrendBadge extends StatelessWidget {
  const _SalesTrendBadge({required this.data});

  final Map data;

  @override
  Widget build(BuildContext context) {
    if (data['visible'] != true) return const SizedBox.shrink();
    final (color, background) = switch (data['performance']) {
      'positive' => (
        HomeAppColors.trendPositive,
        HomeAppColors.trendPositiveBg,
      ),
      'negative' => (
        HomeAppColors.trendNegative,
        HomeAppColors.trendNegativeBg,
      ),
      _ => (HomeAppColors.trendNeutral, HomeAppColors.trendNeutralBg),
    };
    final icon = switch (data['direction']) {
      'up' => Icons.trending_up,
      'down' => Icons.trending_down,
      _ => Icons.trending_flat,
    };
    return Semantics(
      container: true,
      label: 'Sales ${data['label']} ${data['comparison_text']}',
      excludeSemantics: true,
      child: Container(
        key: const ValueKey('seller-sales-trend-badge'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Wrap(
          spacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(icon, size: 14, color: color),
            Text(
              '${data['label']}',
              style: InterTypography.sized(12, weight: 600, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

class _SellerOverviewMetric {
  const _SellerOverviewMetric({
    required this.title,
    required this.value,
    required this.icon,
  });
  final String title;
  final String value;
  final IconData icon;
}
