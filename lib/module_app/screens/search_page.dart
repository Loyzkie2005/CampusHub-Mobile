import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart' show GetBuilder;
import 'package:lucide_icons/lucide_icons.dart';

import '../controllers/screen_controller.dart';
import '../models/facility_item.dart';
import '../models/product_item.dart';
import '../models/service_item.dart';
import '../services/facility_service.dart';
import '../services/order_service.dart';
import '../services/product_service.dart';
import '../services/search_history_service.dart';
import '../services/service_catalog.dart';
import '../theme/app_typography.dart';
import '../theme/marketplace_colors.dart';
import '../widgets/home/home_preview_cards.dart';
import '../widgets/product_image.dart';
import 'facility_details_screen.dart';
import 'service_details_screen.dart';

part '../controllers/screens/search_page_controllers.dart';

typedef _SearchIdleData = ({
  List<ProductItem> products,
  List<FacilityItem> facilities,
  List<ServiceItem> services,
  List<ProductItem> recommendations,
  List<Map<String, dynamic>> orders,
});

abstract final class _SearchStyle {
  static const navy = Color(0xFF1A1851);
  static const ink = Color(0xFF17172A);
  static const border = Color(0xFFE2E8F0);
  static const tile = Color(0xFFEEF0F8);
  static const trendingRed = Color(0xFFB42318);
}

/// Searches the same public catalogs as Home; never writes search/sample records.
class SearchPage extends StatefulWidget {
  const SearchPage({
    super.key,
    this.loadProducts = ProductService.fetchApproved,
    this.loadFacilities = FacilityService.fetchFacilities,
    this.loadRecommendations = ProductService.fetchSearchRecommendations,
    this.loadOrders = OrderService.fetchCompletedOrders,
    this.catalog = const ServiceCatalog(),
    this.initialProducts,
    this.initialFacilities,
    this.initialServices,
  });

  final Future<List<ProductItem>> Function() loadProducts;
  final Future<FacilityServiceResult> Function() loadFacilities;
  final Future<List<ProductItem>> Function() loadRecommendations;
  final Future<List<Map<String, dynamic>>> Function() loadOrders;
  final ServiceCatalog catalog;
  final Future<List<ProductItem>>? initialProducts;
  final Future<List<FacilityItem>>? initialFacilities;
  final Future<List<ServiceItem>>? initialServices;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late final SearchPageController _screen = SearchPageController(() => widget);

  @override
  Widget build(BuildContext context) => GetBuilder<SearchPageController>(
    init: _screen,
    global: false,
    autoRemove: false,
    builder: (_) => _buildView(context),
  );

  final _query = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;

  Future<T> _observe<T>(Future<T> future) {
    // A section can be hidden while another catalog is still loading.
    future.ignore();
    return future;
  }

  Future<List<FacilityItem>> _readFacilities() async {
    final result = await widget.loadFacilities();
    if (!result.success) throw StateError('Facility catalog unavailable');
    return result.facilities.map(FacilityItem.fromJson).toList();
  }

  Future<_SearchIdleData> _buildIdleCatalog() async {
    final products = await _screen._products;
    final facilitiesFuture = _screen._facilities.catchError(
      (_) => <FacilityItem>[],
    );
    final servicesFuture = _screen._services.catchError((_) => <ServiceItem>[]);
    final recommendationsFuture = _screen._recommendations.catchError(
      (_) => <ProductItem>[],
    );
    final ordersFuture = _screen._orders.catchError(
      (_) => <Map<String, dynamic>>[],
    );
    final facilities = await facilitiesFuture;
    final services = await servicesFuture;
    final recommendations = await recommendationsFuture;
    final orders = await ordersFuture;
    return (
      products: products,
      facilities: facilities,
      services: services,
      recommendations: recommendations,
      orders: orders,
    );
  }

  void _reloadProducts() {
    _screen.change(() {
      _screen._products = _observe(widget.loadProducts());
      _screen._idleCatalog = _observe(_buildIdleCatalog());
    });
  }

