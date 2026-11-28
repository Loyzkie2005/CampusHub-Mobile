import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/demo_bundle_store.dart';
import '../../theme/app_typography.dart';
import '../home/home_preview_cards.dart';
import '../product_image.dart';
import 'package:get/get.dart' show GetBuilder;
import '../../controllers/screen_controller.dart';

part '../../controllers/screens/seller_bundle_card_controllers.dart';

enum SellerBundleCardVariant { review, compact, demo, history }

/// A seller's next action. Evidence and prices are supplied by Django, never mined here.
class SellerBundleCard extends StatefulWidget {
  const SellerBundleCard({
    super.key,
    required this.row,
    required this.variant,
    required this.money,
    required this.date,
    this.onAccept,
    this.onDecline,
    this.onCreate,
    this.onDismiss,
  });

  final Map<String, dynamic> row;
  final SellerBundleCardVariant variant;
  final String Function(dynamic) money, date;
  final FutureOr<void> Function(Map<String, dynamic>)? onAccept,
      onCreate,
      onDismiss;
  final Future<void> Function(Map<String, dynamic>, String?)? onDecline;

  static const declineReasons = {
    'out_of_stock': 'Out of stock or limited supply',
    'not_together': 'Not sold together',
    'price_low': 'Suggested price is too low',
    'other': 'Other reason',
  };

  @override
  State<SellerBundleCard> createState() => _SellerBundleCardState();
}

class _SellerBundleCardState extends State<SellerBundleCard> {
  late final SellerBundleCardController _screen = SellerBundleCardController(
    () => widget,
  );

