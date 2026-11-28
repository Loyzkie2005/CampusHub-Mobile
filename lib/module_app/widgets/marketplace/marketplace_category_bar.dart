import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../home/home_preview_cards.dart' show HomeAppColors;
import 'marketplace_filter_sheet.dart' show MarketplaceFilterButton;
import 'marketplace_pill.dart';
import 'package:get/get.dart' show GetBuilder;
import '../../controllers/screen_controller.dart';

part '../../controllers/screens/marketplace_category_bar_controllers.dart';

/// Marketplace category chip row with the Filter button pinned on the right.
///
/// - The chips scroll horizontally and fade out (24px) at the right edge,
///   and at the left edge once scrolled, instead of being sliced.
/// - The alpha-mask fade reveals the row's solid white background.
/// - When [selected] changes, the first selected chip scrolls into view.
class MarketplaceCategoryBar extends StatefulWidget {
  const MarketplaceCategoryBar({
    super.key,
    required this.categories,
    required this.selected,
    required this.iconFor,
    required this.onSelected,
    required this.filterActive,
    required this.onFilter,
  });

  /// Category names including the leading "All".
  final List<String> categories;

  /// Lower-case selected category names; empty means "All".
  final Set<String> selected;
  final IconData Function(String category) iconFor;
  final ValueChanged<String> onSelected;
  final bool filterActive;
  final VoidCallback onFilter;

  @override
  State<MarketplaceCategoryBar> createState() => _MarketplaceCategoryBarState();
}

class _MarketplaceCategoryBarState extends State<MarketplaceCategoryBar> {
  late final MarketplaceCategoryBarController _screen =
      MarketplaceCategoryBarController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<MarketplaceCategoryBarController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );

  final _controller = ScrollController();
  final _chipKeys = <String, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    // Home -> Marketplace preselect: jump straight to the chip.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _revealSelected(animate: false),
    );
  }

  @override
  void didUpdateWidget(covariant MarketplaceCategoryBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!setEquals(oldWidget.selected, widget.selected)) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _revealSelected(animate: true),
      );
    }
  }

  @override
  void dispose() {
    _screen.onDelete();
    _controller
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    final show = _controller.hasClients && _controller.offset > 0;
    if (show != _screen._showStartFade) {
      _screen.change(() => _screen._showStartFade = show);
    }
  }

  bool _isSelected(String category) => category.toLowerCase() == 'all'
      ? widget.selected.isEmpty
      : widget.selected.contains(category.toLowerCase());

  /// Centers the first selected chip within this row only. This is the same
  /// reveal step Scrollable.ensureVisible performs, limited to the chip row so
  /// the vertical Marketplace page never jumps.
  void _revealSelected({required bool animate}) {
    if (!mounted || !_controller.hasClients) return;
    String? target;
    for (final category in widget.categories) {
      if (_isSelected(category)) {
        target = category;
        break;
      }
    }
    final chip = target == null
        ? null
        : _chipKeys[target]?.currentContext?.findRenderObject();
    if (chip == null || !chip.attached) return;
    final viewport = RenderAbstractViewport.maybeOf(chip);
    if (viewport == null) return;
    final position = _controller.position;
    final offset = viewport
        .getOffsetToReveal(chip, 0.5)
        .offset
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((offset - position.pixels).abs() < 1) return;
    if (animate) {
      _controller.animateTo(
        offset,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    } else {
      _controller.jumpTo(offset);
    }
  }

  Widget _buildView(BuildContext context) {
    final categories = widget.categories;
    _chipKeys.removeWhere((name, _) => !categories.contains(name));
    return ColoredBox(
      color: HomeAppColors.white,
      child: Row(
        // Top-aligned: the chip strip reserves 3px below the 38px pills so their
        // soft shadow is not clipped; the Filter button stays level with them.
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SizedBox(
              height: MarketplacePill.defaultHeight + 3,
              child: MarketplaceEdgeFade(
                showStart: _screen._showStartFade,
                // All 11 chips are built (not lazily) so any chip can be
                // revealed, even one that starts far off-screen.
                child: SingleChildScrollView(
                  key: const ValueKey('marketplace-category-scroll'),
                  controller: _controller,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.only(right: 8, bottom: 3),
                  child: Row(
                    children: [
                      for (var i = 0; i < categories.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        MarketplacePill(
                          key: _chipKeys.putIfAbsent(
                            categories[i],
                            GlobalKey.new,
                          ),
                          icon: widget.iconFor(categories[i]),
                          label: categories[i],
                          selected: _isSelected(categories[i]),
                          onTap: () => widget.onSelected(categories[i]),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          MarketplaceFilterButton(
            key: const ValueKey('marketplace-category-filter'),
            active: widget.filterActive,
            onPressed: widget.onFilter,
          ),
        ],
      ),
    );
  }
}

/// Fades its child to transparent over [extent] px at the right edge, and at
/// the left edge when [showStart] is true. Uses BlendMode.dstIn (an alpha
/// mask), so the fade reveals the real background rather than painting a
/// color that could mismatch it.
class MarketplaceEdgeFade extends StatelessWidget {
  const MarketplaceEdgeFade({
    super.key,
    required this.showStart,
    required this.child,
    this.extent = 24,
  });

  final bool showStart;
  final double extent;
  final Widget child;

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (rect) {
      final stop = rect.width <= 0
          ? 0.0
          : (extent / rect.width).clamp(0.0, 0.5);
      return LinearGradient(
        colors: [
          showStart ? const Color(0x00000000) : const Color(0xFF000000),
          const Color(0xFF000000),
          const Color(0xFF000000),
          const Color(0x00000000),
        ],
        stops: [0, stop, 1 - stop, 1],
      ).createShader(rect);
    },
    child: child,
  );
}
