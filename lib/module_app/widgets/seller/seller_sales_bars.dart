import 'package:flutter/material.dart';

import '../../theme/app_typography.dart';
import '../home/home_preview_cards.dart';
import 'seller_shop_card.dart';

/// Sales by Day bar chart for the seller Sales page (best day in gold).
class SellerSalesBars extends StatelessWidget {
  const SellerSalesBars({super.key, required this.trend});

  final Map trend;

  @override
  Widget build(BuildContext context) {
    final labels = (trend['labels'] as List? ?? const []).map((e) => '$e').toList();
    final raw = trend['sales'] as List? ?? const [];
    final sales = [
      for (var i = 0; i < labels.length; i++)
        i < raw.length ? (double.tryParse('${raw[i]}'.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0) : 0.0,
    ];
    final best = sales.isEmpty ? 0.0 : sales.reduce((a, b) => a > b ? a : b);
    final bestIndex = best > 0 ? sales.indexOf(best) : -1;
    final showEvery = labels.length <= 7 ? 1 : (labels.length / 4).ceil();
    return Container(
      key: const ValueKey('seller-sales-bars'),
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
              Expanded(
                child: Text('Sales by Day',
                    style: InterTypography.sized(14, weight: 600, color: HomeAppColors.navy)),
              ),
              if (bestIndex >= 0)
                Text('Best: ${labels[bestIndex]}',
                    style: InterTypography.sized(11, weight: 500, color: HomeAppColors.ink)),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 130,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < sales.length; i++)
                  Expanded(
                    child: Semantics(
                      label: '${labels[i]} ${formatSellerMoney(sales[i])}',
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: sales.length > 14 ? 1 : 3),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (i == bestIndex && sales.length <= 7)
                              FittedBox(
                                child: Text(formatSellerMoney(sales[i]).split('.').first,
                                    style: InterTypography.sized(10, weight: 600, color: HomeAppColors.navy)),
                              ),
                            const SizedBox(height: 2),
                            Container(
                              height: best > 0 ? (sales[i] / best * 90).clamp(4, 90).toDouble() : 4,
                              decoration: BoxDecoration(
                                color: i == bestIndex
                                    ? HomeAppColors.gold
                                    : sales[i] > 0
                                        ? HomeAppColors.navy
                                        : HomeAppColors.border,
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                              ),
                            ),
                            const SizedBox(height: 4),
                            SizedBox(
                              height: 14,
                              child: (i % showEvery == 0 || i == sales.length - 1)
                                  ? FittedBox(
                                      child: Text(labels[i],
                                          style: InterTypography.sized(10, color: HomeAppColors.ink)),
                                    )
                                  : null,
                            ),
                          ],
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
  }
}
