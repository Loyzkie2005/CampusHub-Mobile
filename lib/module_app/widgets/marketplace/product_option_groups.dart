import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../models/product_customization.dart';
import '../../theme/app_typography.dart';
import '../home/home_preview_cards.dart' show HomeAppColors;
import '../product_image.dart';

/// How a group's options are shown. Chosen automatically per group.
enum OptionGroupStyle {
  /// Every option has a seller color → 34px color circles.
  color,

  /// Single choice, every name ≤ 4 characters, no extra prices → size boxes.
  size,

  /// Everything else (long names, flavors, add-ons, priced options) → rows.
  list,
}

OptionGroupStyle optionGroupStyle(ProductCustomizationGroup group) {
  final options = group.options;
  if (options.isNotEmpty && options.every((o) => o.color != null)) {
    return OptionGroupStyle.color;
  }
  if (!group.isMultiple &&
      options.every(
        (o) => o.name.characters.length <= 4 && o.extraPrice <= 0,
      )) {
    return OptionGroupStyle.size;
  }
  return OptionGroupStyle.list;
}

/// Colors used only by the option groups.
abstract final class _OptionColors {
  static const band = Color(0xFFF7F8FC);
  static const border = HomeAppColors.border; // #E2E8F0
  // Red is used ONLY for the required asterisk and the missing-choice error.
  static const error = Color(0xFFB42318);
  static const lowStockFill = HomeAppColors.bundlePaleGold; // #FEF3D6
  static const lowStockText = HomeAppColors.todoAttentionText; // #4A3300
}

/// Inline option groups on Product Details (FoodPanda-style rows, size boxes,
/// color circles), separated by 8px #F7F8FC bands.
class ProductOptionGroups extends StatelessWidget {
  const ProductOptionGroups({
    super.key,
    required this.groups,
    required this.selected,
    required this.basePrice,
    required this.onSelected,
    required this.groupKeys,
    this.errorGroup,
    this.limitGroup,
  });

  final List<ProductCustomizationGroup> groups;

  /// Group name → selected option names.
  final Map<String, Set<String>> selected;

  /// Product base price; single-choice rows show base + extra.
  final double basePrice;
  final void Function(ProductCustomizationGroup group, String option)
  onSelected;

  /// One key per group name, used to scroll to a missing required group.
  final Map<String, GlobalKey> groupKeys;

  /// Group currently flagged "Choose one to continue", if any.
  final String? errorGroup;
  final String? limitGroup;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final group in groups) ...[
        const _Band(),
        KeyedSubtree(
          key: groupKeys.putIfAbsent(group.name, GlobalKey.new),
          child: _OptionGroupSection(
            group: group,
            selected: selected[group.name] ?? const {},
            basePrice: basePrice,
            onSelected: onSelected,
            showError: errorGroup == group.name,
            showLimit: limitGroup == group.name,
          ),
        ),
      ],
      const _Band(),
    ],
  );
}

/// Full-bleed 8px band; reaches past the page's 20px side padding.
class _Band extends StatelessWidget {
  const _Band();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SizedBox(
      height: 8,
      child: OverflowBox(
        minWidth: box.maxWidth + 40,
        maxWidth: box.maxWidth + 40,
        child: const ColoredBox(
          color: _OptionColors.band,
          child: SizedBox.expand(),
        ),
      ),
    ),
  );
}

class _OptionGroupSection extends StatelessWidget {
  const _OptionGroupSection({
    required this.group,
    required this.selected,
    required this.basePrice,
    required this.onSelected,
    required this.showError,
    this.showLimit = false,
  });

  final ProductCustomizationGroup group;
  final Set<String> selected;
  final double basePrice;
  final void Function(ProductCustomizationGroup, String) onSelected;
  final bool showError;
  final bool showLimit;

