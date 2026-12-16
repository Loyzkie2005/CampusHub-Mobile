import 'package:flutter/material.dart';

import '../../models/product_customization.dart';
import '../../models/product_item.dart';
import '../../theme/app_typography.dart';
import '../home/home_preview_cards.dart' show HomeAppColors;
import '../order_summary_widgets.dart' show formatCustomizationLines;
import 'product_option_groups.dart';

/// Keep choices local until the buyer confirms. Swiping down returns null.
Future<BuySelection?> showProductOptionSheet(
  BuildContext context,
  ProductItem product, {
  int quantity = 1,
  bool updatingCart = false,
}) => showModalBottomSheet<BuySelection>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
  ),
  builder: (_) => _OptionSheet(product, quantity, updatingCart),
);

class _OptionSheet extends StatefulWidget {
  const _OptionSheet(this.product, this.quantity, this.updatingCart);

  final ProductItem product;
  final int quantity;
  final bool updatingCart;

  @override
  State<_OptionSheet> createState() => _OptionSheetState();
}

class _OptionSheetState extends State<_OptionSheet> {
  final _selected = <String, Set<String>>{};
  final _keys = <String, GlobalKey>{};
  String? _limitGroup;

  void _toggle(ProductCustomizationGroup group, String name) {
    setState(() {
      _limitGroup = null;
      final picks = _selected.putIfAbsent(group.name, () => {});
      if (picks.remove(name)) return;
      if (!group.isMultiple) picks.clear();
      if (group.maxSelect != null && picks.length >= group.maxSelect!) {
        _limitGroup = group.name;
        return;
      }
      picks.add(name);
    });
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final groups = product.customization.groups;
    final complete = groups.every(
      (g) => !g.required || (_selected[g.name]?.isNotEmpty ?? false),
    );
    final picks = [
      for (final group in groups)
        for (final option in group.options)
          if (_selected[group.name]?.contains(option.name) ?? false)
            SelectedCustomization(
              group: group.name,
              option: option.name,
              extraPrice: option.extraPrice,
            ),
    ];
    final addons = {
      for (final g in groups)
        if (g.isAddon) g.name,
    };
    final limit = maxQuantityForSelections(
      product.customization,
      picks,
      product.stock,
    );
    final quantity = limit == null || widget.quantity <= limit
        ? widget.quantity
        : limit;
    final selection = BuySelection(
      quantity: quantity,
      selections: picks,
      addonGroups: addons,
      summary: formatCustomizationLines(picks, addonGroups: addons).join(' · '),
      unitPrice: picks.fold(
        product.optionBasePrice,
        (sum, row) => sum + row.extraPrice,
      ),
      maxQuantity: limit,
    );
    final action = widget.updatingCart ? 'Update cart' : 'Add to cart';
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.text(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: HomeAppColors.navy,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close, color: HomeAppColors.navy),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: ProductOptionGroups(
                  groups: groups,
                  selected: _selected,
                  basePrice: product.optionBasePrice,
                  onSelected: _toggle,
                  groupKeys: _keys,
                  limitGroup: _limitGroup,
                ),
              ),
            ),
            if (complete && quantity < widget.quantity)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Text(
                  'Only $quantity available. Your quantity will change to $quantity.',
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: FilledButton(
                key: const ValueKey('confirm-cart-options'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: HomeAppColors.navy,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: complete && quantity > 0
                    ? () => Navigator.pop(context, selection)
                    : null,
                child: Text(
                  complete
                      ? '$action · ${ProductItem.formatPeso(selection.totalPrice)}'
                      : action,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