  @override
  Widget build(BuildContext context) => GetBuilder<SellerBundleCardController>(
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

  Map get _explanation => widget.row['explanation'] is Map
      ? widget.row['explanation'] as Map
      : const {};
  String? _reason({bool demo = false}) {
    if (!demo && widget.row['can_create'] == false) {
      final reason = '${widget.row['creation_reason'] ?? ''}'.trim();
      return reason.isEmpty ? null : reason;
    }
    if (_explanation.isEmpty) return demo ? 'Example product pair' : null;
    final together = _explanation['together_count'];
    final orders = _explanation['order_count'];
    return demo
        ? 'Bought together in $together of $orders example orders'
        : 'Bought together in $together of your $orders orders';
  }

  String get _id => '${widget.row['id']}';
  List<Map<String, dynamic>> get _products =>
      (widget.row['products'] as List? ?? [])
          .whereType<Map>()
          .map((p) => Map<String, dynamic>.from(p))
          .take(2)
          .toList();
  String get _names => _products.map((p) => '${p['name']}').join(' + ');
  TextStyle _text(
    double size, {
    int weight = 400,
    Color color = HomeAppColors.ink,
  }) => InterTypography.sized(size, weight: weight, color: color);

  ButtonStyle _button({bool outlined = false, double height = 44}) =>
      (outlined ? OutlinedButton.styleFrom : FilledButton.styleFrom)(
        foregroundColor: outlined ? HomeAppColors.navy : HomeAppColors.white,
        backgroundColor: outlined ? HomeAppColors.white : HomeAppColors.navy,
        disabledForegroundColor: HomeAppColors.ink,
        disabledBackgroundColor: HomeAppColors.bundleLight,
        minimumSize: Size(0, height),
        tapTargetSize: height == 44
            ? MaterialTapTargetSize.shrinkWrap
            : MaterialTapTargetSize.padded,
        padding: height == 44
            ? const EdgeInsets.symmetric(horizontal: 8, vertical: 8)
            : const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        textStyle: _text(12, weight: 600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: outlined ? const BorderSide(color: HomeAppColors.navy) : null,
      );

  String get _sentDate {
    final raw = widget.row['sent_at'];
    if (raw == null || '$raw'.isEmpty) return '';
    final parsed = DateTime.tryParse('$raw')?.toLocal();
    if (parsed == null) return widget.date(raw);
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
    return '${months[parsed.month - 1]} ${parsed.day}';
  }

  Future<void> _run(
    FutureOr<void> Function(Map<String, dynamic>) callback,
    String failure,
  ) async {
    if (_screen._busy) return;
    _screen.change(() => _screen._busy = true);
    try {
      await callback(widget.row);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(failure)));
      }
    } finally {
      if (mounted) _screen.change(() => _screen._busy = false);
    }
  }

  Future<void> _decline() async {
    if (_screen._busy || widget.onDecline == null) return;
    _screen.change(() => _screen._busy = true);
    String? selected;
    var busy = false;
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        isDismissible: false,
        enableDrag: false,
        showDragHandle: true,
        backgroundColor: HomeAppColors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (sheetContext) => StatefulBuilder(
          builder: (sheetContext, update) {
            Future<void> submit(String? reason) async {
              if (busy) return;
              update(() => busy = true);
              try {
                await widget.onDecline!(widget.row, reason);
                if (sheetContext.mounted) Navigator.of(sheetContext).pop();
              } catch (_) {
                if (sheetContext.mounted) {
                  update(() => busy = false);
                  ScaffoldMessenger.of(sheetContext).showSnackBar(
                    const SnackBar(
                      content: Text('Unable to decline this bundle. Retry.'),
                    ),
                  );
                }
              }
            }

            return PopScope(
              canPop: !busy,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(sheetContext).height * .9,
                ),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    0,
                    16,
                    16 + MediaQuery.viewInsetsOf(sheetContext).bottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Decline This Bundle?',
                        style: _text(
                          14,
                          weight: 600,
                          color: HomeAppColors.navy,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "The admin sees your reason. You can't undo this.",
                        style: _text(12),
                      ),
                      const SizedBox(height: 16),
                      for (final entry
                          in SellerBundleCard.declineReasons.entries) ...[
                        Semantics(
                          checked: selected == entry.key,
                          inMutuallyExclusiveGroup: true,
                          enabled: !busy,
                          child: Material(
                            color: selected == entry.key
                                ? HomeAppColors.bundleLight
                                : HomeAppColors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(
                                color: selected == entry.key
                                    ? HomeAppColors.navy
                                    : HomeAppColors.border,
                              ),
                            ),
                            child: InkWell(
                              key: ValueKey('bundle-reason-${entry.key}'),
                              borderRadius: BorderRadius.circular(10),
                              onTap: busy
                                  ? null
                                  : () => update(() => selected = entry.key),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 48,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      Icon(
                                        selected == entry.key
                                            ? Icons.radio_button_checked
                                            : Icons.radio_button_unchecked,
                                        color: HomeAppColors.navy,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          entry.key == 'not_together'
                                              ? 'These items are not sold together'
                                              : entry.value,
                                          style: _text(12),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: _button(outlined: true, height: 48),
                              onPressed: busy
                                  ? null
                                  : () => Navigator.of(sheetContext).pop(),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton(
                              key: ValueKey('bundle-decline-confirm-$_id'),
                              style: _button(height: 48),
                              onPressed: busy || selected == null
                                  ? null
                                  : () => submit(selected),
                              child: const Text('Decline Bundle'),
                            ),
                          ),
                        ],
                      ),
                      TextButton(
                        key: ValueKey('bundle-skip-reason-$_id'),
                        style: TextButton.styleFrom(
                          foregroundColor: HomeAppColors.navy,
                          disabledForegroundColor: HomeAppColors.ink,
                          textStyle: _text(12, weight: 600),
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: busy ? null : () => submit(null),
                        child: const Text('Skip reason'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
    } finally {
      if (mounted) _screen.change(() => _screen._busy = false);
    }
  }

  Widget _actions(List<Widget> buttons) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Row(
      children: [
        for (var i = 0; i < buttons.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: buttons[i]),
        ],
      ],
    ),
  );

  Widget _review() => Padding(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Body(
          source: 'From admin',
          products: _products,
          reason: _reason(),
          reasonKey: ValueKey('bundle-explanation-$_id'),
        ),
        _actions([
          OutlinedButton(
            key: ValueKey('bundle-decline-$_id'),
            style: _button(outlined: true),
            onPressed: _screen._busy || widget.onDecline == null
                ? null
                : _decline,
            child: const Text('Decline'),
          ),
          FilledButton(
            key: ValueKey('bundle-accept-$_id'),
            style: _button(),
            onPressed:
                _screen._busy ||
                    widget.onAccept == null ||
                    widget.row['can_create'] == false
                ? null
                : () => _run(
                    widget.onAccept!,
                    'Unable to accept this bundle. Retry.',
                  ),
            child: const Text('Accept'),
          ),
        ]),
      ],
    ),
  );

  Widget _compact() {
    final live = widget.row['source'] == 'live';
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Body(
            source: live ? 'From your orders' : 'From admin · Accepted',
            products: _products,
            reason: _reason(),
            reasonKey: ValueKey('bundle-explanation-$_id'),
          ),
          _actions([
            if (live)
              OutlinedButton(
                style: _button(outlined: true),
                onPressed: _screen._busy || widget.onDismiss == null
                    ? null
                    : () => _run(
                        widget.onDismiss!,
                        'Unable to dismiss this bundle. Retry.',
                      ),
                child: const Text('Dismiss'),
              ),
            FilledButton(
              key: ValueKey('bundle-create-$_id'),
              style: _button(),
              onPressed:
                  _screen._busy ||
                      widget.row['can_create'] == false ||
                      widget.onCreate == null
                  ? null
                  : () => _run(
                      widget.onCreate!,
                      'Unable to open this bundle. Retry.',
                    ),
              child: const Text('Create Bundle'),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _chip(String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xFFFEF3D6),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      label,
      style: _text(11, weight: 700, color: const Color(0xFF4A3300)),
    ),
  );

  Widget _demo() => CustomPaint(
    painter: const _DashedBorder(),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Body(
            sourceBadge: _chip('Sample Dataset'),
            products: _products,
            reason: _reason(demo: true),
          ),
          if (DemoBundleStore.validPair(widget.row))
            _actions([
              OutlinedButton(
                key: ValueKey('bundle-demo-create-$_id'),
                style: _button(outlined: true, height: 44),
                onPressed: _screen._busy || widget.onCreate == null
                    ? null
                    : () => _run(
                        widget.onCreate!,
                        'Unable to open the demo. Retry.',
                      ),
                child: const Text('Try Sample Bundle'),
              ),
            ]),
        ],
      ),
    ),
  );

  Widget _history() {
    final reason =
        SellerBundleCard.declineReasons[widget.row['decline_reason']];
    final status = widget.row['status'] == 'bundle_created'
        ? 'Bundle Created'
        : 'Declined${reason == null ? '' : ' · $reason'}';
    return LayoutBuilder(
      builder: (context, constraints) {
        final nameWidth = _longestWord(
          context,
          _names,
          _text(12.5, weight: 500),
        );
        final statusWidth = _longestWord(
          context,
          status,
          _text(11, weight: 500),
        );
        final inlineDate =
            constraints.maxWidth >=
            98 +
                _measureText(context, '+', _text(14, weight: 600)) +
                (nameWidth > statusWidth ? nameWidth : statusWidth) +
                _measureText(context, _sentDate, _text(11));
        return Column(
          children: [
            const Divider(height: 1, color: HomeAppColors.bundleDivider),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  _PairPhotos(products: _products, size: 40),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _names,
                          style: _text(12.5, weight: 500),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          status,
                          style: _text(
                            11,
                            weight: 500,
                            color: HomeAppColors.navy,
                          ),
                        ),
                        if (!inlineDate && _sentDate.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(_sentDate, style: _text(11)),
                        ],
                      ],
                    ),
                  ),
                  if (inlineDate && _sentDate.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Text(_sentDate, style: _text(11)),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildView(BuildContext context) {
    if (widget.variant == SellerBundleCardVariant.history) return _history();
    return Material(
      color: HomeAppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: widget.variant == SellerBundleCardVariant.demo
            ? BorderSide.none
            : const BorderSide(color: HomeAppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: switch (widget.variant) {
        SellerBundleCardVariant.review => _review(),
        SellerBundleCardVariant.compact => _compact(),
        SellerBundleCardVariant.demo => _demo(),
        SellerBundleCardVariant.history => _history(),
      },
    );
  }
}

Widget _thumb(Map<String, dynamic> product, double size) => SizedBox(
  width: size,
  height: size,
  child: ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: ProductImage(
      imageUrl: '${product['image_url'] ?? ''}',
      fit: BoxFit.cover,
      backgroundColor: HomeAppColors.bundleLight,
      fallbackColor: HomeAppColors.navy,
      fallbackIcon: Icons.inventory_2_outlined,
      fallbackSize: 20,
    ),
  ),
);

class _PairPhotos extends StatelessWidget {
  const _PairPhotos({required this.products, this.size = 44});
  final List<Map<String, dynamic>> products;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < products.length; i++) ...[
        if (i > 0)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '+',
              style: InterTypography.sized(
                14,
                weight: 600,
                color: HomeAppColors.navy,
              ),
            ),
          ),
        _thumb(products[i], size),
      ],
    ],
  );
}