  @override
  void initState() {
    super.initState();
    _screen._products = _observe(
      widget.initialProducts ?? widget.loadProducts(),
    );
    _screen._facilities = _observe(
      widget.initialFacilities ?? _readFacilities(),
    );
    _screen._services = _observe(
      widget.initialServices ?? widget.catalog.fetchServices(),
    );
    _screen._recommendations = _observe(
      widget.loadRecommendations().catchError((_) => <ProductItem>[]),
    );
    _screen._orders = _observe(
      widget.loadOrders().catchError((_) => <Map<String, dynamic>>[]),
    );
    _screen._idleCatalog = _observe(_buildIdleCatalog());
    unawaited(_loadHistory());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _screen.onDelete();
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final h = await SearchHistoryService.instance.searches();
    final v = await SearchHistoryService.instance.viewed();
    if (!mounted) return;
    _screen.change(() {
      _screen._history = h;
      _screen._viewedIds = v;
    });
  }

  void _onTyping(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      if (_screen._live.isNotEmpty) {
        _screen.change(() => _screen._live = '');
      }
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 200), () {
      if (mounted) _screen.change(() => _screen._live = trimmed);
    });
  }

  void _searchTerm(String term) {
    _query.text = term;
    _query.selection = TextSelection.collapsed(offset: term.length);
    _submit();
  }

  void _useSuggestion(String term) {
    _debounce?.cancel();
    _query.text = term;
    _query.selection = TextSelection.collapsed(offset: term.length);
    _screen.change(() {
      _screen._submitted = false;
      _screen._live = term.trim();
    });
    _focus.requestFocus();
  }

  Future<void> _openProduct(ProductItem row) async {
    await openMarketplaceProduct(context, row);
    if (mounted) await _loadHistory();
  }

  bool _matches(String value) =>
      value.toLowerCase().contains(_query.text.trim().toLowerCase());

  bool _matchesQuery(String value, String q) =>
      value.toLowerCase().contains(q.trim().toLowerCase());

  void _clearSearch() {
    _debounce?.cancel();
    _screen.change(() {
      _query.clear();
      _screen._submitted = false;
      _screen._live = '';
    });
    _focus.requestFocus();
  }

  void _submit() {
    if (_query.text.trim().isEmpty) return;
    _debounce?.cancel();
    _focus.unfocus();
    _screen.change(() {
      _screen._submitted = true;
      _screen._live = _query.text.trim();
    });
    unawaited(
      SearchHistoryService.instance
          .addSearch(_query.text)
          .then((_) => _loadHistory()),
    );
  }

  static const int _minTrendingCount = 2;

  /// Ranks real sold products, aggregated category sales, booked facilities,
  /// and active booked services meeting [_minTrendingCount], independent of user search history.
  List<String> _trending(
    List<ProductItem> rows,
    List<FacilityItem> facilities,
    List<ServiceItem> services,
  ) {
    final categoryTotals = <String, ({String label, int count})>{};
    void addCategory(String rawLabel, int count) {
      if (count <= 0) return;
      final label = rawLabel.trim();
      if (label.isEmpty) return;
      final key = label.toLowerCase();
      final current = categoryTotals[key];
      categoryTotals[key] = (
        label: current?.label ?? label,
        count: (current?.count ?? 0) + count,
      );
    }

    final scored = <({String term, int count})>[];
    for (final p in rows) {
      if (p.soldCount <= 0) continue;
      if (p.soldCount >= _minTrendingCount) {
        scored.add((term: p.name.trim(), count: p.soldCount));
      }
      addCategory(p.category, p.soldCount);
    }
    for (final f in facilities) {
      if (f.bookingCount <= 0) continue;
      if (f.bookingCount >= _minTrendingCount) {
        scored.add((term: f.name.trim(), count: f.bookingCount));
      }
      addCategory(f.facilityTypeLabel, f.bookingCount);
    }
    for (final s in services) {
      if (!s.active || s.bookingCount <= 0) continue;
      if (s.bookingCount >= _minTrendingCount) {
        scored.add((term: s.name.trim(), count: s.bookingCount));
      }
      addCategory(s.category, s.bookingCount);
    }
    for (final entry in categoryTotals.values) {
      if (entry.count >= _minTrendingCount) {
        scored.add((term: entry.label, count: entry.count));
      }
    }

    scored.sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      return byCount != 0
          ? byCount
          : a.term.toLowerCase().compareTo(b.term.toLowerCase());
    });

    final seen = <String>{};
    final terms = <String>[];
    for (final row in scored) {
      final label = row.term.trim();
      final key = label.toLowerCase();
      if (label.isEmpty || !seen.add(key)) continue;
      terms.add(label);
      if (terms.length == 8) break;
    }
    return terms;
  }

  List<String> _matchingHistorySuggestions(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final prefixes = <String>[];
    final partials = <String>[];
    for (final term in _screen._history) {
      final clean = term.trim();
      final lower = clean.toLowerCase();
      if (lower.isEmpty || !lower.contains(q)) continue;
      if (lower.startsWith(q)) {
        prefixes.add(clean);
      } else {
        partials.add(clean);
      }
    }
    return [...prefixes, ...partials].take(3).toList(growable: false);
  }

  Set<int> _completedOrderProductIds(List<Map<String, dynamic>> orders) {
    final ids = <int>{};
    for (final row in orders) {
      final status = '${row['status'] ?? ''}'.trim().toLowerCase();
      if (status != 'completed') continue;
      final pid = int.tryParse('${row['product_id'] ?? ''}');
      if (pid != null && pid > 0) ids.add(pid);
    }
    return ids;
  }

  bool _isAvailableProduct(ProductItem p) =>
      p.inventoryStatus != 'out_of_stock' &&
      p.inventoryStatus != 'expired' &&
      (p.stock == null || p.stock! > 0);

  /// Derives ordered lowercase category preferences from completed purchases,
  /// authorized recommendations, and recent searches matching catalog items.
  List<String> _preferredCategories(
    List<ProductItem> catalog,
    List<ProductItem> recs,
    List<Map<String, dynamic>> orders,
  ) {
    final byId = {
      for (final p in catalog)
        if (p.id != null) p.id!: p,
    };
    final categories = <String>[];
    void addCat(String raw) {
      final clean = raw.trim().toLowerCase();
      if (clean.isNotEmpty && !categories.contains(clean)) {
        categories.add(clean);
      }
    }

    for (final row in orders) {
      final status = '${row['status'] ?? ''}'.trim().toLowerCase();
      if (status != 'completed') continue;
      final pid = int.tryParse('${row['product_id'] ?? ''}');
      final fromOrder = '${row['category'] ?? ''}'.trim();
      if (fromOrder.isNotEmpty) {
        addCat(fromOrder);
      } else if (pid != null && byId[pid] != null) {
        addCat(byId[pid]!.category);
      }
    }

    for (final rec in recs) {
      final authorized = rec.id != null ? byId[rec.id!] : null;
      if (authorized == null || !_isAvailableProduct(authorized)) continue;
      addCat(authorized.category);
    }

    for (final rawTerm in _screen._history) {
      final term = rawTerm.trim().toLowerCase();
      if (term.length < 2) continue;
      for (final p in catalog) {
        if (!_isAvailableProduct(p)) continue;
        final cat = p.category.trim();
        if (cat.isEmpty) continue;
        if (cat.toLowerCase().contains(term) ||
            p.name.toLowerCase().contains(term)) {
          addCat(cat);
        }
      }
    }
    return categories;
  }

  /// Merges authorized server recommendations with completed-order and
  /// search-derived category matches (approved, available, unique, max 6).
  List<ProductItem> _suggestedProducts(_SearchIdleData data) {
    final availableCatalog = data.products
        .where(_isAvailableProduct)
        .toList(growable: false);
    if (availableCatalog.isEmpty) return const [];

    final catalogById = {
      for (final p in availableCatalog)
        if (p.id != null) p.id!: p,
    };
    final preferredCats = _preferredCategories(
      availableCatalog,
      data.recommendations,
      data.orders,
    );
    if (data.recommendations.isEmpty && preferredCats.isEmpty) {
      return const [];
    }

    final purchasedIds = _completedOrderProductIds(data.orders);
    final seenIds = <int>{};
    final seenNames = <String>{};
    final result = <ProductItem>[];

    bool tryAdd(ProductItem item) {
      if (result.length >= 6 || !_isAvailableProduct(item)) return false;
      final id = item.id;
      if (id != null) {
        if (!seenIds.add(id)) return false;
      } else {
        if (!seenNames.add(item.name.trim().toLowerCase())) return false;
      }
      result.add(item);
      return true;
    }

    for (final rec in data.recommendations) {
      final authorized = rec.id != null ? catalogById[rec.id!] : null;
      if (authorized != null) {
        tryAdd(authorized);
      }
      if (result.length >= 6) return result;
    }

    for (final cat in preferredCats) {
      final candidates =
          availableCatalog
              .where((p) => p.category.trim().toLowerCase() == cat)
              .toList()
            ..sort((a, b) {
              final aPurchased = a.id != null && purchasedIds.contains(a.id!);
              final bPurchased = b.id != null && purchasedIds.contains(b.id!);
              if (aPurchased != bPurchased) return aPurchased ? 1 : -1;
              return b.soldCount.compareTo(a.soldCount);
            });
      for (final p in candidates) {
        tryAdd(p);
        if (result.length >= 6) return result;
      }
    }
    return result;
  }

  InlineSpan _highlight(String text, String q) {
    final i = text.toLowerCase().indexOf(q.toLowerCase());
    if (q.isEmpty || i < 0) return TextSpan(text: text);
    return TextSpan(
      children: [
        TextSpan(text: text.substring(0, i)),
        TextSpan(
          text: text.substring(i, i + q.length),
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: _SearchStyle.navy,
          ),
        ),
        TextSpan(text: text.substring(i + q.length)),
      ],
    );
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 12),
    child: Text(
      text,
      style: const TextStyle(
        color: _SearchStyle.navy,
        fontSize: 17,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _message(String text, {VoidCallback? retry}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: const TextStyle(color: _SearchStyle.ink, height: 1.5)),
        if (retry != null)
          TextButton(onPressed: retry, child: const Text('Retry')),
      ],
    ),
  );

  Widget _tile({
    required String name,
    required String detail,
    required String image,
    required IconData icon,
    required VoidCallback onTap,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox.square(
                  dimension: 52,
                  child: ProductImage(
                    imageUrl: image,
                    fallbackIcon: icon,
                    fallbackColor: _SearchStyle.navy,
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        color: _SearchStyle.navy,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                    if (detail.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        detail,
                        style: const TextStyle(
                          color: _SearchStyle.ink,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: _SearchStyle.navy,
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _productTile(ProductItem row) => _tile(
    name: row.name,
    detail: row.price,
    image: row.imageUrl,
    icon: row.icon,
    onTap: () => _openProduct(row),
  );

  Future<void> _confirmClearSearches() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Clear recent searches?',
          style: TextStyle(
            color: _SearchStyle.navy,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: const Text(
          'This removes all recent search terms saved on this device.',
          style: TextStyle(
            color: _SearchStyle.ink,
            fontSize: 14,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            style: TextButton.styleFrom(foregroundColor: _SearchStyle.ink),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('confirm-clear-searches-button'),
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: _SearchStyle.navy,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Clear all'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await SearchHistoryService.instance.clearSearches();
    if (!mounted) return;
    await _loadHistory();
  }

  Widget _recentSearchesSection() {
    if (_screen._history.isEmpty) return const SizedBox.shrink();
    final recent = _screen._history.take(10).toList();
    return Column(
      key: const ValueKey('recent-searches-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Recent searches',
                style: TextStyle(
                  color: _SearchStyle.navy,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: _confirmClearSearches,
              style: TextButton.styleFrom(
                foregroundColor: _SearchStyle.navy,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'Clear all',
                style: TextStyle(
                  color: _SearchStyle.navy,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        for (final term in recent)
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _searchTerm(term),
              borderRadius: BorderRadius.circular(10),
              hoverColor: _SearchStyle.tile.withValues(alpha: 0.55),
              highlightColor: _SearchStyle.tile,
              splashColor: _SearchStyle.tile,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Row(
                    children: [
                      const ExcludeSemantics(
                        child: Icon(
                          LucideIcons.history,
                          size: 17,
                          color: _SearchStyle.navy,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          term,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _SearchStyle.ink,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove',
                        style: IconButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: () => unawaited(
                          SearchHistoryService.instance
                              .removeSearch(term)
                              .then((_) => _loadHistory()),
                        ),
                        icon: const Icon(
                          LucideIcons.x,
                          size: 16,
                          color: _SearchStyle.navy,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _trendingChip(int index, String term) {
    final isTop = index == 0;
    return Material(
      color: isTop ? _SearchStyle.tile : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: () => _searchTerm(term),
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isTop ? _SearchStyle.navy : _SearchStyle.border,
              width: 1,
            ),
          ),
          child: Text(
            term,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _SearchStyle.navy,
              fontSize: 13,
              fontWeight: isTop ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _trendingSection(List<String> terms) {
    if (terms.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              key: const ValueKey('trending-icon-badge'),
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: _SearchStyle.border),
              ),
              child: const Center(
                child: Icon(
                  LucideIcons.trendingUp,
                  size: 15,
                  color: _SearchStyle.trendingRed,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Trending on campus',
                style: TextStyle(
                  color: _SearchStyle.navy,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < terms.length; i++) _trendingChip(i, terms[i]),
          ],
        ),
      ],
    );
  }

  Widget _horizontalProductSection({
    required BuildContext context,
    required String title,
    required List<ProductItem> products,
    Key? sectionKey,
  }) {
    if (products.isEmpty) return const SizedBox.shrink();
    final scaler = MediaQuery.textScalerOf(context);
    final listHeight = math.max(146.0, 102 + scaler.scale(42));
    return Column(
      key: sectionKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _SearchStyle.navy,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: listHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: products.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final row = products[index];
              return SizedBox(
                width: 112,
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _openProduct(row),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _SearchStyle.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 112,
                            height: 78,
                            child: ProductImage(
                              imageUrl: row.imageUrl,
                              fallbackIcon: row.icon,
                              fallbackColor: _SearchStyle.navy,
                              backgroundColor: Colors.white,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  row.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _SearchStyle.ink,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  row.price,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _SearchStyle.navy,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _recentlyViewedSection(
    BuildContext context,
    List<ProductItem> products,
  ) {
    final byId = {
      for (final row in products)
        if (row.id != null) row.id!: row,
    };
    final viewed = [
      for (final id in _screen._viewedIds)
        if (byId[id] != null) byId[id]!,
    ];
    return _horizontalProductSection(
      context: context,
      title: 'Recently viewed',
      products: viewed,
      sectionKey: const ValueKey('search-recently-viewed'),
    );
  }

  Widget _buildIdleBody(BuildContext context) {
    final hasHistory = _screen._history.isNotEmpty;
    return ListView(
      key: const ValueKey('search-content-idle'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        if (hasHistory) _recentSearchesSection(),
        FutureBuilder<_SearchIdleData>(
          future: _screen._idleCatalog,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _SearchStyle.navy,
                      semanticsLabel: 'Loading products',
                    ),
                  ),
                ),
              );
            }
            if (snapshot.hasError) {
              return _message(
                'Unable to load products. Check your connection and retry.',
                retry: _reloadProducts,
              );
            }
            final data = snapshot.data!;
            final trending = _trending(
              data.products,
              data.facilities,
              data.services,
            );
            final suggested = _suggestedProducts(data);
            final suggestedSection = _horizontalProductSection(
              context: context,
              title: 'Suggested for you',
              products: suggested,
              sectionKey: const ValueKey('search-suggested-for-you'),
            );
            final viewedSection = _recentlyViewedSection(context, data.products);
            final hasTrending = trending.isNotEmpty;
            final hasSuggested = suggestedSection is! SizedBox;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (hasTrending) ...[
                  if (hasHistory) const SizedBox(height: 22),
                  _trendingSection(trending),
                ],
                if (hasSuggested) ...[
                  if (hasHistory || hasTrending) const SizedBox(height: 22),
                  suggestedSection,
                ],
                if (viewedSection is! SizedBox) ...[
                  if (hasHistory || hasTrending || hasSuggested)
                    const SizedBox(height: 22),
                  viewedSection,
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _iconTile(IconData icon) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      color: _SearchStyle.tile,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, size: 18, color: _SearchStyle.navy),
  );

  Widget _thumb(String image, IconData icon) => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: SizedBox.square(
      dimension: 44,
      child: ProductImage(
        imageUrl: image,
        fallbackIcon: icon,
        fallbackColor: _SearchStyle.navy,
        backgroundColor: _SearchStyle.tile,
      ),
    ),
  );

  Widget _groupLabel(String label) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 6),
    child: Semantics(
      header: true,
      child: Text(
        label,
        style: const TextStyle(
          color: _SearchStyle.navy,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
    ),
  );

  Widget _buildTypingBody(BuildContext context) {
    final rawQuery = _query.text.trim();
    final q = _screen._live;
    return ListView(
      key: ValueKey('search-content-typing-$q'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        InkWell(
          key: const ValueKey('search-live-submit-row'),
          onTap: _submit,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                _iconTile(LucideIcons.search),
                const SizedBox(width: 12),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: const TextStyle(
                        color: _SearchStyle.ink,
                        fontSize: 14,
                      ),
                      children: [
                        const TextSpan(text: 'Search "'),
                        TextSpan(
                          text: rawQuery,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _SearchStyle.navy,
                          ),
                        ),
                        const TextSpan(text: '"'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (q.isNotEmpty) ...[
          Builder(
            builder: (context) {
              final historyMatches = _matchingHistorySuggestions(q);
              if (historyMatches.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: _SearchStyle.border,
                  ),
                  _groupLabel('RECENT SEARCHES'),
                  for (final historyTerm in historyMatches)
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _searchTerm(historyTerm),
                        borderRadius: BorderRadius.circular(10),
                        highlightColor: _SearchStyle.tile,
                        splashColor: _SearchStyle.tile,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                _iconTile(LucideIcons.history),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text.rich(
                                    _highlight(historyTerm, q),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: _SearchStyle.ink,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          FutureBuilder<_SearchIdleData>(
            future: _screen._idleCatalog,
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const SizedBox.shrink();
              final data = snapshot.data!;
              final historyLower = _matchingHistorySuggestions(
                q,
              ).map((e) => e.toLowerCase()).toSet();
              final preferredCats = _preferredCategories(
                data.products,
                data.recommendations,
                data.orders,
              );
              final recIds = {
                for (final r in data.recommendations)
                  if (r.id != null) r.id!,
              };
              final seenProductIds = <int>{};
              final matchingProducts = <ProductItem>[];
              for (final row in data.products) {
                if (!_matchesQuery(row.name, q)) continue;
                if (row.id != null && !seenProductIds.add(row.id!)) continue;
                matchingProducts.add(row);
              }
              if (recIds.isNotEmpty || preferredCats.isNotEmpty) {
                int rank(ProductItem p) {
                  if (p.id != null && recIds.contains(p.id!)) return 0;
                  final idx = preferredCats.indexOf(
                    p.category.trim().toLowerCase(),
                  );
                  return idx >= 0 ? idx + 1 : preferredCats.length + 1;
                }

                matchingProducts.sort((a, b) => rank(a).compareTo(rank(b)));
              }
              final productMatches = matchingProducts.take(4).toList();
              final categoryMatches = <String>[];
              final seenCategories = <String>{...historyLower};
              for (final row in data.products) {
                final cat = row.category.trim();
                if (cat.isEmpty) continue;
                final key = cat.toLowerCase();
                if (seenCategories.add(key) && _matchesQuery(cat, q)) {
                  categoryMatches.add(cat);
                  if (categoryMatches.length == 3) break;
                }
              }
              final facilityServiceMatches =
                  <({
                    String name,
                    bool isFacility,
                    Object target,
                    String image,
                    IconData icon,
                  })>[];
              final seenFsNames = <String>{...historyLower};
              for (final row in data.facilities) {
                if (_matchesQuery(row.name, q) &&
                    seenFsNames.add(row.name.trim().toLowerCase())) {
                  facilityServiceMatches.add((
                    name: row.name,
                    isFacility: true,
                    target: row,
                    image: row.resolvedImageUrl,
                    icon: row.icon,
                  ));
                  if (facilityServiceMatches.length == 3) break;
                }
              }
              if (facilityServiceMatches.length < 3) {
                for (final row in data.services) {
                  if (row.active &&
                      _matchesQuery(row.name, q) &&
                      seenFsNames.add(row.name.trim().toLowerCase())) {
                    facilityServiceMatches.add((
                      name: row.name,
                      isFacility: false,
                      target: row,
                      image: row.facility.resolvedImageUrl,
                      icon: row.facility.icon,
                    ));
                    if (facilityServiceMatches.length == 3) break;
                  }
                }
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (productMatches.isNotEmpty) ...[
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: _SearchStyle.border,
                    ),
                    _groupLabel('PRODUCTS'),
                    for (final row in productMatches)
                      InkWell(
                        onTap: () async {
                          await SearchHistoryService.instance.addSearch(
                            row.name,
                          );
                          if (!mounted) return;
                          await _openProduct(row);
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox.square(
                                  dimension: 44,
                                  child: ProductImage(
                                    imageUrl: row.imageUrl,
                                    fallbackIcon: row.icon,
                                    fallbackColor: _SearchStyle.navy,
                                    backgroundColor: _SearchStyle.tile,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text.rich(
                                      _highlight(row.name, q),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: _SearchStyle.ink,
                                        fontSize: 14,
                                      ),
                                    ),
                                    Text(
                                      row.category.trim().isNotEmpty
                                          ? '${row.category.trim()} \u00b7 ${row.price}'
                                          : row.price,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: _SearchStyle.ink,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Use this',
                                onPressed: () => _useSuggestion(row.name),
                                icon: const Icon(
                                  LucideIcons.arrowUpLeft,
                                  size: 18,
                                  color: _SearchStyle.navy,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                  if (categoryMatches.isNotEmpty) ...[
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: _SearchStyle.border,
                    ),
                    _groupLabel('CATEGORIES'),
                    for (final cat in categoryMatches)
                      InkWell(
                        onTap: () => _searchTerm(cat),
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              _iconTile(LucideIcons.tag),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text.rich(
                                  _highlight(cat, q),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _SearchStyle.ink,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                  if (facilityServiceMatches.isNotEmpty) ...[
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: _SearchStyle.border,
                    ),
                    _groupLabel('FACILITIES & SERVICES'),
                    for (final entry in facilityServiceMatches)
                      InkWell(
                        onTap: () {
                          if (entry.isFacility) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => FacilityDetailsScreen(
                                  facility: entry.target as FacilityItem,
                                ),
                              ),
                            );
                          } else {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ServiceDetailsScreen(
                                  service: entry.target as ServiceItem,
                                  catalog: widget.catalog,
                                ),
                              ),
                            );
                          }
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              _thumb(entry.image, entry.icon),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text.rich(
                                      _highlight(entry.name, q),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: _SearchStyle.ink,
                                        fontSize: 14,
                                      ),
                                    ),
                                    Text(
                                      entry.isFacility ? 'Facility' : 'Service',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: _SearchStyle.ink,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _noResults(String q) => Padding(
    padding: const EdgeInsets.only(top: 56),
    child: Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: const BoxDecoration(
            color: _SearchStyle.tile,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            LucideIcons.searchX,
            size: 30,
            color: _SearchStyle.navy,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'No results for "$q"',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _SearchStyle.navy,
            fontSize: 16.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Check the spelling or try a product, facility, or service name.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _SearchStyle.ink, fontSize: 13, height: 1.5),
        ),
      ],
    ),
  );

  Widget _buildSubmittedBody(BuildContext context) {
    final q = _query.text.trim();
    return FutureBuilder<_SearchIdleData>(
      future: _screen._idleCatalog,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: _SearchStyle.navy,
                semanticsLabel: 'Loading results',
              ),
            ),
          );
        }
        if (snapshot.hasError) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              _message(
                'Unable to load results. Check your connection and retry.',
                retry: _reloadProducts,
              ),
            ],
          );
        }
        final data = snapshot.data!;
        final products = data.products
            .where((row) => _matches(
                '${row.name} ${row.seller} ${row.category} ${row.description}'))
            .toList();
        final facilities = data.facilities
            .where((row) => _matches(
                '${row.name} ${row.facilityTypeLabel} ${row.location}'))
            .toList();
        final services = data.services
            .where((row) =>
                row.active &&
                _matches('${row.name} ${row.category} ${row.facility.description}'))
            .toList();
        final total = products.length + facilities.length + services.length;
        return ListView(
          key: const ValueKey('search-content-submitted'),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            if (total == 0)
              _noResults(q)
            else ...[
              _heading('$total ${total == 1 ? 'result' : 'results'} for "$q"'),
              if (products.isNotEmpty) ...[
                _heading('Products · ${products.length}'),
                for (final row in products) _productTile(row),
              ],
              if (facilities.isNotEmpty) ...[
                _heading('Facilities · ${facilities.length}'),
                for (final row in facilities)
                  _tile(
                    name: row.name,
                    detail: row.facilityTypeLabel,
                    image: row.resolvedImageUrl,
                    icon: row.icon,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => FacilityDetailsScreen(facility: row),
                      ),
                    ),
                  ),
              ],
              if (services.isNotEmpty) ...[
                _heading('Services · ${services.length}'),
                for (final row in services)
                  _tile(
                    name: row.name,
                    detail: row.category,
                    image: row.facility.resolvedImageUrl,
                    icon: row.facility.icon,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ServiceDetailsScreen(
                          service: row,
                          catalog: widget.catalog,
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ],
        );
      },
    );
  }

  Widget _buildView(BuildContext context) {
    final theme = Theme.of(context);
    final searching = _query.text.trim().isNotEmpty;
    const inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(24)),
      borderSide: BorderSide(color: _SearchStyle.navy),
    );
    return Theme(
      data: theme.copyWith(
        iconTheme: const IconThemeData(color: _SearchStyle.navy),
        textTheme: AppTypography.textTheme(theme.textTheme).apply(
          bodyColor: _SearchStyle.navy,
          displayColor: _SearchStyle.navy,
        ),
        colorScheme: ColorScheme.fromSeed(
          seedColor: _SearchStyle.navy,
          primary: _SearchStyle.navy,
          secondary: HomeAppColors.gold,
          surface: Colors.white,
          brightness: Brightness.light,
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: _SearchStyle.navy,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, thickness: 1, color: _SearchStyle.border),
          ),
          leadingWidth: 60,
          leading: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Center(
              child: IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(LucideIcons.chevronLeft, size: 22),
                style: IconButton.styleFrom(
                  foregroundColor: ProductDetailsColors.navy,
                  backgroundColor: ProductDetailsColors.headerControlSurface,
                  fixedSize: const Size(42, 42),
                  minimumSize: const Size(42, 42),
                  shape: const CircleBorder(),
                ),
              ),
            ),
          ),
          titleSpacing: 0,
          title: Padding(
            padding: const EdgeInsets.only(right: 16),
            child: TextField(
              key: const ValueKey('catalog-search-input'),
              controller: _query,
              focusNode: _focus,
              autofocus: true,
              textInputAction: TextInputAction.search,
              cursorColor: _SearchStyle.navy,
              style: AppTypography.text(
                color: _SearchStyle.navy,
                fontSize: 14,
              ),
              onChanged: (value) {
                _screen.change(() => _screen._submitted = false);
                _onTyping(value);
              },
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                hintText: 'Search products, facilities, services...',
                hintStyle: const TextStyle(
                  fontSize: 12.5,
                  color: _SearchStyle.ink,
                ),
                suffixIconColor: _SearchStyle.navy,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                border: inputBorder,
                enabledBorder: inputBorder.copyWith(
                  borderSide: const BorderSide(color: _SearchStyle.border),
                ),
                focusedBorder: inputBorder.copyWith(
                  borderSide: const BorderSide(
                    color: _SearchStyle.navy,
                    width: 1.5,
                  ),
                ),
                suffixIcon: searching
                    ? IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: _clearSearch,
                      )
                    : const Icon(Icons.search_rounded),
              ),
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: _screen._submitted
              ? _buildSubmittedBody(context)
              : searching
              ? _buildTypingBody(context)
              : _buildIdleBody(context),
        ),
      ),
    );
  }
}
