import '../../screens/how_bundle_suggestions_work_page.dart' show BundleMetrics;
import 'dart:async';

import 'package:flutter/material.dart';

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
    this.preview = false,
    this.onLearnMore,
    this.onAccept,
    this.onDecline,
    this.onCreate,
    this.onDismiss,
  });

  final Map<String, dynamic> row;
  final SellerBundleCardVariant variant;
  final bool preview;
  final VoidCallback? onLearnMore;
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
  String? _reason() {
    if (widget.row['can_create'] == false) {
      final reason = '${widget.row['creation_reason'] ?? ''}'.trim();
      return reason.isEmpty ? null : reason;
    }
    if (widget.row['source'] == 'admin' && widget.row['origin'] != 'system') {
      return 'Previously highlighted by Marketplace Admin.';
    }
    if (_explanation.isEmpty) return null;
    final together = _explanation['together_count'];
    final orders = _explanation['order_count'];
    return 'Bought together in $together of $orders completed, paid baskets.';
  }

  Future<void> _confirmDismiss() async {
    if (_screen._busy || widget.onDismiss == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(
          'Dismiss Suggestion?',
          style: _text(16, weight: 600, color: HomeAppColors.navy),
        ),
        content: Text(
          'This removes the suggestion from your list.',
          style: _text(13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: _button(height: 40),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Dismiss'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _run(widget.onDismiss!, 'Unable to dismiss this bundle. Retry.');
    }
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

  Widget _previewPhotoTile(Map<String, dynamic> product) {
    final rawName = '${product['name'] ?? ''}'.trim();
    final initial = rawName.isEmpty
        ? '?'
        : rawName.substring(0, 1).toUpperCase();
    final letterFallback = ColoredBox(
      color: const Color(0xFFEEF0F8),
      child: Center(
        child: Text(
          initial,
          style: InterTypography.sized(
            24,
            weight: 700,
            color: HomeAppColors.navy,
          ),
        ),
      ),
    );
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFEEF0F8),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        clipBehavior: Clip.antiAlias,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: ProductImage(
            imageUrl: '${product['image_url'] ?? ''}',
            fit: BoxFit.cover,
            backgroundColor: const Color(0xFFEEF0F8),
            fallback: letterFallback,
          ),
        ),
      ),
    );
  }

  Widget _previewBadge(String label, {required Color bg, required Color fg}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          style: _text(11, weight: 600, color: fg),
        ),
      );

  Widget _previewCard() {
    final products = _products;
    final review = widget.variant == SellerBundleCardVariant.review;
    final live = widget.row['source'] == 'live';
    final reason = _reason();
    final Widget badge = live
        ? _previewBadge(
            'Suggested for You',
            bg: const Color(0xFFE1F5EE),
            fg: const Color(0xFF085041),
          )
        : _previewBadge(
            'Earlier Recommendation',
            bg: const Color(0xFFEEF0F8),
            fg: HomeAppColors.navy,
          );

    final Widget action = review
        ? _actions([
            OutlinedButton(
              key: ValueKey('bundle-decline-$_id'),
              style: _button(outlined: true),
              onPressed: _screen._busy || widget.onDecline == null
                  ? null
                  : _decline,
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Decline'),
              ),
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
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Accept'),
              ),
            ),
          ])
        : _actions([
            if (live)
              OutlinedButton(
                key: ValueKey('bundle-dismiss-$_id'),
                style: _button(outlined: true),
                onPressed: _screen._busy || widget.onDismiss == null
                    ? null
                    : _confirmDismiss,
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Dismiss'),
                ),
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
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Create Bundle'),
              ),
            ),
          ]);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (products.length == 2) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: _previewPhotoTile(products[0])),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: HomeAppColors.gold,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.add, size: 15, color: Colors.white),
                ),
              ),
              Expanded(child: _previewPhotoTile(products[1])),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < 2; i++) ...[
                if (i > 0) const SizedBox(width: 36),
                Expanded(
                  child: Text(
                    '${products[i]['name'] ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: InterTypography.sized(
                      12,
                      weight: 500,
                      color: HomeAppColors.navy,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                _names,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: InterTypography.sized(
                  14,
                  weight: 600,
                  color: HomeAppColors.navy,
                ),
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: FittedBox(fit: BoxFit.scaleDown, child: badge),
            ),
          ],
        ),
        if (reason != null) ...[
          const SizedBox(height: 4),
          Text(
            reason,
            key: ValueKey('bundle-explanation-$_id'),
            style: _text(12, color: HomeAppColors.ink),
          ),
          if (!widget.preview && widget.row['source'] == 'live')
            _liveEvidence(),
        ],
        action,
      ],
    );
  }

  Widget _liveEvidence() {
    final metrics = BundleMetrics.of(widget.row);
    final antecedent = '${widget.row['antecedent_id']}';
    final products = _products;
    if (products.length != 2 ||
        metrics.confidence == null ||
        metrics.lift == null) {
      return const SizedBox.shrink();
    }
    final first = '${products[0]['id']}' == antecedent ? 0 : 1;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        'Support ${BundleMetrics.pctText(metrics.support)} · '
        'Confidence ${BundleMetrics.pctText(metrics.confidence)} '
        '(${products[first]['name']} to ${products[1 - first]['name']}) · '
        'Lift ${BundleMetrics.liftText(metrics.lift)}',
        style: _text(12, color: HomeAppColors.ink),
      ),
    );
  }

  Widget _buildView(BuildContext context) {
    if (widget.variant == SellerBundleCardVariant.demo ||
        widget.row['source'] == 'synthetic') {
      return const SizedBox.shrink();
    }
    if (widget.variant == SellerBundleCardVariant.history) return _history();
    if (widget.preview) {
      return _previewCard();
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: HomeAppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: _previewCard(),
    );
  }
}

Widget _thumb(Map<String, dynamic> product, double size) {
  final rawName = '${product['name'] ?? ''}'.trim();
  final initial = rawName.isEmpty ? '?' : rawName.substring(0, 1).toUpperCase();
  final letterFallback = Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    color: const Color(0xFFEEF0F8),
    child: Text(
      initial,
      style: InterTypography.sized(15, weight: 700, color: HomeAppColors.navy),
    ),
  );
  return SizedBox(
    width: size,
    height: size,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: ProductImage(
        imageUrl: '${product['image_url'] ?? ''}',
        fit: BoxFit.cover,
        backgroundColor: const Color(0xFFEEF0F8),
        fallback: letterFallback,
      ),
    ),
  );
}

class _PairPhotos extends StatelessWidget {
  const _PairPhotos({required this.products, this.size = 42});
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
