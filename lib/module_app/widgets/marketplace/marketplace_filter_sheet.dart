import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_typography.dart';
import '../home/home_preview_cards.dart' show HomeAppColors;
import 'marketplace_filter_state.dart';
import 'marketplace_pill.dart';
import 'package:get/get.dart' show GetBuilder;
import '../../controllers/screen_controller.dart';

part '../../controllers/screens/marketplace_filter_sheet_controllers.dart';

/// Opens the Marketplace filter sheet. Resolves to the applied state, or
/// `null` when the sheet is dismissed without tapping Apply Filters.
Future<MarketplaceFilterState?> showMarketplaceFilterSheet(
  BuildContext context, {
  required MarketplaceFilterState initial,
  required List<String> categories,
}) {
  return showModalBottomSheet<MarketplaceFilterState>(
    context: context,
    backgroundColor: HomeAppColors.white,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) =>
        MarketplaceFilterSheet(initial: initial, categories: categories),
  );
}

/// Height-to-content filter sheet. Edits a local draft; nothing reaches the
/// Marketplace until Apply Filters pops the draft.
class MarketplaceFilterSheet extends StatefulWidget {
  const MarketplaceFilterSheet({
    super.key,
    required this.initial,
    required this.categories,
  });

  final MarketplaceFilterState initial;

  /// Category names including the leading "All" entry.
  final List<String> categories;

  @override
  State<MarketplaceFilterSheet> createState() => _MarketplaceFilterSheetState();
}

