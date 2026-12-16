import 'dart:async';
import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/app_typography.dart';

import '../widgets/home/home_preview_cards.dart';
import '../widgets/navigation/drawer_route.dart';
import '../widgets/navigation/seller_drawer.dart';
import '../widgets/product_image.dart';
import '../widgets/seller/seller_sales_trend.dart';
import '../widgets/seller/seller_sales_bars.dart';
import '../widgets/seller/seller_recent_orders.dart';
import '../widgets/seller/seller_bundle_card.dart';
import '../widgets/seller/seller_inventory_alert.dart';
import '../widgets/seller/seller_empty_state_card.dart';
import '../widgets/seller/seller_shop_card.dart';
import '../widgets/seller/sales_statement_button.dart';
import '../widgets/orders/order_proof_dialog.dart';
import '../config/api_config.dart';
import '../widgets/profile/profile_widgets.dart';
import '../services/seller_application_service.dart';
import 'how_bundle_suggestions_work_page.dart';
import 'seller_edit_product_page.dart';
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
    this.service = const SellerApplicationService(),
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
  final SellerApplicationService service;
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
  final _inventorySearchController = TextEditingController();

  @override
  void didUpdateWidget(covariant SellerWorkspaceContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.destination == SellerDestination.inventory &&
        widget.destination != SellerDestination.inventory) {
      _screen._inventoryProductId = null;
      _screen._inventoryFilter = 'all';
      _screen._inventorySearch = '';
      _inventorySearchController.clear();
    }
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
    _inventorySearchController.dispose();
    super.dispose();
  }

  static String _receivedLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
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
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final time =
        '$hour:${date.minute.toString().padLeft(2, '0')} ${date.hour < 12 ? 'AM' : 'PM'}';
    final dayLabel = day == today
        ? 'Today'
        : day == today.subtract(const Duration(days: 1))
        ? 'Yesterday'
        : '${months[date.month - 1]} ${date.day}, ${date.year}';
    return '$dayLabel, $time';
  }

  Future<void> _receiveStock(Map<String, dynamic> row) async {
    final service = widget.service;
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
    // Stock method is a product setting: shown read-only here and sent unchanged.
    final method =
        '${draft?['inventory_method'] ?? row['inventory_method'] ?? 'simple'}';
    final onHand = int.tryParse('${row['on_hand']}') ?? 0;
    var busy = false;
    String? error;
    final form = GlobalKey<FormState>();
    const navy = HomeAppColors.navy;
    const ink = Color(0xFF17172A);
    const line = Color(0xFFE2E8F0);
    final messenger = ScaffoldMessenger.of(context);
    var added = 0;

    InputDecoration field(String hint) => InputDecoration(
      hintText: hint,
      hintStyle: _text(13, color: ink),
      counterText: '',
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: navy, width: 1.5),
      ),
    );

    Widget label(String text, {bool required = false}) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text.rich(
        TextSpan(
          text: text,
          children: [
            if (required)
              const TextSpan(
                text: ' *',
                style: TextStyle(color: Color(0xFFB42318)),
              ),
          ],
        ),
        style: _text(13, weight: 500, color: navy),
      ),
    );

    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, update) {
          final qty = int.tryParse(quantity.text.trim()) ?? 0;
          void step(int delta) {
            final next = ((int.tryParse(quantity.text.trim()) ?? 0) + delta)
                .clamp(1, 999999);
            update(() => quantity.text = '$next');
          }

          return PopScope(
            canPop: !busy,
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                  child: Form(
                    key: form,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: line,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        Text(
                          'Receive Stock',
                          style: _text(17, weight: 600, color: navy),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF6F7FC),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: SizedBox(
                                  width: 44,
                                  height: 44,
                                  child: ProductImage(
                                    imageUrl:
                                        '${row['thumbnail_url'] ?? row['image_url'] ?? ''}',
                                    fallbackIcon: Iconsax.box_1_copy,
                                    fallbackColor: navy,
                                    fallbackSize: 22,
                                    backgroundColor: const Color(0xFFEEF0F8),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${row['product_name']}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: _text(
                                        14,
                                        weight: 600,
                                        color: navy,
                                      ),
                                    ),
                                    Text(
                                      [
                                        if ('${row['name'] ?? ''}'
                                            .trim()
                                            .isNotEmpty)
                                          '${row['name']}'.trim(),
                                        'SKU: ${row['sku']}',
                                      ].join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: _text(12, color: ink),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text('Current', style: _text(11, color: ink)),
                                  Text(
                                    '$onHand pcs',
                                    style: _text(15, weight: 600, color: navy),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        label('Quantity Received', required: true),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                qty > 0
                                    ? '\u2192 New total: ${onHand + qty} pcs'
                                    : '',
                                style: _text(
                                  12,
                                  weight: qty > 0 ? 500 : 400,
                                  color: qty > 0
                                      ? const Color(0xFF085041)
                                      : ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              height: 36,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEEF0F8),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Semantics(
                                    button: true,
                                    label: 'Decrease quantity',
                                    child: InkWell(
                                      key: const ValueKey(
                                        'receive-stock-minus',
                                      ),
                                      onTap: busy ? null : () => step(-1),
                                      customBorder: const CircleBorder(),
                                      child: const SizedBox(
                                        width: 34,
                                        height: 34,
                                        child: Icon(
                                          LucideIcons.minus,
                                          size: 16,
                                          color: navy,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 44,
                                    child: TextFormField(
                                      controller: quantity,
                                      enabled: !busy,
                                      keyboardType: TextInputType.number,
                                      textAlign: TextAlign.center,
                                      style: _text(
                                        14,
                                        weight: 600,
                                        color: navy,
                                      ),
                                      decoration: const InputDecoration(
                                        border: InputBorder.none,
                                        isDense: true,
                                        contentPadding: EdgeInsets.zero,
                                        hintText: '0',
                                        errorStyle: TextStyle(
                                          height: 0,
                                          fontSize: 0,
                                        ),
                                      ),
                                      onChanged: (_) => update(() {}),
                                      validator: (value) =>
                                          (int.tryParse(value ?? '') ?? 0) > 0
                                          ? null
                                          : 'Enter a positive whole quantity.',
                                    ),
                                  ),
                                  Semantics(
                                    button: true,
                                    label: 'Increase quantity',
                                    child: InkWell(
                                      key: const ValueKey('receive-stock-plus'),
                                      onTap: busy ? null : () => step(1),
                                      customBorder: const CircleBorder(),
                                      child: const SizedBox(
                                        width: 34,
                                        height: 34,
                                        child: Icon(
                                          LucideIcons.plus,
                                          size: 16,
                                          color: navy,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        label('Received'),
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: busy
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
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(color: line),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.calendar_today_outlined,
                                  size: 16,
                                  color: navy,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _receivedLabel(date),
                                    style: _text(13, color: ink),
                                  ),
                                ),
                                Text(
                                  'Change',
                                  style: _text(13, weight: 600, color: navy),
                                ),
                              ],
                            ),
                          ),
                        ),
                        label('Batch Name (Optional)'),
                        TextFormField(
                          controller: reference,
                          enabled: !busy,
                          maxLength: 150,
                          style: _text(14, color: navy),
                          decoration: field('e.g., Morning batch'),
                        ),
                        label('Notes (Optional)'),
                        TextFormField(
                          controller: notes,
                          enabled: !busy,
                          maxLength: 500,
                          maxLines: 2,
                          style: _text(14, color: navy),
                          decoration: field('e.g., Freshly made today'),
                        ),
                        if (error != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            error!,
                            semanticsLabel: error,
                            style: _text(12, color: const Color(0xFFB42318)),
                          ),
                        ],
                        const SizedBox(height: 18),
                        FilledButton(
                          key: const ValueKey('receive-stock-submit'),
                          style: FilledButton.styleFrom(
                            backgroundColor: navy,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            textStyle: _text(14, weight: 600),
                          ),
                          onPressed: busy
                              ? null
                              : () async {
                                  if (!form.currentState!.validate()) {
                                    update(
                                      () => error =
                                          'Enter a positive whole quantity.',
                                    );
                                    return;
                                  }
                                  update(() {
                                    busy = true;
                                    error = null;
                                  });
                                  try {
                                    await service.receiveStock({
                                      'sku': row['sku_id'],
                                      'quantity': quantity.text.trim(),
                                      'reference': reference.text.trim(),
                                      'received_at': date
                                          .toUtc()
                                          .toIso8601String(),
                                      'notes': notes.text.trim(),
                                      'inventory_method': method,
                                    });
                                    if (!sheetContext.mounted) return;
                                    added =
                                        int.tryParse(quantity.text.trim()) ?? 0;
                                    Navigator.pop(sheetContext);
                                    widget.onReload();
                                  } catch (failure) {
                                    if (sheetContext.mounted) {
                                      update(() {
                                        busy = false;
                                        error =
                                            failure
                                                is SellerApplicationException
                                            ? failure.message
                                            : 'Unable to record receipt. Retry the same draft.';
                                      });
                                    }
                                  }
                                },
                          child: Text(
                            busy
                                ? 'Recording…'
                                : qty > 0
                                ? 'Add $qty to Stock'
                                : 'Add to Stock',
                          ),
                        ),
                        const SizedBox(height: 4),
                        TextButton(
                          onPressed: busy
                              ? null
                              : () => Navigator.pop(sheetContext),
                          style: TextButton.styleFrom(
                            foregroundColor: navy,
                            textStyle: _text(13, weight: 600),
                          ),
                          child: const Text('Cancel'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    if (added > 0) {
      messenger.showSnackBar(
        SnackBar(content: Text('Added $added pcs to ${row['product_name']}')),
      );
    }
    // The sheet's closing animation still rebuilds its fields after the
    // future completes, so dispose the controllers only after it finishes.
    Future<void>.delayed(const Duration(milliseconds: 600), () {
      quantity.dispose();
      reference.dispose();
      notes.dispose();
    });
  }

  /// The one fulfillment step a seller can record next, or null when none.
  static String? _nextOrderAction(Map<String, dynamic> row) {
    final status = '${row['status_key'] ?? ''}';
    final delivery = row['fulfillment_method'] == 'seller_delivery';
    return status == 'pending'
        ? 'start_processing'
        : status == 'processing'
        ? 'ready'
        : status == 'ready_for_pickup' &&
              delivery &&
              row['delivered_at'] == null
        ? (row['delivery_started_at'] == null ? 'start_delivery' : 'delivered')
        // Ready (picked up, or delivered): seller records cash + proof photo.
        : status == 'ready_for_pickup'
        ? 'complete'
        : null;
  }

  /// Seller: buyer paid cash and got the order -> Completed + Paid, with proof.
  Future<void> _completeOrder(
    Map<String, dynamic> row, {
    bool fromDetails = true,
  }) async {
    if (_screen._orderActionPending) return;
    final id = int.tryParse('${row['id']}');
    if (id == null) return;
    final completed = '${row['status_key']}' == 'completed';
    final buyerConfirmed = row['buyer_received_at'] != null;
    final done = await showOrderProofDialog(
      context,
      icon: completed ? Icons.photo_camera_outlined : Icons.task_alt_rounded,
      title: completed ? 'Add Proof Photo' : 'Complete Order?',
      message: completed
          ? 'Take a photo of the handover for Order #${row['code']}.'
          : buyerConfirmed
          ? 'The buyer confirmed receiving Order #${row['code']}. Add a handover photo (optional) and complete it.'
          : 'Did the buyer pay ${money(row['total'])} in cash and receive Order #${row['code']}? Take a photo of the handover as proof.',
      confirmLabel: completed ? 'Save Photo' : 'Complete Order',
      // Required unless the buyer already confirmed receipt.
      photoRequired: completed || !buyerConfirmed,
      onSubmit: (photo) =>
          const SellerApplicationService().completeOrder(id, photo),
    );
    if (!done || !mounted) return;
    if (fromDetails) Navigator.of(context).pop();
    widget.onReload();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          completed
              ? 'Proof photo saved for ${row['code']}.'
              : 'Order ${row['code']} is completed and paid.',
        ),
      ),
    );
  }

  /// Placed -> Processing -> Ready -> Received -> Completed, from the order row.
  Widget _sellerOrderTimeline(Map<String, dynamic> row) {
    final status = '${row['status_key'] ?? ''}';
    final delivery = row['fulfillment_method'] == 'seller_delivery';
    String stamp(Object? raw) {
      final value = DateTime.tryParse('${raw ?? ''}')?.toLocal();
      if (value == null) return '';
      final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
      final minute = value.minute.toString().padLeft(2, '0');
      return '${date(raw)} $hour:$minute ${value.hour < 12 ? 'AM' : 'PM'}';
    }

    final cancelled = status == 'cancelled';
    final steps = cancelled
        ? [
            ('Order Placed', stamp(row['created_at']), true),
            ('Cancelled', stamp(row['cancelled_at']), true),
          ]
        : [
            ('Order Placed', stamp(row['created_at']), true),
            (
              'Processing',
              '',
              ['processing', 'ready_for_pickup', 'completed'].contains(status),
            ),
            (
              delivery ? 'Ready for Delivery' : 'Ready for Pickup',
              delivery && row['delivered_at'] != null
                  ? 'Delivered ${stamp(row['delivered_at'])}'
                  : '',
              ['ready_for_pickup', 'completed'].contains(status),
            ),
            (
              'Received by Buyer',
              stamp(row['buyer_received_at']),
              row['buyer_received_at'] != null || status == 'completed',
            ),
            (
              'Completed',
              [
                stamp(row['completed_at']),
                if ('${row['completion_photo_url'] ?? ''}'.isNotEmpty)
                  'Proof photo saved',
              ].where((part) => part.isNotEmpty).join(' · '),
              status == 'completed',
            ),
          ];
    // Handover proof lives on the Completed row: a Take Photo button while
    // it can still be added, then a thumbnail of the saved photo.
    final photoUrl = '${row['completion_photo_url'] ?? ''}';
    final canAddPhoto =
        !cancelled &&
        photoUrl.isEmpty &&
        (status == 'ready_for_pickup' || status == 'completed');
    Widget? photoSlot() {
      if (photoUrl.isNotEmpty) {
        final url = photoUrl.startsWith('http')
            ? photoUrl
            : '${ApiConfig.effectiveBaseUrl}$photoUrl';
        return InkWell(
          key: const ValueKey('seller-order-proof-thumb'),
          borderRadius: BorderRadius.circular(8),
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => Dialog(
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: InteractiveViewer(child: Image.network(url)),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(
              url,
              width: 44,
              height: 44,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox(
                width: 44,
                height: 44,
                child: Icon(Icons.image_outlined, color: HomeAppColors.navy),
              ),
            ),
          ),
        );
      }
      if (!canAddPhoto) return null;
      return OutlinedButton.icon(
        key: const ValueKey('seller-order-take-photo'),
        onPressed: _screen._orderActionPending
            ? null
            : () => _completeOrder(row),
        style: OutlinedButton.styleFrom(
          foregroundColor: HomeAppColors.navy,
          side: const BorderSide(color: HomeAppColors.navy),
          minimumSize: const Size(0, 34),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          textStyle: _orderText(12, weight: FontWeight.w600),
        ),
        icon: const Icon(Icons.photo_camera_outlined, size: 16),
        label: const Text('Take Photo'),
      );
    }

    final proof = photoSlot();
    return Container(
      key: const ValueKey('seller-order-timeline'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _orderBorder),
      ),
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++)
            Builder(
              builder: (_) {
                final done = steps[i].$3;
                final isCancelledStep = cancelled && i == 1;
                final current =
                    !done && !cancelled && (i == 0 || steps[i - 1].$3);
                final last = i == steps.length - 1;
                final stepColor = isCancelledStep
                    ? const Color(0xFFB42318)
                    : done
                    ? HomeAppColors.navy
                    : current
                    ? HomeAppColors.gold
                    : HomeAppColors.border;
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 24,
                        child: Column(
                          children: [
                            Icon(
                              isCancelledStep
                                  ? Icons.cancel
                                  : done
                                  ? Icons.check_circle
                                  : current
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_unchecked,
                              size: 20,
                              color: stepColor,
                            ),
                            if (!last)
                              Expanded(
                                child: VerticalDivider(
                                  color: done
                                      ? HomeAppColors.navy
                                      : HomeAppColors.border,
                                  thickness: 1.5,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: last ? 0 : 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                steps[i].$1,
                                style: _orderText(
                                  13.5,
                                  color: HomeAppColors.navy,
                                  weight: done || current
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                              if (steps[i].$2.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(steps[i].$2, style: _orderText(12)),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (last && proof != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Align(
                            alignment: Alignment.topRight,
                            child: proof,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Future<void> _advanceOrder(
    Map<String, dynamic> row,
    String action, {
    bool fromDetails = true,
  }) async {
    if (_screen._orderActionPending) return;
    final code = '${row['code']}';
    final (title, body, confirmLabel) = switch (action) {
      'start_processing' => (
        'Start Preparing?',
        'Order #$code moves to Processing and the buyer gets "Order Being Prepared".',
        'Start Preparing',
      ),
      'ready' => (
        'Mark as Ready?',
        row['fulfillment_method'] == 'seller_delivery'
            ? 'Order #$code is ready and the buyer gets "Ready to Meet Up".'
            : 'Order #$code is ready and the buyer gets "Ready for Pickup".',
        'Mark Ready',
      ),
      'start_delivery' => (
        'Start Delivery?',
        "You're on your way to meet the buyer for Order #$code.",
        'Start Delivery',
      ),
      'decline' => (
        'Decline This Order?',
        'Order #$code will be cancelled, the buyer will be notified, and the stock goes back to your inventory.',
        'Decline',
      ),
      _ => (
        'Mark as Delivered?',
        'Confirm you handed Order #$code to the buyer. It can no longer be cancelled after this.',
        'Mark Delivered',
      ),
    };
    final danger = action == 'decline';
    final icon = switch (action) {
      'start_processing' => Icons.soup_kitchen_outlined,
      'ready' => Icons.inventory_2_outlined,
      'start_delivery' => Icons.directions_walk_rounded,
      'decline' => Icons.close_rounded,
      _ => Icons.handshake_outlined,
    };
    final accent = danger ? const Color(0xFFB42318) : HomeAppColors.navy;
    ButtonStyle buttonShape(ButtonStyle style) => style.copyWith(
      minimumSize: const WidgetStatePropertyAll(Size(0, 46)),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: danger
                      ? const Color(0xFFFDECEA)
                      : const Color(0xFFEEF0F8),
                ),
                child: Icon(icon, size: 26, color: accent),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: _orderText(
                  17,
                  color: HomeAppColors.navy,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                body,
                textAlign: TextAlign.center,
                style: _orderText(13, color: _orderInk).copyWith(height: 1.45),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      style: buttonShape(
                        OutlinedButton.styleFrom(
                          foregroundColor: HomeAppColors.navy,
                          side: const BorderSide(color: HomeAppColors.border),
                        ),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      style: buttonShape(
                        FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(confirmLabel),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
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
      // Only the details page sits above the list; the card acts in place.
      if (fromDetails) Navigator.of(context).pop();
      widget.onReload();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(switch (action) {
            'start_processing' => 'Order ${row['code']} is now Processing.',
            'ready' => 'Order ${row['code']} is marked Ready.',
            'start_delivery' => 'Seller delivery started for ${row['code']}.',
            'decline' => 'Order ${row['code']} was declined.',
            _ => 'Order ${row['code']} is marked Delivered.',
          }),
        ),
      );
    } catch (error) {
      if (mounted) {
        if (error is SellerApplicationException &&
            [401, 403].contains(error.statusCode)) {
          if (fromDetails) Navigator.of(context).pop();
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
    final delivery = row['fulfillment_method'] == 'seller_delivery';
    final action = _nextOrderAction(row);
    if (action == null) return const SizedBox.shrink();
    final label = switch (action) {
      'start_processing' => 'Start Processing',
      'ready' => delivery ? 'Ready for Seller Delivery' : 'Ready for Pickup',
      'start_delivery' => 'Start Seller Delivery',
      'complete' => 'Complete Order',
      _ => 'Confirm Delivered',
    };
    var pending = false;
    return StatefulBuilder(
      builder: (context, setLocalState) => FilledButton(
        key: const ValueKey('seller-order-details-action'),
        style: FilledButton.styleFrom(
          backgroundColor: HomeAppColors.navy,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: _orderText(
            14,
            color: Colors.white,
            weight: FontWeight.w600,
          ),
        ),
        onPressed: pending
            ? null
            : () async {
                setLocalState(() => pending = true);
                if (action == 'complete') {
                  await _completeOrder(row);
                } else {
                  await _advanceOrder(row, action);
                }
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
    textStyle: InterTypography.sized(12, weight: 500),
    foregroundColor: HomeAppColors.navy,
    minimumSize: const Size(48, 48),
  );
  Widget get _seeAllLabel => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 4,
    children: [
      Text(
        'See All',
        style: InterTypography.sized(
          12,
          weight: 500,
          color: HomeAppColors.navy,
        ),
      ),
      const Icon(
        Icons.arrow_forward_ios_rounded,
        size: 11,
        color: HomeAppColors.navy,
      ),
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
          'approved' => 'Published',
          'rejected' => 'Restricted',
          'archived' => 'Archived',
          'pending' => 'Unpublished',
          _ => 'Status unavailable',
        };

  Widget searchField(
    String hint,
    String currentVal,
    ValueChanged<String> onChanged, {
    TextEditingController? controller,
    bool autofocus = false,
    Color hintColor = HomeAppColors.secondaryText,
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
        hintStyle: TextStyle(
          fontFamily: AppTypography.family,
          fontSize: 13,
          color: hintColor,
        ),
        suffixIcon: controller != null && currentVal.isNotEmpty
            ? IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
                icon: const Icon(Icons.close, size: 18),
              )
            : null,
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
            padding: const EdgeInsets.only(right: 8),
            // Same size as the My Purchases filter chips.
            child: ChoiceChip(
              label: Text(label),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              labelPadding: const EdgeInsets.symmetric(horizontal: 8),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.standard,
              selected: selected == val,
              onSelected: (_) => onSelected(val),
              showCheckmark: solidSelected ? false : null,
              selectedColor: solidSelected
                  ? HomeAppColors.navy
                  : HomeAppColors.navy.withValues(alpha: 0.12),
              backgroundColor: Colors.white,
              labelStyle: TextStyle(
                fontFamily: AppTypography.family,
                fontSize: 13,
                fontWeight: selected == val ? FontWeight.w600 : FontWeight.w500,
                color: selected == val && solidSelected
                    ? Colors.white
                    : (selected == val || solidSelected)
                    ? HomeAppColors.navy
                    : HomeAppColors.secondaryText,
              ),
              side: BorderSide(
                color: selected == val
                    ? HomeAppColors.navy
                    : HomeAppColors.border,
              ),
              shape: const StadiumBorder(),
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
    line('Listing Status', approval(product)),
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

  bool _sellerMayManage(Map<String, dynamic> product) =>
      (product['is_archived'] != true || product['seller_archived'] == true) &&
      (product['approval_status'] == 'approved' ||
          (product['approval_status'] == 'pending' &&
              product['seller_unpublished'] == true));

  List<Map<String, dynamic>> _receivableRows(Map<String, dynamic> product) =>
      rows('inventory')
          .where(
            (row) =>
                '${row['product_id']}' == '${product['id']}' &&
                row['can_receive'] == true &&
                row['sku_id'] != null,
          )
          .toList();

  Future<void> _manageListing(
    Map<String, dynamic> product,
    String action,
  ) async {
    final id = int.tryParse('${product['id']}');
    if (id == null) return;
    if (action == 'edit') {
      final changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => SellerEditProductPage(
            product: product,
            service: widget.service,
            id: id,
          ),
        ),
      );
      if (mounted && changed == true) widget.onReload();
      return;
    }
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SellerListingDialog(
        product: product,
        action: action,
        service: widget.service,
        id: id,
      ),
    );
    if (mounted && changed == true) widget.onReload();
  }

  Future<void> _receiveFromProduct(Map<String, dynamic> product) async {
    final choices = _receivableRows(product);
    if (choices.isEmpty) return;
    final row = choices.length == 1
        ? choices.first
        : await showDialog<Map<String, dynamic>>(
            context: context,
            builder: (ctx) => SimpleDialog(
              title: const Text('Select inventory item'),
              children: [
                for (final item in choices)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, item),
                    child: Text(
                      '${item['name'] ?? item['sku']} (${item['sku']})',
                    ),
                  ),
              ],
            ),
          );
    if (mounted && row != null) await _receiveStock(row);
  }

  Widget _productRow(BuildContext context, Map<String, dynamic> product) {
    final bundle = product['product_type'] == 'bundle';
    final statusKey = _productStatus(product);
    final (statusBg, statusFg) = switch (statusKey) {
      'approved' => (const Color(0xFFE1F5EE), const Color(0xFF085041)),
      'pending' => (const Color(0xFFFFF4D6), const Color(0xFF7A5200)),
      'rejected' => (const Color(0xFFFEF3F2), const Color(0xFFB42318)),
      _ => (const Color(0xFFEEF0F8), HomeAppColors.navy),
    };
    final stockCount = int.tryParse('${product['stock']}') ?? 0;
    final quantityStatus = '${product['quantity_status'] ?? ''}'.toLowerCase();
    final isOutOfStock = quantityStatus == 'out_of_stock' || stockCount <= 0;
    final isLowStock = !isOutOfStock && quantityStatus == 'low_stock';
    final unit = bundle ? 'bundles' : 'pcs';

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
            _SellerProductCardInteraction(
              key: ValueKey('seller-product-interaction-${product['id']}'),
              onTap: () => _showProductDetails(context, product),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox.square(
                        dimension: MediaQuery.sizeOf(context).width < 340
                            ? 60
                            : 72,
                        child: ProductImage(
                          imageUrl: '${product['image_url'] ?? ''}',
                          fit: BoxFit.cover,
                          fallbackIcon: Iconsax.box_1_copy,
                          fallbackColor: HomeAppColors.navy,
                          fallbackSize: 24,
                          backgroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Name on the left, status pill on the right (like
                          // Inventory); 28px kept free for the 3-dot menu.
                          Padding(
                            padding: const EdgeInsets.only(right: 28),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final name = Text(
                                  '${product['name']}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: _text(
                                    14,
                                    weight: 600,
                                    color: HomeAppColors.navy,
                                  ),
                                );
                                final status = Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusBg,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    approval(product),
                                    style: _text(
                                      11,
                                      weight: 600,
                                      color: statusFg,
                                    ),
                                  ),
                                );
                                if (constraints.maxWidth < 170 ||
                                    (constraints.maxWidth < 280 &&
                                        MediaQuery.textScalerOf(
                                              context,
                                            ).scale(11) >
                                            16)) {
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      name,
                                      const SizedBox(height: 4),
                                      status,
                                    ],
                                  );
                                }
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: name),
                                    const SizedBox(width: 8),
                                    status,
                                  ],
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 3),
                          Padding(
                            padding: const EdgeInsets.only(right: 24),
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                Text(
                                  '${product['category'] ?? ''}',
                                  style: _text(
                                    12,
                                    color: const Color(0xFF17172A),
                                  ),
                                ),
                                if (bundle)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEEF0F8),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'Bundle',
                                      style: _text(
                                        11,
                                        weight: 500,
                                        color: HomeAppColors.navy,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final price = Text(
                                '${product['price_display'] ?? money(product['price'])}',
                                style: _text(
                                  14,
                                  weight: 600,
                                  color: HomeAppColors.navy,
                                ),
                              );
                              final stock = Text(
                                isOutOfStock
                                    ? 'Out of Stock'
                                    : '${isLowStock ? "Low Stock" : "In Stock"} \u00B7 ${quantity(product['stock'])} $unit',
                                style: _text(
                                  12,
                                  weight: 500,
                                  color: isOutOfStock
                                      ? const Color(0xFFB42318)
                                      : isLowStock
                                      ? const Color(0xFF7A5200)
                                      : HomeAppColors.secondaryText,
                                ),
                              );
                              if (constraints.maxWidth < 230 ||
                                  MediaQuery.textScalerOf(context).scale(12) >
                                      15) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    price,
                                    const SizedBox(height: 4),
                                    stock,
                                  ],
                                );
                              }
                              return Row(
                                children: [
                                  price,
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: stock,
                                    ),
                                  ),
                                ],
                              );
                            },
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
                elevation: 2,
                offset: const Offset(0, 40),
                padding: EdgeInsets.zero,
                menuPadding: const EdgeInsets.symmetric(vertical: 6),
                constraints: const BoxConstraints(minWidth: 180),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: HomeAppColors.border),
                ),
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
                  } else if (action == 'inventory') {
                    _screen.change(() {
                      _screen._inventoryProductId = '${product['id']}';
                      _screen._inventoryFilter = 'all';
                      _screen._inventorySearch = '';
                      _inventorySearchController.clear();
                    });
                    widget.onNavigate(SellerDestination.inventory);
                  } else if (action == 'receive') {
                    _receiveFromProduct(product);
                  } else {
                    _manageListing(product, action);
                  }
                },
                itemBuilder: (_) => [
                  _productMenuItem('view', 'View Details'),
                  if (_sellerMayManage(product) &&
                      product['is_archived'] != true)
                    _productMenuItem('edit', 'Edit Product'),
                  _productMenuItem('inventory', 'View Inventory'),
                  if (_receivableRows(product).isNotEmpty)
                    _productMenuItem('receive', 'Receive Stock'),
                  if (_sellerMayManage(product) &&
                      product['is_archived'] != true) ...[
                    if (product['seller_unpublished'] == true)
                      _productMenuItem('publish', 'Publish Product')
                    else
                      _productMenuItem('unpublish', 'Unpublish'),
                    _productMenuItem('archive', 'Archive Product'),
                  ],
                  if (_sellerMayManage(product) &&
                      product['is_archived'] == true &&
                      product['seller_archived'] == true)
                    _productMenuItem('restore', 'Restore Product'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _productMenuItem(String value, String title) {
    final color = value == 'archive'
        ? const Color(0xFFB42318)
        : HomeAppColors.navy;
    final icon = switch (value) {
      'view' => Icons.visibility_outlined,
      'edit' => Icons.edit_outlined,
      'inventory' => Icons.inventory_2_outlined,
      'receive' => Icons.add_box_outlined,
      'unpublish' => Icons.visibility_off_outlined,
      'publish' => Icons.publish_outlined,
      'archive' => Icons.archive_outlined,
      _ => Icons.restore_outlined,
    };
    return PopupMenuItem<String>(
      value: value,
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 12),
          Flexible(
            child: Text(title, style: _text(14, weight: 500, color: color)),
          ),
        ],
      ),
    );
  }

  String _productFilterLabel(String filter) => switch (filter) {
    'single' => 'Single',
    'bundle' => 'Bundle',
    'pending' => 'Unpublished',
    'approved' => 'Published',
    'rejected' => 'Restricted',
    'archived' => 'Archived',
    _ => 'Matching',
  };

  Widget _productsEmptyState({
    required String title,
    required String hint,
    IconData icon = Iconsax.box_1_copy,
    String? actionLabel,
    VoidCallback? onAction,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: Color(0xFFEEF0F8),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 20, color: HomeAppColors.navy),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: _text(14, weight: 600, color: HomeAppColors.navy),
            ),
            const SizedBox(height: 4),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: _text(12, color: const Color(0xFF17172A)),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 14),
              OutlinedButton(
                key: const ValueKey('seller-products-empty-action'),
                onPressed: onAction,
                style: OutlinedButton.styleFrom(
                  foregroundColor: HomeAppColors.navy,
                  side: const BorderSide(color: HomeAppColors.navy),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(actionLabel),
              ),
            ],
          ],
        ),
      ),
    ),
  );

  Widget _myProducts(BuildContext context) {
    final restockCount = _restockProductIds.length;
    final count = _filteredProducts().length;
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        children: [
          searchField(
            'Search my products',
            _screen._productSearch,
            (value) => _screen.change(() => _screen._productSearch = value),
            controller: _productSearchController,
            autofocus: widget.productSearchOpen,
          ),
          Row(
            children: [
              Expanded(
                child: filterChips(
                  solidSelected: true,
                  options: const [
                    ('All', 'all'),
                    ('Single', 'single'),
                    ('Bundles', 'bundle'),
                  ],
                  selected: _screen._productType,
                  onSelected: (value) =>
                      _screen.change(() => _screen._productType = value),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _productMenu(
                  tooltip: 'Filter products',
                  title: 'Product status',
                  options: _productStatusLabels,
                  selected: _screen._productStatusFilter,
                  onSelected: (value) => _screen.change(
                    () => _screen._productStatusFilter = value,
                  ),
                  child: Container(
                    key: const ValueKey('seller-product-status-trigger'),
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _screen._productStatusFilter == 'all'
                          ? Colors.white
                          : const Color(0xFFF0EFF7),
                      border: Border.all(
                        color: _screen._productStatusFilter == 'all'
                            ? HomeAppColors.border
                            : HomeAppColors.navy,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        const Icon(Icons.tune, color: HomeAppColors.navy),
                        if (_screen._productStatusFilter != 'all')
                          const Positioned(
                            top: 6,
                            right: 6,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: HomeAppColors.navy,
                                shape: BoxShape.circle,
                              ),
                              child: SizedBox(width: 7, height: 7),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_screen._productStatusFilter != 'all')
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InputChip(
                  key: const ValueKey('seller-product-status-chip'),
                  label: Text(
                    _productFilterLabel(_screen._productStatusFilter),
                  ),
                  labelStyle: _text(12, weight: 500),
                  backgroundColor: const Color(0xFFF0EFF7),
                  side: const BorderSide(color: HomeAppColors.border),
                  deleteIconColor: HomeAppColors.navy,
                  deleteButtonTooltipMessage: 'Clear product status',
                  onDeleted: () => _screen.change(
                    () => _screen._productStatusFilter = 'all',
                  ),
                ),
              ),
            ),
          if (restockCount > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                key: const ValueKey('seller-products-restock-bar'),
                color: const Color(0xFFFFF4D6),
                borderRadius: BorderRadius.circular(10),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    _screen.change(() {
                      _screen._inventoryProductId = null;
                      _screen._inventorySearch = '';
                      _inventorySearchController.clear();
                      _screen._inventoryFilter = 'needs_restock';
                    });
                    widget.onNavigate(SellerDestination.inventory);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 16,
                          color: Color(0xFF7A5200),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '$restockCount ${restockCount == 1 ? 'product needs' : 'products need'} restocking',
                            style: _text(
                              13,
                              weight: 500,
                              color: const Color(0xFF7A5200),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'View \u2192',
                          style: _text(
                            12,
                            weight: 600,
                            color: HomeAppColors.navy,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '$count ${count == 1 ? "product" : "products"}',
                    key: const ValueKey('seller-product-count'),
                    style: _text(12, color: HomeAppColors.secondaryText),
                  ),
                ),
                Flexible(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: _productMenu(
                      tooltip: 'Sort products',
                      title: 'Sort by',
                      options: _productSortLabels,
                      selected: _screen._productSort,
                      onSelected: (value) =>
                          _screen.change(() => _screen._productSort = value),
                      child: Container(
                        key: const ValueKey('seller-product-sort-trigger'),
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          border: Border.all(color: HomeAppColors.border),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.sort,
                              size: 17,
                              color: HomeAppColors.navy,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                _productSortShortLabels[_screen._productSort]!,
                                style: _text(12, weight: 500),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                            const Icon(
                              Icons.keyboard_arrow_down,
                              size: 18,
                              color: HomeAppColors.navy,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    Widget productScroll({required bool includeHeader}) => ListView(
      key: const PageStorageKey('seller-products'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(
        bottom: 88 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        if (includeHeader) header,
        for (final child in productList(context))
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: child,
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Keep the toolbar fixed in portrait; let it scroll when height is
        // limited by landscape, accessibility text size or the keyboard.
        if (constraints.maxHeight < 400) {
          return productScroll(includeHeader: true);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            Expanded(child: productScroll(includeHeader: false)),
          ],
        );
      },
    );
  }

  static const _productStatusLabels = {
    'all': 'All Statuses',
    'approved': 'Published',
    'pending': 'Unpublished',
    'rejected': 'Restricted',
    'archived': 'Archived',
  };

  static const _productSortLabels = {
    'newest': 'Newest First',
    'oldest': 'Oldest First',
    'name': 'Name (A\u2013Z)',
    'name_desc': 'Name (Z\u2013A)',
    'price_low': 'Price: Low to High',
    'price_high': 'Price: High to Low',
    'stock': 'Stock: Low to High',
    'stock_high': 'Stock: High to Low',
  };

  static const _productSortShortLabels = {
    'newest': 'Newest',
    'oldest': 'Oldest',
    'name': 'Name (A\u2013Z)',
    'name_desc': 'Name (Z\u2013A)',
    'price_low': 'Price (low)',
    'price_high': 'Price (high)',
    'stock': 'Stock (low)',
    'stock_high': 'Stock (high)',
  };

  // Shared native popup keeps keyboard navigation, dismissal and viewport fitting.
  Widget _productMenu({
    required String tooltip,
    required String title,
    required Map<String, String> options,
    required String selected,
    required ValueChanged<String> onSelected,
    required Widget child,
  }) => PopupMenuButton<String>(
    tooltip: tooltip,
    // Match the trigger outline, not the separate popup panel shape.
    borderRadius: BorderRadius.circular(10),
    position: PopupMenuPosition.under,
    offset: const Offset(0, 4),
    color: Colors.white,
    surfaceTintColor: Colors.transparent,
    elevation: 3,
    shadowColor: const Color(0x3317172A),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: HomeAppColors.border),
    ),
    constraints: const BoxConstraints(minWidth: 208, maxWidth: 260),
    menuPadding: const EdgeInsets.symmetric(vertical: 6),
    onSelected: onSelected,
    itemBuilder: (_) => [
      PopupMenuItem<String>(
        enabled: false,
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(
          title,
          style: _text(12, weight: 600, color: HomeAppColors.secondaryText),
        ),
      ),
      for (final entry in options.entries)
        PopupMenuItem<String>(
          value: entry.key,
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          child: Semantics(
            selected: selected == entry.key,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: selected == entry.key
                    ? const Color(0xFFF0EFF7)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.value,
                        style: _text(
                          13,
                          weight: selected == entry.key ? 600 : 500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 18,
                      child: selected == entry.key
                          ? const Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: HomeAppColors.navy,
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
    child: child,
  );

  Set<String> get _restockProductIds {
    final eligible = rows('products')
        .where(
          (p) =>
              _productStatus(p) == 'approved' &&
              p['product_type'] != 'bundle' &&
              p['seller_unpublished'] != true,
        )
        .map((p) => '${p['id']}')
        .toSet();
    return rows('inventory')
        .where(
          (row) =>
              eligible.contains('${row['product_id']}') &&
              row['derived'] != true &&
              row['can_receive'] == true &&
              row['sku_id'] != null &&
              ['low_stock', 'out_of_stock'].contains(row['status']),
        )
        .map((row) => '${row['product_id']}')
        .toSet();
  }

  List<Map<String, dynamic>> _filteredProducts({bool bundles = false}) {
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
    if (!bundles) {
      products = products.where((product) {
        final typeMatches = switch (_screen._productType) {
          'single' => product['product_type'] != 'bundle',
          'bundle' => product['product_type'] == 'bundle',
          _ => true,
        };
        return typeMatches &&
            (_screen._productStatusFilter == 'all' ||
                _productStatus(product) == _screen._productStatusFilter);
      }).toList();
    }
    if (!bundles && _screen._productSort == 'oldest') {
      // Reverse the existing newest-first server order.
      return products.reversed.toList();
    }
    if (!bundles && _screen._productSort != 'newest') {
      // Preserve server order for ties (newest first).
      final originalOrder = {
        for (var i = 0; i < products.length; i++) products[i]['id']: i,
      };
      double number(Map<String, dynamic> p, String key) =>
          double.tryParse('${p[key]}') ?? 0;
      products.sort((a, b) {
        final cmp = switch (_screen._productSort) {
          'name' => '${a['name']}'.toLowerCase().compareTo(
            '${b['name']}'.toLowerCase(),
          ),
          'name_desc' => '${b['name']}'.toLowerCase().compareTo(
            '${a['name']}'.toLowerCase(),
          ),
          'price_low' => number(a, 'price').compareTo(number(b, 'price')),
          'price_high' => number(b, 'price').compareTo(number(a, 'price')),
          'stock' => number(a, 'stock').compareTo(number(b, 'stock')),
          'stock_high' => number(b, 'stock').compareTo(number(a, 'stock')),
          _ => 0,
        };
        return cmp != 0
            ? cmp
            : originalOrder[a['id']]!.compareTo(originalOrder[b['id']]!);
      });
    }
    return products;
  }

  List<Widget> productList(BuildContext context, {bool bundles = false}) {
    final products = _filteredProducts(bundles: bundles);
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
        else if (_screen._productSearch.trim().isNotEmpty)
          _productsEmptyState(
            title: 'No Matching Products',
            hint: 'Try another product name or category.',
            icon: Icons.search_off,
            actionLabel: 'Clear Search',
            onAction: () => _screen.change(() {
              _screen._productSearch = '';
              _productSearchController.clear();
            }),
          )
        else
          _screen._productType == 'bundle' &&
                  _screen._productStatusFilter == 'all' &&
                  rows('products').isNotEmpty
              ? _productsEmptyState(
                  title: 'No Bundles Yet',
                  hint:
                      'Bundles are created from suggestions based on what your buyers order together.',
                  icon: Iconsax.box_add_copy,
                  actionLabel: 'View Suggestions',
                  onAction: () =>
                      widget.onNavigate(SellerDestination.recommendations),
                )
              : _productsEmptyState(
                  title: rows('products').isEmpty
                      ? 'No Products Yet'
                      : 'No ${_productFilterLabel(_screen._productStatusFilter == 'all' ? _screen._productType : _screen._productStatusFilter)} Products',
                  hint: rows('products').isEmpty
                      ? 'Tap Add Product to list your first item.'
                      : 'No products match this filter.',
                  actionLabel: rows('products').isEmpty ? null : 'Clear Filter',
                  onAction: () => _screen.change(() {
                    _screen._productType = 'all';
                    _screen._productStatusFilter = 'all';
                  }),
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
          _statItem(
            'Low Stock',
            '$lowStock',
            color: lowStock > 0 ? const Color(0xFF7A5200) : null,
          ),
          _statDivider(),
          _statItem(
            'Out of Stock',
            '$outOfStock',
            color: outOfStock > 0 ? const Color(0xFFB42318) : null,
          ),
        ],
      ),
    );
  }

  Widget _statItem(String label, String value, {Color? color}) => Column(
    children: [
      Text(label, style: _text(11, color: const Color(0xFF17172A))),
      const SizedBox(height: 2),
      Text(
        value,
        style: _text(16, weight: 700, color: color ?? HomeAppColors.navy),
      ),
    ],
  );

  Widget _statDivider() =>
      Container(height: 24, width: 1, color: HomeAppColors.border);

  List<Widget> inventory({bool attention = false}) {
    final allItems = rows('inventory');
    final selectedId = attention ? null : _screen._inventoryProductId;
    final scopedItems = selectedId == null
        ? allItems
        : allItems.where((r) => '${r['product_id']}' == selectedId).toList();
    var items = scopedItems
        .where(
          (row) =>
              !attention ||
              ['low_stock', 'out_of_stock'].contains(row['status']),
        )
        .toList();

    if (attention) {
      final hasProducts = rows('products').isNotEmpty || allItems.isNotEmpty;
      return [
        if (items.isEmpty)
          SellerEmptyStateCard(
            key: const ValueKey('seller-inventory-empty'),
            icon: hasProducts ? Icons.check : Icons.inventory_2_outlined,
            title: hasProducts
                ? 'All Products Well Stocked'
                : 'No Products Yet',
            hint: hasProducts
                ? 'No products are low or out of stock right now.'
                : 'Add a product to start tracking stock.',
            teal: hasProducts,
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
            (i) => _screen._inventoryFilter == 'needs_restock'
                ? _restockProductIds.contains('${i['product_id']}') &&
                      i['derived'] != true &&
                      i['can_receive'] == true &&
                      i['sku_id'] != null &&
                      ['low_stock', 'out_of_stock'].contains(i['status'])
                : '${i['status']}'.toLowerCase() == _screen._inventoryFilter,
          )
          .toList();
    }

    return [
      if (!attention) ...[
        if (selectedId != null)
          Align(
            alignment: Alignment.centerLeft,
            child: InputChip(
              key: const ValueKey('seller-inventory-product-scope'),
              label: Text(
                '${rows('products').firstWhere((p) => '${p['id']}' == selectedId, orElse: () => {'name': 'Selected product'})['name']}',
              ),
              onDeleted: () =>
                  _screen.change(() => _screen._inventoryProductId = null),
            ),
          ),
        _inventorySummary(scopedItems),
        searchField(
          'Search inventory by name or SKU...',
          _screen._inventorySearch,
          (v) {
            _screen.change(() => _screen._inventorySearch = v);
          },
          controller: _inventorySearchController,
        ),
        filterChips(
          solidSelected: true,
          // 'needs_restock' stays as an internal filter (opened from the Products restock bar).
          options: [
            ('All', 'all'),
            ('Low Stock', 'low_stock'),
            ('Out of Stock', 'out_of_stock'),
            if (_screen._inventoryFilter == 'needs_restock')
              ('Needs Restocking', 'needs_restock'),
          ],
          selected: _screen._inventoryFilter,
          onSelected: (v) => _screen.change(() => _screen._inventoryFilter = v),
        ),
      ],
      if (items.isEmpty)
        message(
          attention && allItems.isNotEmpty
              ? 'Inventory levels are currently healthy.'
              : selectedId != null
              ? 'No inventory records for this product.'
              : 'No inventory records yet.',
        ),
      for (final row in attention ? items.take(3) : items) _inventoryCard(row),
    ];
  }

  static const _invInk = Color(0xFF17172A);

  (String, Color, Color) _inventoryStatusStyle(Map<String, dynamic> row) =>
      switch ('${row['status']}'.toLowerCase()) {
        'out_of_stock' => (
          'Out of Stock',
          const Color(0xFFFEF3F2),
          const Color(0xFFB42318),
        ),
        'low_stock' => (
          'Low Stock',
          const Color(0xFFFFF4D6),
          const Color(0xFF7A5200),
        ),
        _ => (
          '${row['status_label'] ?? 'In Stock'}',
          const Color(0xFFE1F5EE),
          const Color(0xFF085041),
        ),
      };

  Widget _inventoryStat(String label, String value, {Color? color}) => Expanded(
    child: Column(
      children: [
        Text(label, style: _text(10.5, color: _invInk)),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _text(16, weight: 600, color: color ?? HomeAppColors.navy),
        ),
      ],
    ),
  );

  Widget _inventoryCard(Map<String, dynamic> row) {
    final bundle = row['derived'] == true;
    final (label, pillBg, pillFg) = _inventoryStatusStyle(row);
    final status = '${row['status']}'.toLowerCase();
    final availableColor = status == 'out_of_stock'
        ? const Color(0xFFB42318)
        : status == 'low_stock'
        ? const Color(0xFF7A5200)
        : null;
    final variant = '${row['name'] ?? ''}'.trim();
    Widget divider() =>
        Container(width: 1, height: 28, color: HomeAppColors.border);
    final product = rows('products').firstWhere(
      (p) => '${p['id']}' == '${row['product_id']}',
      orElse: () => const <String, dynamic>{},
    );
    return Container(
      key: ValueKey('seller-inventory-card-${row['sku_id'] ?? row['sku']}'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: HomeAppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: ProductImage(
                    imageUrl:
                        '${row['thumbnail_url'] ?? row['image_url'] ?? ''}',
                    fallbackIcon: Iconsax.box_1_copy,
                    fallbackColor: HomeAppColors.navy,
                    fallbackSize: 22,
                    backgroundColor: const Color(0xFFEEF0F8),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            '${row['product_name']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _text(
                              14,
                              weight: 600,
                              color: HomeAppColors.navy,
                            ),
                          ),
                        ),
                        if (bundle) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEEF0F8),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Bundle',
                              style: _text(
                                10.5,
                                weight: 500,
                                color: HomeAppColors.navy,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${variant.isEmpty ? '' : '$variant · '}SKU: ${row['sku']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _text(12, color: _invInk),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: pillBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  label,
                  style: _text(11, weight: 600, color: pillFg),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF6F7FC),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: bundle
                  ? [
                      _inventoryStat(
                        'Available',
                        quantity(row['available']),
                        color: availableColor,
                      ),
                      divider(),
                      Expanded(
                        flex: 2,
                        child: Column(
                          children: [
                            Text(
                              'Based on',
                              style: _text(10.5, color: _invInk),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Component products',
                              style: _text(
                                13,
                                weight: 600,
                                color: HomeAppColors.navy,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ]
                  : [
                      _inventoryStat(
                        'Available',
                        quantity(row['available']),
                        color: availableColor,
                      ),
                      divider(),
                      _inventoryStat('On Hand', quantity(row['on_hand'])),
                      divider(),
                      _inventoryStat('Reserved', quantity(row['reserved'])),
                      divider(),
                      _inventoryStat('Alert At', quantity(row['threshold'])),
                    ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: !bundle && row['inventory_method'] == 'fifo'
                    ? Row(
                        children: [
                          const Icon(
                            Icons.event_note_outlined,
                            size: 14,
                            color: _invInk,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Tracked by Restock Date',
                              style: _text(11, color: _invInk),
                            ),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
              if (bundle && product.isNotEmpty)
                _inventoryAction(
                  'View Components',
                  () => _showProductDetails(context, product),
                )
              else if (!bundle &&
                  row['can_receive'] == true &&
                  row['sku_id'] != null)
                _inventoryAction('Receive Stock', () => _receiveStock(row)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _inventoryAction(String label, VoidCallback onPressed) =>
      OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: HomeAppColors.navy,
          side: const BorderSide(color: HomeAppColors.navy),
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: _text(12, weight: 600),
        ),
        child: Text(label),
      );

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
    heading('Status Timeline'),
    _sellerOrderTimeline(row),
    heading('Items'),
    for (final entry in maps(row['items']).indexed)
      _orderDetailItem(row, entry.$2, entry.$1, fullProductDetails),
    _orderProgressAction(row),
  ]);

  String _recordedOrderValue(Object? value) =>
      '${value ?? ''}'.trim().isEmpty ? 'Not recorded' : '$value';

  static const _orderInk = Color(0xFF17172A);
  static const _orderBorder = Color(0xFFE2E8F0);
  static const _orderStatuses = [
    ('Pending', 'pending'),
    ('Processing', 'processing'),
    ('Ready', 'ready_for_pickup'),
    ('Completed', 'completed'),
    ('Cancelled', 'cancelled'),
  ];

  static String _orderStatusKey(Map<String, dynamic> row) =>
      '${row['status_key'] ?? row['status']}'.toLowerCase().replaceAll(
        ' ',
        '_',
      );

  TextStyle _orderText(
    double size, {
    Color color = _orderInk,
    FontWeight weight = FontWeight.w400,
  }) => TextStyle(
    fontFamily: AppTypography.family,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: 1.25,
  );

  Widget _orderStatusChips(Map<String, int> counts, int total) =>
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          children: [
            for (final (label, value) in [('All', 'all'), ..._orderStatuses])
              Builder(
                builder: (context) {
                  final selected = _screen._orderFilter == value;
                  final count = value == 'all' ? total : counts[value] ?? 0;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      key: ValueKey('seller-order-chip-$value'),
                      label: Text(
                        value == 'all' || count > 0 ? '$label ($count)' : label,
                      ),
                      selected: selected,
                      showCheckmark: false,
                      onSelected: (_) =>
                          _screen.change(() => _screen._orderFilter = value),
                      selectedColor: HomeAppColors.navy,
                      backgroundColor: Colors.white,
                      labelStyle: _orderText(
                        12,
                        color: selected ? Colors.white : HomeAppColors.navy,
                        weight: selected ? FontWeight.w600 : FontWeight.w500,
                      ),
                      side: BorderSide(
                        color: selected ? HomeAppColors.navy : _orderBorder,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      );

  String _orderAgo(dynamic raw) {
    final placed = DateTime.tryParse('${raw ?? ''}');
    if (placed == null) return 'Not recorded';
    final age = DateTime.now().difference(placed.toLocal());
    if (age.isNegative || age.inMinutes < 1) return 'Just now';
    if (age.inHours < 1) return '${age.inMinutes}m ago';
    if (age.inDays < 1) return '${age.inHours}h ago';
    if (age.inDays < 7) return '${age.inDays}d ago';
    return date(raw);
  }

  Widget _orderStatusPill(Map<String, dynamic> row) {
    final key = _orderStatusKey(row);
    final (background, foreground) = switch (key) {
      // Pending gold (needs action), Processing light navy, Ready navy,
      // Completed teal, Cancelled red.
      'pending' => (const Color(0xFFFFF4D6), const Color(0xFF7A5200)),
      'processing' => (const Color(0xFFEEF0F8), HomeAppColors.navy),
      'ready_for_pickup' => (HomeAppColors.navy, Colors.white),
      'completed' => (const Color(0xFFE1F5EE), const Color(0xFF085041)),
      'cancelled' => (const Color(0xFFFDECEA), const Color(0xFFB42318)),
      _ => (const Color(0xFFEEF0F8), _orderInk),
    };
    final label = _orderStatuses
        .firstWhere((s) => s.$2 == key, orElse: () => ('${row['status']}', key))
        .$1;
    return Container(
      key: ValueKey('seller-order-status-${row['id']}'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: _orderText(11, color: foreground, weight: FontWeight.w600),
      ),
    );
  }

  Widget _orderCard(BuildContext context, Map<String, dynamic> row) {
    final items = maps(row['items']);
    final first = items.isEmpty ? const <String, dynamic>{} : items.first;
    final preview = row['product_preview'] is Map
        ? row['product_preview'] as Map
        : const {};
    final image = [first['thumbnail_url'], preview['thumbnail_url']]
        .whereType<String>()
        .map((value) => value.trim())
        .firstWhere((value) => value.isNotEmpty, orElse: () => '');
    final name = '${first['product_name'] ?? row['product_name'] ?? ''}';
    final variant = '${first['variant'] ?? ''}'.trim();
    final extra = items.length > 1 ? '+${items.length - 1} more items' : '';
    final details = [
      if (variant.isNotEmpty && variant != 'Not applicable') variant,
      if (extra.isNotEmpty) extra,
    ].join(' · ');
    final qty = first['quantity'] ?? row['quantity'];
    final buyer = '${row['buyer_full_name'] ?? ''}'.trim().isNotEmpty
        ? '${row['buyer_full_name']}'
        : '${row['buyer_name'] ?? ''}'.trim();
    final receiving = switch (row['fulfillment_method']) {
      'seller_delivery' => 'Seller Delivery',
      'pickup' => 'Customer Pickup',
      _ => '',
    };
    // "Customer Pickup" is already on the buyer line, so the payment line
    // says just "Cash" instead of "Cash on Pickup".
    final rawMethod = '${row['payment_method_label'] ?? ''}'.trim();
    final method = rawMethod.toLowerCase().startsWith('cash')
        ? 'Cash'
        : rawMethod;
    final payment = [
      if (method.isNotEmpty && method != 'Not recorded') method,
      _recordedOrderValue(row['payment_status']),
    ].join(' · ');
    final action = _nextOrderAction(row);
    // New = pending and placed within the last 10 minutes.
    final placed = DateTime.tryParse('${row['created_at'] ?? ''}');
    final isNew =
        '${row['status_key']}' == 'pending' &&
        placed != null &&
        DateTime.now().difference(placed.toLocal()).inMinutes < 10;
    final place = row['fulfillment_method'] == 'seller_delivery'
        ? '${row['delivery_destination'] ?? ''}'.trim()
        : '${row['pickup_location'] ?? ''}'.trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        key: ValueKey('seller-order-card-${row['id']}'),
        color: isNew ? const Color(0xFFFFFBEF) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: isNew ? HomeAppColors.gold : _orderBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _showOrderDetails(context, row),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: 'Order #${row['code']}',
                              style: _orderText(
                                13,
                                color: HomeAppColors.navy,
                                weight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(
                              text: ' · ${_orderAgo(row['created_at'])}',
                              style: _orderText(11),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _orderStatusPill(row),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  [
                    buyer.isEmpty ? 'Customer not recorded' : buyer,
                    if (receiving.isNotEmpty) receiving,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _orderText(12),
                ),
                if (place.isNotEmpty && place != 'Not recorded') ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.place_outlined,
                        size: 14,
                        color: HomeAppColors.navy,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          place,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _orderText(12, color: HomeAppColors.navy),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox.square(
                      dimension: 48,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: ProductImage(
                          key: ValueKey('seller-order-image-${row['id']}'),
                          imageUrl: image,
                          fallbackIcon: Icons.inventory_2_outlined,
                          fallbackSize: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _orderText(
                              14,
                              color: HomeAppColors.navy,
                              weight: FontWeight.w600,
                            ),
                          ),
                          // Variant / add-ons first, then quantity.
                          if (details.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              details,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _orderText(12),
                            ),
                          ],
                          if (qty != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              'x$qty',
                              style: _orderText(
                                12,
                                color: HomeAppColors.navy,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Divider(height: 1, thickness: 1, color: _orderBorder),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            money(row['total']),
                            style: _orderText(
                              14,
                              color: HomeAppColors.navy,
                              weight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            payment,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _orderText(11),
                          ),
                        ],
                      ),
                    ),
                    if (action == 'start_processing') ...[
                      const SizedBox(width: 4),
                      TextButton(
                        key: ValueKey('seller-order-decline-${row['id']}'),
                        onPressed: _screen._orderActionPending
                            ? null
                            : () => _advanceOrder(
                                row,
                                'decline',
                                fromDetails: false,
                              ),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFB42318),
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          textStyle: _orderText(
                            12,
                            color: const Color(0xFFB42318),
                            weight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('Decline'),
                      ),
                    ],
                    if (action != null) ...[
                      const SizedBox(width: 8),
                      FilledButton(
                        key: ValueKey('seller-order-action-${row['id']}'),
                        onPressed: _screen._orderActionPending
                            ? null
                            : () => action == 'complete'
                                  ? _completeOrder(row, fromDetails: false)
                                  : _advanceOrder(
                                      row,
                                      action,
                                      fromDetails: false,
                                    ),
                        style: FilledButton.styleFrom(
                          backgroundColor: HomeAppColors.navy,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          tapTargetSize: MaterialTapTargetSize.padded,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          textStyle: _orderText(
                            12,
                            color: Colors.white,
                            weight: FontWeight.w600,
                          ),
                        ),
                        child: Text(switch (action) {
                          'start_processing' => 'Start Preparing',
                          'ready' => 'Mark Ready',
                          'start_delivery' => 'Start Delivery',
                          'complete' => 'Complete Order',
                          _ => 'Mark Delivered',
                        }),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _ordersEmpty() {
    final searching = _screen._orderSearch.trim().isNotEmpty;
    final filter = _screen._orderFilter;
    final status = _orderStatuses
        .firstWhere((s) => s.$2 == filter, orElse: () => ('', filter))
        .$1;
    final (title, hint) = searching
        ? ('No Matching Orders', 'Try a different order code or customer.')
        : filter == 'all'
        ? ('No Orders Yet', 'Orders from buyers will show here.')
        : ('No $status Orders', 'Nothing here right now.');
    return Padding(
      key: const ValueKey('seller-orders-empty'),
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: SellerEmptyStateContent(
        icon: LucideIcons.receipt,
        title: title,
        hint: hint,
      ),
    );
  }

  List<Widget> orders(BuildContext context, {bool preview = false}) {
    final page = (widget.data['orders_page'] as num?)?.toInt() ?? 1;
    final pages = (widget.data['orders_pages'] as num?)?.toInt() ?? 1;
    var orderList = rows('orders');
    // Chip counts come from the loaded order rows, matching what each chip shows.
    final counts = <String, int>{};
    for (final o in orderList) {
      final key = _orderStatusKey(o);
      counts[key] = (counts[key] ?? 0) + 1;
    }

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
          .where((o) => _orderStatusKey(o) == _screen._orderFilter)
          .toList();
    }

    return [
      if (!preview) ...[
        searchField('Search by order code or customer…', _screen._orderSearch, (
          v,
        ) {
          _screen.change(() => _screen._orderSearch = v);
        }, hintColor: _orderInk),
        _orderStatusChips(counts, rows('orders').length),
      ],
      if (orderList.isEmpty) _ordersEmpty(),
      for (final row in preview ? orderList.take(3) : orderList)
        _orderCard(context, row),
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
            decoration: const BoxDecoration(
              color: Color(0xFFEEF0F8),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.lightbulb_outline,
              color: HomeAppColors.navy,
              size: 20,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'No Bundle Suggestions Yet',
          textAlign: TextAlign.center,
          style: InterTypography.sized(
            14,
            weight: 600,
            color: HomeAppColors.navy,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Suggestions appear automatically when enough completed, paid purchases qualify.',
          textAlign: TextAlign.center,
          style: InterTypography.sized(12, color: HomeAppColors.ink),
        ),
        const SizedBox(height: 16),
        for (final (number, label) in [
          (1, 'Customers order from your shop'),
          (2, 'The system finds items bought together'),
          (3, 'You review the pair and create a bundle'),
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
    final ownedProducts = rows('products');
    final ownedIds = ownedProducts.map((p) => '${p['id']}').toSet();
    final selectedProduct = ownedIds.contains(_screen._bundleProduct)
        ? _screen._bundleProduct
        : '';
    final bySource = <String, List<Map<String, dynamic>>>{};
    final errors = <String>[];
    var loadingAny = false;
    for (final source in ['admin', 'live']) {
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
      bySource[source] = loading || section['error'] == true
          ? []
          : maps(section['rows'])
                .where((row) {
                  final pair = maps(row['products']);
                  return pair.length == 2 &&
                      (row['source'] == null || row['source'] == source) &&
                      pair.every((p) => ownedIds.contains('${p['id']}'));
                })
                .map((row) => {...row, 'source': source})
                .toList();
    }
    final admin = bySource['admin']!;
    final review = admin.where((row) => row['status'] == 'pending').toList();
    String pairKey(Map<String, dynamic> row) {
      final ids = maps(row['products']).map((p) => '${p['id']}').toList()
        ..sort();
      return ids.join('|');
    }

    final legacyActivePairs = admin
        .where((row) => ['pending', 'accepted'].contains(row['status']))
        .map(pairKey)
        .toSet();
    final liveMatches = bySource['live']!.where((row) {
      if (legacyActivePairs.contains(pairKey(row))) return false;
      return preview ||
          selectedProduct.isEmpty ||
          maps(
            row['products'],
          ).any((product) => '${product['id']}' == selectedProduct);
    }).toList();
    final ready = [
      ...liveMatches,
      ...admin.where((row) => row['status'] == 'accepted'),
    ];
    final history = admin
        .where((row) => ['declined', 'bundle_created'].contains(row['status']))
        .toList();
    void openHowItWorks() {
      Navigator.of(
        context,
      ).push(drawerRoute<void>(const HowBundleSuggestionsWorkPage()));
    }

    Widget bundleCard(
      Map<String, dynamic> row,
      SellerBundleCardVariant variant, {
      bool isPreview = false,
    }) => SellerBundleCard(
      key: ValueKey('bundle-card-${row['source']}-${row['id']}'),
      row: row,
      variant: variant,
      preview: isPreview,
      money: money,
      date: date,
      onAccept: widget.onAcceptRecommendation,
      onDecline: widget.onDeclineRecommendation,
      onCreate: widget.onCreateBundle,
      onDismiss: row['source'] == 'live'
          ? widget.onDismissRecommendation
          : null,
    );
    Widget previewEmptyState({required String title, required String hint}) =>
        Container(
          key: const ValueKey('seller-bundle-preview-empty'),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: SellerEmptyStateContent(
            icon: Icons.lightbulb_outline,
            title: title,
            hint: hint,
          ),
        );
    final result = <Widget>[
      if (loadingAny)
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: preview ? 0 : 0,
            vertical: 8,
          ),
          child: const LinearProgressIndicator(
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
                  'Unable to load ${source == 'admin' ? 'recommendation history' : 'your suggestions'}.',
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
      final adminFirst = review.isNotEmpty
          ? (review.first, SellerBundleCardVariant.review)
          : admin.any((r) => r['status'] == 'accepted')
          ? (
              admin.firstWhere((r) => r['status'] == 'accepted'),
              SellerBundleCardVariant.compact,
            )
          : null;
      final liveFirst = liveMatches.isNotEmpty
          ? (liveMatches.first, SellerBundleCardVariant.compact)
          : null;
      final liveCards = <(Map<String, dynamic>, SellerBundleCardVariant)>[
        ?adminFirst,
        ?liveFirst,
      ];
      if (liveCards.isNotEmpty) {
        for (var i = 0; i < liveCards.length; i++) {
          if (i > 0) {
            result.add(
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1, color: Color(0xFFE2E8F0)),
              ),
            );
          }
          result.add(
            bundleCard(liveCards[i].$1, liveCards[i].$2, isPreview: true),
          );
        }
      } else if (!widget.recommendationsLoading &&
          !widget.recommendationLoadingSources.contains('live') &&
          !widget.recommendationLoadingSources.contains('admin') &&
          !errors.contains('live') &&
          !errors.contains('admin')) {
        result.add(
          previewEmptyState(
            title: 'No Bundle Suggestions Yet',
            hint:
                'System-generated suggestions from your completed, paid orders will appear here.',
          ),
        );
      }
      return [
        Container(
          key: const ValueKey('seller-bundle-preview-card'),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: HomeAppColors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [...result],
          ),
        ),
      ];
    }
    result.insert(
      0,
      ListTile(
        key: const ValueKey('bundle-how-it-works-banner'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.info_outline, color: HomeAppColors.navy),
        title: Text(
          'How Bundle Suggestions Work',
          style: InterTypography.sized(
            13,
            weight: 600,
            color: HomeAppColors.navy,
          ),
        ),
        trailing: const Icon(Icons.chevron_right, color: HomeAppColors.navy),
        onTap: openHowItWorks,
      ),
    );
    if (ownedProducts.isNotEmpty) {
      result.add(
        InputDecorator(
          decoration: const InputDecoration(
            labelText: 'Filter live suggestions by product',
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              key: const ValueKey('bundle-live-product-filter'),
              value: selectedProduct,
              isExpanded: true,
              items: [
                const DropdownMenuItem(value: '', child: Text('All products')),
                for (final product in ownedProducts)
                  DropdownMenuItem(
                    value: '${product['id']}',
                    child: Text(
                      '${product['name']}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) =>
                  _screen.change(() => _screen._bundleProduct = value ?? ''),
            ),
          ),
        ),
      );
      if (!loadingAny &&
          !errors.contains('live') &&
          selectedProduct.isNotEmpty &&
          liveMatches.isEmpty) {
        result.add(
          previewEmptyState(
            title: 'No qualifying association for this product',
            hint:
                'Live suggestions require enough completed, paid baskets with the same products.',
          ),
        );
      }
    }
    if (!widget.recommendationsLoading &&
        !widget.recommendationLoadingSources.contains('live') &&
        !widget.recommendationLoadingSources.contains('admin') &&
        !errors.contains('live') &&
        !errors.contains('admin') &&
        review.isEmpty &&
        ready.isEmpty &&
        selectedProduct.isEmpty) {
      result.add(_bundleQueueEmpty());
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
          title: 'Start Preparing',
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
          title: 'Ready for Pickup',
          subtitle: 'Waiting for the customer',
          count: ready,
          icon: Icons.inventory_2_outlined,
          destination: SellerDestination.orders,
          ready: true,
        ),
      if (stock > 0)
        (
          title: 'Low or Out of Stock',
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
          child: Text('To Do', style: InterTypography.sized(16, weight: 600)),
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
                      Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(
                          color: Color(0xFFE1F5EE),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check,
                          size: 18,
                          color: Color(0xFF085041),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "You're All Caught Up",
                              style: InterTypography.sized(
                                13,
                                weight: 600,
                                color: const Color(0xFF085041),
                              ),
                            ),
                            Text(
                              'New orders and stock alerts will show here.',
                              style: InterTypography.sized(
                                12,
                                color: HomeAppColors.ink,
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
          Text(
            label,
            style: InterTypography.sized(11.5, color: HomeAppColors.ink),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: InterTypography.sized(
              15,
              weight: 600,
              color: HomeAppColors.navy,
            ),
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
            title: 'Pending Now',
            value: '${overview['pending_orders'] ?? 0}',
            icon: Iconsax.clock_copy,
          ),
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
    const SizedBox(height: 12),
    _salesTrendCard(),
    sectionHeader('Recent Orders', SellerDestination.orders),
    SellerRecentOrders(
      orders: homeRecentOrders,
      money: money,
      date: date,
      onDetails: (row) =>
          _showOrderDetails(context, row, fullProductDetails: true),
    ),
    sectionHeader('Inventory Alerts', SellerDestination.inventory),
    ...inventory(attention: true),
    sectionHeader(
      'Suggested Product Bundles',
      SellerDestination.recommendations,
    ),
    ...suggestions(context, preview: true),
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

  Widget _salesTrendCard() => Container(
    key: const ValueKey('seller-sales-trend-card'),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: HomeAppColors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: HomeAppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Sales Trend',
                style: InterTypography.sized(14, weight: 600),
              ),
            ),
            TextButton(
              style: actionStyle.copyWith(
                minimumSize: const WidgetStatePropertyAll(Size(48, 36)),
                padding: const WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                ),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => widget.onNavigate(SellerDestination.analytics),
              child: _seeAllLabel,
            ),
          ],
        ),
        const SizedBox(height: 12),
        SellerSalesTrend(
          trend: analytics['trend'] is Map
              ? analytics['trend'] as Map
              : const {},
        ),
      ],
    ),
  );

  Widget sectionHeader(String title, SellerDestination destination) => Padding(
    key: ValueKey('seller-section-${destination.name}'),
    padding: const EdgeInsets.only(top: 16, bottom: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: InterTypography.sized(16, weight: 600)),
        ),
        TextButton(
          style: actionStyle,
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

  Widget _salesPeriodChips() {
    final current = '${analytics['period']}';
    final options = <String, String>{
      // A rolling period selected on Home stays visible as its own chip.
      if (!_salesPeriods.containsKey(current)) current: '${analytics['label']}',
      ..._salesPeriods,
    };
    final keys = options.keys.toList();
    return Padding(
      key: const ValueKey('seller-sales-period-chips'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          for (var i = 0; i < keys.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Semantics(
                button: true,
                selected: keys[i] == current,
                child: Material(
                  color: keys[i] == current
                      ? HomeAppColors.navy
                      : HomeAppColors.bundleDivider,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    key: ValueKey('seller-sales-period-${keys[i]}'),
                    borderRadius: BorderRadius.circular(999),
                    onTap: keys[i] == current
                        ? null
                        : () => widget.onPeriod(keys[i]),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 40),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        options[keys[i]]!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _text(
                          12,
                          weight: 600,
                          color: keys[i] == current
                              ? HomeAppColors.white
                              : HomeAppColors.navy,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _salesTotalCard() => Container(
    key: const ValueKey('seller-sales-total-card'),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: HomeAppColors.navy,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Marketplace Sales · ${analytics['label']}',
          style: _text(12, weight: 500, color: const Color(0xFFD2D8FF)),
        ),
        const SizedBox(height: 4),
        Text(
          money(analytics['revenue']),
          style: _text(26, weight: 700, color: HomeAppColors.white),
        ),
        const SizedBox(height: 4),
        Text(
          'Completed and paid orders',
          style: _text(11, color: const Color(0xFFD2D8FF)),
        ),
        if (_trendBadge['visible'] == true) ...[
          const SizedBox(height: 8),
          _SalesTrendBadge(data: _trendBadge),
        ],
      ],
    ),
  );

  Widget _salesStat(String label, String value) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: HomeAppColors.bundleDivider,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: _text(11, color: HomeAppColors.ink)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: _text(17, weight: 600)),
          ),
        ],
      ),
    ),
  );

  Widget _topProductRow(int rank, Map row) => Container(
    key: ValueKey('seller-top-product-$rank'),
    padding: const EdgeInsets.symmetric(vertical: 10),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: HomeAppColors.border)),
    ),
    child: Row(
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: rank == 1 ? HomeAppColors.gold : HomeAppColors.bundleDivider,
          ),
          child: Text('$rank', style: _text(11, weight: 600)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${row['product']}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _text(13, weight: 500, color: HomeAppColors.ink),
              ),
              Text(
                '${row['units']} sold',
                style: _text(11, color: HomeAppColors.ink),
              ),
            ],
          ),
        ),
        Text(money(row['sales']), style: _text(13, weight: 600)),
      ],
    ),
  );

  Widget _salesEmptyState() => Padding(
    key: const ValueKey('seller-sales-empty'),
    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
    child: Column(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: HomeAppColors.bundleDivider,
          ),
          child: const Icon(
            Icons.bar_chart_rounded,
            size: 20,
            color: HomeAppColors.navy,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'No Sales Yet',
          style: _text(15, weight: 600),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          'Completed, paid orders for ${analytics['label']} will show here.',
          style: _text(12, color: HomeAppColors.ink),
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );

  List<Widget> salesAnalytics() {
    final top = maps(analytics['top_products']);
    final revenue =
        double.tryParse(
          '${analytics['revenue']}'.replaceAll(RegExp(r'[^0-9.]'), ''),
        ) ??
        0;
    final hasSales =
        revenue > 0 ||
        top.isNotEmpty ||
        '${analytics['completed_orders']}' != '0';
    return [
      _salesPeriodChips(),
      if (widget.salesRefreshing || widget.salesError != null)
        _salesRefreshFeedback(),
      if (!hasSales)
        // Centered in the space under the period chips.
        SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.6,
          child: Center(child: _salesEmptyState()),
        )
      else ...[
        _salesTotalCard(),
        const SizedBox(height: 10),
        Row(
          children: [
            _salesStat('Orders', quantity(analytics['completed_orders'])),
            const SizedBox(width: 8),
            _salesStat('Units Sold', quantity(analytics['units_sold'])),
            const SizedBox(width: 8),
            _salesStat('Avg Order', money(analytics['average_order_value'])),
          ],
        ),
        const SizedBox(height: 12),
        SellerSalesBars(
          trend: analytics['trend'] is Map
              ? analytics['trend'] as Map
              : const {},
        ),
        heading('Top Selling Products'),
        if (top.isEmpty) message('No completed paid sales in this period.'),
        for (var i = 0; i < top.length; i++) _topProductRow(i + 1, top[i]),
      ],
      // A statement only makes sense when there are sales to list.
      if (hasSales) ...[
        const SizedBox(height: 16),
        SalesStatementButton(
          start: '${analytics['start'] ?? ''}',
          end: '${analytics['end'] ?? ''}',
        ),
      ],
    ];
  }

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

/// Separate listing editor: inventory, options and recipe are never overwritten.
/// Only a press paints ink over the white surface. Hover and keyboard focus
/// are outlines, so a stationary pointer or restored focus cannot tint a card.
class _SellerProductCardInteraction extends StatefulWidget {
  const _SellerProductCardInteraction({
    super.key,
    required this.onTap,
    required this.child,
  });
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_SellerProductCardInteraction> createState() =>
      _SellerProductCardInteractionState();
}

class _SellerProductCardInteractionState
    extends State<_SellerProductCardInteraction> {
  bool _focused = false;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_modeChanged);
  }

  void _modeChanged(FocusHighlightMode mode) {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_modeChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final keyboardFocus =
        _focused &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    final border = keyboardFocus
        ? HomeAppColors.navy
        : _hovered
        ? HomeAppColors.navy.withValues(alpha: .22)
        : Colors.transparent;
    return InkWell(
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
      splashColor: HomeAppColors.navy.withValues(alpha: .09),
      highlightColor: HomeAppColors.navy.withValues(alpha: .045),
      borderRadius: BorderRadius.circular(12),
      onFocusChange: (value) => setState(() => _focused = value),
      onHover: (value) => setState(() => _hovered = value),
      onTap: widget.onTap,
      child: DecoratedBox(
        key: const ValueKey('seller-product-interaction-outline'),
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border, width: keyboardFocus ? 1.5 : 1),
        ),
        child: widget.child,
      ),
    );
  }
}

class _SellerListingDialog extends StatefulWidget {
  const _SellerListingDialog({
    required this.product,
    required this.action,
    required this.service,
    required this.id,
  });
  final Map<String, dynamic> product;
  final String action;
  final SellerApplicationService service;
  final int id;

  @override
  State<_SellerListingDialog> createState() => _SellerListingDialogState();
}

class _SellerListingDialogState extends State<_SellerListingDialog> {
  final _form = GlobalKey<FormState>();
  late final name = TextEditingController(
    text: '${widget.product['name'] ?? ''}',
  );
  late final description = TextEditingController(
    text: '${widget.product['description'] ?? ''}',
  );
  late final price = TextEditingController(
    text: '${widget.product['price'] ?? ''}',
  );
  late final pickup = TextEditingController(
    text: '${widget.product['pickup_spot'] ?? ''}',
  );
  bool busy = false;
  String? error;

  @override
  void dispose() {
    name.dispose();
    description.dispose();
    price.dispose();
    pickup.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy || (widget.action == 'edit' && !_form.currentState!.validate())) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.service.manageProduct(widget.id, {
        'action': widget.action,
        if (widget.action == 'edit') ...{
          'name': name.text.trim(),
          'description': description.text.trim(),
          'price': price.text.trim(),
          'pickup_spot': pickup.text.trim(),
        },
      });
      if (!mounted) return;
      setState(() => busy = false);
      Navigator.pop(context, true);
    } catch (failure) {
      if (!mounted) return;
      setState(() {
        busy = false;
        error = failure is SellerApplicationException
            ? failure.message
            : 'Unable to save. Refresh My Products before retrying.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.action == 'edit';
    final title = switch (widget.action) {
      'edit' => 'Edit Product',
      'publish' => 'Publish Product',
      'unpublish' => 'Unpublish Product',
      'archive' => 'Archive Product',
      _ => 'Restore Product',
    };
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (editing) ...[
                TextFormField(
                  controller: name,
                  enabled: !busy,
                  maxLength: 150,
                  decoration: const InputDecoration(labelText: 'Product Name'),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Enter product name.'
                      : null,
                ),
                TextFormField(
                  controller: description,
                  enabled: !busy,
                  maxLines: 3,
                  maxLength: 10000,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                TextFormField(
                  controller: price,
                  enabled: !busy,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Price'),
                  validator: (v) {
                    final raw = v?.trim() ?? '';
                    final amount = double.tryParse(raw);
                    return amount == null ||
                            !amount.isFinite ||
                            amount <= 0 ||
                            !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(raw)
                        ? 'Enter a valid positive price.'
                        : null;
                  },
                ),
                TextFormField(
                  controller: pickup,
                  enabled: !busy,
                  maxLength: 180,
                  decoration: const InputDecoration(
                    labelText: 'Pickup Spot',
                    helperText: 'Blank uses your default',
                  ),
                ),
                const Text(
                  'Stock, variants, images, category and bundle components are unchanged.',
                ),
              ] else ...[
                Text(
                  '${widget.product['name']}',
                  style: InterTypography.sized(
                    15,
                    weight: 600,
                    color: HomeAppColors.navy,
                  ),
                ),
                const SizedBox(height: 8),
                Text(switch (widget.action) {
                  'publish' =>
                    'Make this listing visible when it meets marketplace eligibility.',
                  'unpublish' =>
                    'Hide this product from buyers. You can publish it again later. Active orders must be resolved first.',
                  'archive' =>
                    'Hide and archive this product. Inventory and order history are retained. Active orders must be resolved first.',
                  _ =>
                    'Restore your archived listing with its previous publication status.',
                }),
              ],
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: Color(0xFFB42318))),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('seller-listing-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: widget.action == 'archive'
                  ? const Color(0xFFB42318)
                  : HomeAppColors.navy,
              foregroundColor: Colors.white,
            ),
            onPressed: busy ? null : save,
            child: Text(
              busy
                  ? 'Saving...'
                  : editing
                  ? 'Save Changes'
                  : title,
            ),
          ),
        ],
      ),
    );
  }
}