class _Body extends StatelessWidget {
  const _Body({
    this.source,
    this.sourceBadge,
    required this.products,
    this.reason,
    this.reasonKey,
  });
  final Widget? sourceBadge;
  final String? source, reason;
  final Key? reasonKey;
  final List<Map<String, dynamic>> products;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _PairPhotos(products: products),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (sourceBadge != null) ...[
              Align(alignment: Alignment.centerLeft, child: sourceBadge!),
              const SizedBox(height: 4),
            ] else if (source != null) ...[
              Text(
                source!,
                style: InterTypography.sized(
                  11.5,
                  weight: 600,
                  color: HomeAppColors.navy,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
            ],
            Text(
              products.map((p) => '${p['name']}').join(' + '),
              style: InterTypography.sized(
                13.5,
                weight: 600,
                color: HomeAppColors.ink,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (reason != null) ...[
              const SizedBox(height: 2),
              Text(
                reason!,
                key: reasonKey,
                style: InterTypography.sized(12, color: HomeAppColors.ink),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    ],
  );
}

double _measureText(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

double _longestWord(BuildContext context, String text, TextStyle style) => text
    .split(RegExp(r'\s+'))
    .map((word) => _measureText(context, word, style))
    .fold(0.0, (a, b) => a > b ? a : b);

class _DashedBorder extends CustomPainter {
  const _DashedBorder();
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      );
    final paint = Paint()
      ..color = HomeAppColors.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in path.computeMetrics()) {
      for (var offset = 0.0; offset < metric.length; offset += 7) {
        canvas.drawPath(
          metric.extractPath(offset, (offset + 4).clamp(0, metric.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorder oldDelegate) => false;
}
