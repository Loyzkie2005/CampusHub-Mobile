import 'package:flutter/material.dart';

import '../theme/app_typography.dart';
import '../widgets/home/home_preview_cards.dart';

/// Counts and Apriori measures for one suggestion row, from the seller-safe
/// explanation (together/order/first/second counts) or raw metrics if present.
class BundleMetrics {
  const BundleMetrics({
    this.together,
    this.orders,
    this.first,
    this.second,
    this.support,
    this.confidence,
    this.lift,
  });

  final int? together, orders, first, second;
  final double? support, confidence, lift; // support/confidence as 0–1

  static num? _num(dynamic value) =>
      value is num ? value : num.tryParse('${value ?? ''}');

  factory BundleMetrics.of(Map<String, dynamic> row) {
    final m = <String, dynamic>{
      if (row['explanation'] is Map)
        ...Map<String, dynamic>.from(row['explanation'] as Map),
      if (row['metrics'] is Map)
        ...Map<String, dynamic>.from(row['metrics'] as Map),
      if (row['evidence'] is Map)
        ...Map<String, dynamic>.from(row['evidence'] as Map),
    };
    final together = _num(m['together_count'])?.toInt();
    final orders = _num(m['order_count'] ?? m['seller_transactions'])?.toInt();
    final first = _num(m['first_count'] ?? m['source_count'])?.toInt();
    final second = _num(m['second_count'] ?? m['target_count'])?.toInt();
    double? pct(num? v) => v == null ? null : (v > 1 ? v / 100 : v.toDouble());
    var support = pct(_num(m['support']));
    var confidence = pct(_num(m['confidence']));
    var lift = _num(m['lift'])?.toDouble();
    if (support == null && together != null && (orders ?? 0) > 0) {
      support = together / orders!;
    }
    if (confidence == null && together != null && (first ?? 0) > 0) {
      confidence = together / first!;
    }
    if (lift == null &&
        confidence != null &&
        (second ?? 0) > 0 &&
        (orders ?? 0) > 0) {
      lift = confidence / (second! / orders!);
    }
    return BundleMetrics(
      together: together,
      orders: orders,
      first: first,
      second: second,
      support: support,
      confidence: confidence,
      lift: lift,
    );
  }

  static String pctText(double? v) =>
      v == null ? '—' : '${(v * 100).toStringAsFixed(1)}%';
  static String liftText(double? v) => v == null ? '—' : v.toStringAsFixed(2);
}

/// Explain actual seller recommendations without sample transactions or demo products.
class HowBundleSuggestionsWorkPage extends StatelessWidget {
  const HowBundleSuggestionsWorkPage({
    super.key,
    this.sampleRow = const {},
    this.sampleRows = const [],
    this.summary = const {},
    this.thresholds = const {},
  });
  // Compatibility for retired test-only callers; no sample inputs are rendered.
  final Map<String, dynamic> sampleRow, summary, thresholds;
  final List<Map<String, dynamic>> sampleRows;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(
      title: const Text('How Bundle Suggestions Work'),
      backgroundColor: Colors.white,
      foregroundColor: HomeAppColors.navy,
      elevation: 0,
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Recommendations from your real orders',
            style: InterTypography.sized(
              19,
              weight: 600,
              color: HomeAppColors.navy,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'CampusHub automatically analyzes completed and paid orders from your shop using the Apriori algorithm.',
            style: InterTypography.sized(14),
          ),
          for (final (title, body) in const [
            (
              '1. Collect eligible orders',
              'Only completed, paid purchases count. Unpaid, cancelled and other sellers? orders do not contribute.',
            ),
            (
              '2. Find products bought together',
              'The system groups products in the same checkout and checks whether combinations meet the association criteria.',
            ),
            (
              '3. Review your suggestions',
              'Eligible combinations appear automatically. You can review the products and decide whether to create or dismiss a suggestion.',
            ),
            (
              '4. Create your bundle',
              'Set your own bundle details and price. CampusHub checks availability and ownership before saving.',
            ),
          ]) ...[
            const SizedBox(height: 20),
            Text(
              title,
              style: InterTypography.sized(
                15,
                weight: 600,
                color: HomeAppColors.navy,
              ),
            ),
            const SizedBox(height: 6),
            Text(body, style: InterTypography.sized(14)),
          ],
          const SizedBox(height: 20),
          Text(
            'No suggestions yet?',
            style: InterTypography.sized(
              15,
              weight: 600,
              color: HomeAppColors.navy,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Suggestions appear once enough eligible purchases qualify. A suggestion is optional, not a guarantee of sales.',
            style: InterTypography.sized(14),
          ),
        ],
      ),
    ),
  );
}