  @override
  Widget build(BuildContext context) {
    final style = optionGroupStyle(group);
    final chosen = group.options.where((o) => selected.contains(o.name));
    // Color groups name the chosen color in the title ("Color: Navy").
    final title = style == OptionGroupStyle.color && chosen.isNotEmpty
        ? '${group.name}: ${chosen.first.name}'
        : group.name;
    final lowStock = _lowStockNote(chosen);
    final reserveImage = group.options.any((o) => o.imageUrl.isNotEmpty);

    final body = switch (style) {
      OptionGroupStyle.color => Wrap(
        children: [
          for (final option in group.options)
            _ColorCircle(
              group: group,
              option: option,
              selected: selected.contains(option.name),
              onTap: () => onSelected(group, option.name),
            ),
        ],
      ),
      OptionGroupStyle.size => Wrap(
        spacing: 8,
        children: [
          for (final option in group.options)
            _SizeBox(
              basePrice: basePrice,
              group: group,
              option: option,
              selected: selected.contains(option.name),
              onTap: () => onSelected(group, option.name),
            ),
        ],
      ),
      OptionGroupStyle.list => Column(
        children: [
          for (var i = 0; i < group.options.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                color: _OptionColors.border,
              ),
            _OptionRow(
              group: group,
              option: group.options[i],
              selected: selected.contains(group.options[i].name),
              basePrice: basePrice,
              reserveImage: reserveImage,
              onTap: () => onSelected(group, group.options[i].name),
            ),
          ],
        ],
      ),
    };

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          key: ValueKey('variant-group-${group.name}'),
          padding: EdgeInsets.only(
            top: 16,
            bottom: style == OptionGroupStyle.list ? 4 : 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: title),
                    if (group.required)
                      const TextSpan(
                        text: ' *',
                        style: TextStyle(color: _OptionColors.error),
                      ),
                  ],
                ),
                key: ValueKey('variant-group-title-${group.name}'),
                style: InterTypography.text(
                  color: HomeAppColors.navy,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                showError
                    ? 'Choose one to continue'
                    : showLimit
                    ? 'You can choose up to ${group.maxSelect}'
                    : group.isAddon && group.maxSelect != null
                    ? 'Choose up to ${group.maxSelect}'
                    : group.isMultiple
                    ? 'Choose any'
                    : 'Select one',
                key: ValueKey('variant-group-hint-${group.name}'),
                style: InterTypography.text(
                  color: showError
                      ? _OptionColors.error
                      : showLimit
                      ? HomeAppColors.navy
                      : HomeAppColors.ink,
                  fontSize: 12,
                  fontWeight: showError ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
              SizedBox(height: style == OptionGroupStyle.list ? 4 : 10),
              body,
              if (lowStock != null) ...[
                const SizedBox(height: 8),
                Container(
                  key: ValueKey('variant-group-low-stock-${group.name}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _OptionColors.lowStockFill,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    lowStock,
                    style: InterTypography.text(
                      color: _OptionColors.lowStockText,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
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

  /// "Only 2 left" / "Last one" for the lowest-stock selected option.
  static String? _lowStockNote(Iterable<ProductCustomizationOption> chosen) {
    final tracked = chosen.where((option) => option.isLowStock).toList()
      ..sort((a, b) => a.stock!.compareTo(b.stock!));
    return tracked.isEmpty ? null : tracked.first.lowStockLabel;
  }
}

/// LIST row: name on the left (wraps, never cut), price + radio/checkbox on
/// the right. Optional 40px option image before the name.
class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.group,
    required this.option,
    required this.selected,
    required this.basePrice,
    required this.onTap,
    this.reserveImage = false,
  });

  final ProductCustomizationGroup group;
  final ProductCustomizationOption option;
  final bool selected;
  final double basePrice;
  final bool reserveImage;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final soldOut = option.isSoldOut;
    final multiple = group.isMultiple;
    // Single: the full price for that choice. Multiple: the add-on amount.
    final label = option.priceLabelFor(group, basePrice);
    final price = label.isEmpty ? null : label;
    final name = soldOut ? '${option.name} (Sold out)' : option.name;
    // Add-ons are not stock-tracked; single-select rows show remaining stock.
    final stockText = (!multiple && option.isTracked && !soldOut)
        ? (option.isLowStock ? option.lowStockLabel : '${option.stock} left')
        : null;
    return Opacity(
      opacity: soldOut ? .5 : 1,
      child: Semantics(
        container: true,
        checked: selected,
        inMutuallyExclusiveGroup: !multiple,
        enabled: !soldOut,
        label: [name, ?price, ?stockText].join(', '),
        excludeSemantics: true,
        onTap: soldOut ? null : onTap,
        child: InkWell(
          key: ValueKey('variant-${group.name}-${option.name}'),
          onTap: soldOut ? null : onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 50),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  if (option.imageUrl.isNotEmpty || reserveImage) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox.square(
                        dimension: 40,
                        child: option.imageUrl.isNotEmpty
                            ? ProductImage(
                                imageUrl: option.imageUrl,
                                fallbackSize: 16,
                                backgroundColor: HomeAppColors.bundleLight,
                              )
                            : const ColoredBox(
                                color: Color(0xFFEEF0F8),
                                child: Icon(
                                  Icons.image_outlined,
                                  size: 18,
                                  color: Color(0xFF1A1851),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: InterTypography.text(
                            color: HomeAppColors.ink,
                            fontSize: 14,
                            height: 1.35,
                          ),
                        ),
                        if (stockText != null)
                          Text(
                            stockText,
                            style: InterTypography.text(
                              color: option.isLowStock
                                  ? const Color(0xFF854F0B)
                                  : HomeAppColors.ink,
                              fontSize: 12,
                              fontWeight: option.isLowStock
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              height: 1.35,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (price != null) ...[
                    Text(
                      price,
                      key: ValueKey(
                        'variant-price-${group.name}-${option.name}',
                      ),
                      style: InterTypography.text(
                        color: HomeAppColors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  multiple
                      ? _CheckMark(checked: selected)
                      : _RadioMark(selected: selected),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 22px radio: navy ring; selected adds a navy dot.
class _RadioMark extends StatelessWidget {
  const _RadioMark({required this.selected});
  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: HomeAppColors.navy, width: selected ? 2 : 1.5),
    ),
    alignment: Alignment.center,
    child: selected
        ? Container(
            width: 10,
            height: 10,
            decoration: const BoxDecoration(
              color: HomeAppColors.navy,
              shape: BoxShape.circle,
            ),
          )
        : null,
  );
}

/// 22px checkbox, 6px corners: checked = navy fill with a white check.
class _CheckMark extends StatelessWidget {
  const _CheckMark({required this.checked});
  final bool checked;

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    decoration: BoxDecoration(
      color: checked ? HomeAppColors.navy : HomeAppColors.white,
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: HomeAppColors.navy, width: 1.5),
    ),
    child: checked
        ? const Icon(LucideIcons.check, size: 15, color: HomeAppColors.white)
        : null,
  );
}

/// SIZE box: 40px tall (in a 48px tap row), min 52 wide, 10px corners.
/// Selected = navy fill, white text, no check. Sold out = struck through.
class _SizeBox extends StatelessWidget {
  const _SizeBox({
    required this.group,
    required this.option,
    required this.selected,
    required this.onTap,
    required this.basePrice,
  });

  final ProductCustomizationGroup group;
  final ProductCustomizationOption option;
  final bool selected;
  final VoidCallback onTap;
  final double basePrice;

  @override
  Widget build(BuildContext context) {
    final soldOut = option.isSoldOut;
    return Opacity(
      opacity: soldOut ? .5 : 1,
      child: Semantics(
        button: true,
        selected: selected,
        enabled: !soldOut,
        label: soldOut ? '${option.name}, sold out' : option.name,
        excludeSemantics: true,
        onTap: soldOut ? null : onTap,
        child: GestureDetector(
          key: ValueKey('variant-${group.name}-${option.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: soldOut ? null : onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 48,
                child: Center(
                  widthFactor: 1,
                  child: AnimatedContainer(
                    key: ValueKey('variant-box-${group.name}-${option.name}'),
                    duration: const Duration(milliseconds: 150),
                    height: 40,
                    constraints: const BoxConstraints(minWidth: 52),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected
                          ? HomeAppColors.navy
                          : HomeAppColors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected
                            ? HomeAppColors.navy
                            : _OptionColors.border,
                      ),
                    ),
                    child: Text(
                      option.name,
                      style:
                          InterTypography.text(
                            color: selected
                                ? HomeAppColors.white
                                : HomeAppColors.ink,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ).copyWith(
                            decoration: soldOut
                                ? TextDecoration.lineThrough
                                : null,
                            decorationColor: HomeAppColors.ink,
                          ),
                    ),
                  ),
                ),
              ),
              if (option.priceLabelFor(group, basePrice).isNotEmpty)
                Text(
                  option.priceLabelFor(group, basePrice),
                  style: InterTypography.text(
                    color: HomeAppColors.ink,
                    fontSize: 11,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// COLOR circle: 34px swatch, 1px #E2E8F0 border, in a 48px tap target
/// (14px between swatches). Selected = 2px navy ring with a 3px gap.
/// Sold out = diagonal line.
class _ColorCircle extends StatelessWidget {
  const _ColorCircle({
    required this.group,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final ProductCustomizationGroup group;
  final ProductCustomizationOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final soldOut = option.isSoldOut;
    final color = option.color!;
    final lineColor = color.computeLuminance() > .4
        ? HomeAppColors.ink
        : HomeAppColors.white;
    return Opacity(
      opacity: soldOut ? .5 : 1,
      child: Tooltip(
        message: option.name,
        child: Semantics(
          button: true,
          selected: selected,
          enabled: !soldOut,
          label: '${group.name}: ${option.name}${soldOut ? ', sold out' : ''}',
          excludeSemantics: true,
          onTap: soldOut ? null : onTap,
          child: GestureDetector(
            key: ValueKey('variant-${group.name}-${option.name}'),
            behavior: HitTestBehavior.opaque,
            onTap: soldOut ? null : onTap,
            child: SizedBox.square(
              dimension: 48,
              child: Center(
                child: Container(
                  key: ValueKey('variant-ring-${group.name}-${option.name}'),
                  width: 44,
                  height: 44,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? HomeAppColors.navy : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Container(
                    key: ValueKey('color-swatch-${group.name}-${option.name}'),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color,
                      border: Border.all(color: _OptionColors.border),
                    ),
                    child: soldOut
                        ? CustomPaint(painter: _DiagonalLine(lineColor))
                        : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DiagonalLine extends CustomPainter {
  const _DiagonalLine(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = size.width * .15;
    canvas.drawLine(
      Offset(inset, size.height - inset),
      Offset(size.width - inset, inset),
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_DiagonalLine oldDelegate) => oldDelegate.color != color;
}
