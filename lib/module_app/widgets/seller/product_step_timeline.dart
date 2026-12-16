import 'package:campushub/module_app/theme/app_typography.dart';
import 'package:flutter/material.dart';

import 'product_inventory_fields.dart';
import '../facilities/booking_widgets.dart' show BookingSteps;

/// Horizontal timeline stepper for the retained Add Product draft.
class ProductStepTimeline extends StatelessWidget {
  const ProductStepTimeline({
    super.key,
    required this.current,
    required this.labels,
    this.onTap,
    this.bookingStyle = false,
  });

  final int current;
  final List<String> labels;
  final ValueChanged<int>? onTap;
  final bool bookingStyle;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(11) / 11;
      final minimumWidth = labels.length * 64.0 * scale;
      final timeline = bookingStyle
          ? BookingSteps(
              current,
              key: const ValueKey('product-step-timeline'),
              labels: labels,
              connected: current != 0,
              onCompletedStepTap: onTap,
              stepKeyPrefix: 'product-step',
            )
          : Row(
              key: const ValueKey('product-step-timeline'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (var i = 0; i < labels.length; i++) _step(i)],
            );
      if (constraints.maxWidth >= minimumWidth) return timeline;
      return SingleChildScrollView(
        key: const ValueKey('product-step-scroll'),
        scrollDirection: Axis.horizontal,
        reverse: current >= labels.length - 2,
        child: SizedBox(width: minimumWidth, child: timeline),
      );
    },
  );

  Widget _step(int i) {
    final done = i < current;
    final active = i == current;
    final circle = Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done || active ? ProductFormStyle.navy : Colors.white,
        border: Border.all(
          color: done || active
              ? ProductFormStyle.navy
              : ProductFormStyle.border,
          width: 2,
        ),
      ),
      child: done
          ? const Icon(Icons.check, size: 14, color: Colors.white)
          : Text(
              '${i + 1}',
              style: AppTypography.text(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: active ? ProductFormStyle.gold : ProductFormStyle.muted,
              ),
            ),
    );
    final target = done
        ? Material(
            type: MaterialType.transparency,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap == null ? null : () => onTap!(i),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(child: circle),
              ),
            ),
          )
        : SizedBox(height: 48, child: Center(child: circle));

    return Expanded(
      child: Semantics(
        key: ValueKey('product-step-$i'),
        label: 'Step ${i + 1} of ${labels.length}: ${labels[i]}',
        selected: active,
        button: done,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 48,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: i > 0
                            ? Container(
                                height: 2,
                                color: (i - 1) < current
                                    ? ProductFormStyle.navy
                                    : ProductFormStyle.border,
                              )
                            : const SizedBox.shrink(),
                      ),
                      const SizedBox(width: 28),
                      Expanded(
                        child: i < labels.length - 1
                            ? Container(
                                height: 2,
                                color: done
                                    ? ProductFormStyle.navy
                                    : ProductFormStyle.border,
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                  target,
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              labels[i],
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.text(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: active ? ProductFormStyle.navy : ProductFormStyle.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