class _MarketplaceFilterSheetState extends State<MarketplaceFilterSheet> {
  late final MarketplaceFilterSheetController _screen =
      MarketplaceFilterSheetController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<MarketplaceFilterSheetController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );

  late final _minController = TextEditingController(
    text: _formatPrice(widget.initial.minPrice),
  );
  late final _maxController = TextEditingController(
    text: _formatPrice(widget.initial.maxPrice),
  );

  static const _ink = HomeAppColors.ink;
  static const _navy = HomeAppColors.navy;
  static const _border = HomeAppColors.border;

  /// Side padding for the header, body and Apply Filters.
  static const _side = 18.0;

  /// Space between chips in the Category and Sort by sections.
  static const _chipGap = 10.0;

  @override
  void dispose() {
    _screen.onDelete();
    _minController.dispose();
    _maxController.dispose();
    super.dispose();
  }

  static String _formatPrice(double? value) {
    if (value == null) return '';
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toString();
  }

  static double? _parsePrice(String text) => double.tryParse(text.trim());

  void _reset() {
    _minController.clear();
    _maxController.clear();
    _screen.change(() => _screen._draft = MarketplaceFilterState.defaults);
  }

  void _apply() {
    var low = _screen._draft.minPrice;
    var high = _screen._draft.maxPrice;
    if (low != null && high != null && low > high) {
      (low, high) = (high, low);
    }
    Navigator.of(
      context,
    ).pop(_screen._draft.copyWith(minPrice: () => low, maxPrice: () => high));
  }

  Widget _buildView(BuildContext context) {
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);
    // Keep Material defaults (focus rings, ripples, switches) on brand navy.
    final sheetTheme = theme.copyWith(
      colorScheme: theme.colorScheme.copyWith(
        primary: _navy,
        onPrimary: HomeAppColors.white,
        secondaryContainer: _navy,
        onSecondaryContainer: HomeAppColors.white,
        surfaceTint: Colors.transparent,
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: _navy,
        selectionHandleColor: _navy,
      ),
    );
    // The sheet is as tall as its content. When that content would pass 90%
    // of the screen (small phones such as 360x640, keyboard open, large text)
    // only the body scrolls; the header and Apply Filters always stay visible.
    final maxSheetHeight = media.size.height * .9;

    return Theme(
      data: sheetTheme,
      child: Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxSheetHeight),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _DragHandle(),
              _buildHeader(),
              Flexible(
                child: SingleChildScrollView(
                  key: const ValueKey('marketplace-filter-body'),
                  padding: const EdgeInsets.fromLTRB(_side, 0, _side, 4),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _sectionLabel('Category'),
                      Wrap(
                        spacing: _chipGap,
                        runSpacing: _chipGap,
                        children: [
                          for (final category in widget.categories)
                            _FilterChip(
                              label: category,
                              selected: category.toLowerCase() == 'all'
                                  ? _screen._draft.isAllCategories
                                  : _screen._draft.categories.contains(
                                      category,
                                    ),
                              onTap: () => _screen.change(
                                () => _screen._draft = _screen._draft
                                    .toggleCategory(category),
                              ),
                            ),
                        ],
                      ),
                      _sectionLabel('Sort by'),
                      Wrap(
                        spacing: _chipGap,
                        runSpacing: _chipGap,
                        children: [
                          for (final sort in MarketplaceSort.values)
                            _FilterChip(
                              label: sort.label,
                              selected: _screen._draft.sort == sort,
                              onTap: () => _screen.change(
                                () => _screen._draft = _screen._draft.copyWith(
                                  sort: sort,
                                ),
                              ),
                            ),
                        ],
                      ),
                      _sectionLabel('Price range'),
                      Row(
                        children: [
                          Expanded(
                            child: _priceField(
                              key: const ValueKey(
                                'marketplace-filter-min-price',
                              ),
                              controller: _minController,
                              hint: 'Min',
                              onChanged: (text) => _screen.change(
                                () => _screen._draft = _screen._draft.copyWith(
                                  minPrice: () => _parsePrice(text),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              '–',
                              style: InterTypography.text(
                                color: _ink,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          Expanded(
                            child: _priceField(
                              key: const ValueKey(
                                'marketplace-filter-max-price',
                              ),
                              controller: _maxController,
                              hint: 'Max',
                              onChanged: (text) => _screen.change(
                                () => _screen._draft = _screen._draft.copyWith(
                                  maxPrice: () => _parsePrice(text),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _switchRow(
                        key: const ValueKey('marketplace-filter-in-stock'),
                        label: 'In stock only',
                        value: _screen._draft.inStockOnly,
                        onChanged: (value) => _screen.change(
                          () => _screen._draft = _screen._draft.copyWith(
                            inStockOnly: value,
                          ),
                        ),
                      ),
                      const Divider(height: 1, thickness: 1, color: _border),
                      _switchRow(
                        key: const ValueKey('marketplace-filter-hide-own'),
                        label: 'Hide my products',
                        value: _screen._draft.hideOwnProducts,
                        onChanged: (value) => _screen.change(
                          () => _screen._draft = _screen._draft.copyWith(
                            hideOwnProducts: value,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _buildActions(media.padding.bottom),
            ],
          ),
        ),
      ),
    );
  }

  /// "Filters" on the left; Reset on the right only while the draft differs
  /// from the defaults. No close button: drag down, outside tap and Android
  /// back close the sheet (showModalBottomSheet defaults). The fixed 48px
  /// height keeps the body from jumping when Reset appears.
  Widget _buildHeader() => Padding(
    padding: const EdgeInsets.fromLTRB(_side, 0, _side - 10, 0),
    child: SizedBox(
      height: 48,
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Filters',
              style: InterTypography.text(
                color: _navy,
                fontSize: 19,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (!_screen._draft.isDefault)
            TextButton(
              key: const ValueKey('marketplace-filter-reset'),
              // Restores defaults; the sheet stays open until Apply Filters.
              onPressed: _reset,
              style: TextButton.styleFrom(
                foregroundColor: _navy,
                // styleFrom uses this at 10% opacity for the pressed ripple.
                overlayColor: _navy,
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                textStyle: InterTypography.text(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('Reset'),
            ),
        ],
      ),
    ),
  );

  /// Bottom bar: only Apply Filters, pinned below the scrolling body.
  Widget _buildActions(double bottomInset) => Padding(
    padding: EdgeInsets.fromLTRB(_side, 8, _side, 12 + bottomInset),
    child: FilledButton(
      key: const ValueKey('marketplace-filter-apply'),
      onPressed: _apply,
      style: FilledButton.styleFrom(
        backgroundColor: _navy,
        foregroundColor: HomeAppColors.white,
        minimumSize: const Size.fromHeight(52),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: InterTypography.text(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
      child: const Text('Apply Filters'),
    ),
  );

  /// Plain navy section label: 20px above, 10px below, no bar or icon.
  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Text(
      text,
      style: InterTypography.text(
        color: _navy,
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
    ),
  );

  Widget _priceField({
    required Key key,
    required TextEditingController controller,
    required String hint,
    required ValueChanged<String> onChanged,
  }) {
    OutlineInputBorder outline(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: width),
    );
    // 48px tall: 14px text with the input centered vertically.
    return SizedBox(
      height: 48,
      child: TextField(
        key: key,
        controller: controller,
        onChanged: onChanged,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
        ],
        textInputAction: TextInputAction.done,
        style: InterTypography.text(
          color: _ink,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          isDense: true,
          hintText: hint,
          hintStyle: InterTypography.text(color: _ink, fontSize: 14),
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 12, right: 4),
            child: Text(
              '₱',
              style: InterTypography.text(
                color: _navy,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          prefixIconConstraints: const BoxConstraints(),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 14,
          ),
          filled: true,
          fillColor: HomeAppColors.white,
          // Navy once the field holds a value; neutral when empty.
          enabledBorder: outline(controller.text.isEmpty ? _border : _navy, 1),
          focusedBorder: outline(_navy, 1.4),
        ),
        textAlignVertical: TextAlignVertical.center,
      ),
    );
  }

  Widget _switchRow({
    required Key key,
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) => MergeSemantics(
    child: InkWell(
      onTap: () => onChanged(!value),
      splashColor: MarketplacePill.splashFor(selected: false),
      highlightColor: MarketplacePill.highlightFor(selected: false),
      child: SizedBox(
        height: 52,
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: InterTypography.text(
                  color: _ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Switch(
              key: key,
              value: value,
              onChanged: onChanged,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              activeThumbColor: MarketplacePill.gold,
              activeTrackColor: _navy,
              inactiveThumbColor: HomeAppColors.white,
              inactiveTrackColor: _border,
              trackOutlineColor: const WidgetStatePropertyAll(
                Colors.transparent,
              ),
              overlayColor: WidgetStatePropertyAll(
                MarketplacePill.splashFor(selected: false),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DragHandle extends StatelessWidget {
  const _DragHandle();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      width: 36,
      height: 4,
      decoration: BoxDecoration(
        color: HomeAppColors.border,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}

/// Sheet chip (category and sort): the shared [MarketplacePill] at 40px with
/// 14px text and a 15px gold check when selected. The row chips above the
/// grid keep the pill defaults (38px, 12px text).
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MarketplacePill(
    label: label,
    selected: selected,
    onTap: onTap,
    showCheckWhenSelected: true,
    height: 40,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    fontSize: 14,
    checkSize: 15,
  );
}

/// "Filter" pill pinned at the end of the Marketplace chip row. Shares
/// [MarketplacePill] with the category chips: white with a #E2E8F0 border and
/// navy icon/text by default; navy fill, white text and gold icon when any
/// filter differs from the defaults. No count badge.
class MarketplaceFilterButton extends StatelessWidget {
  const MarketplaceFilterButton({
    super.key,
    required this.active,
    required this.onPressed,
  });

  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Filters',
    child: MarketplacePill(
      icon: Icons.tune_rounded,
      label: 'Filter',
      selected: active,
      unselectedLabelColor: HomeAppColors.navy,
      onTap: onPressed,
      semanticLabel: active ? 'Filters, active' : 'Filters',
    ),
  );
}
