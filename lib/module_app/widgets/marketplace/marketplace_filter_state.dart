import 'package:flutter/foundation.dart';

import '../../models/product_item.dart';

/// Sort orders offered by the Marketplace filter sheet.
enum MarketplaceSort {
  popular('Most Popular'),
  newest('Newest'),
  priceLowToHigh('Price: Low to High'),
  priceHighToLow('Price: High to Low');

  const MarketplaceSort(this.label);
  final String label;
}

/// Immutable Marketplace filter values.
///
/// An empty [categories] set means "All". Prices are inclusive and compared
/// with [ProductItem.basePrice] (the lowest price for variant ranges).
@immutable
class MarketplaceFilterState {
  const MarketplaceFilterState({
    this.categories = const <String>{},
    this.sort = MarketplaceSort.popular,
    this.minPrice,
    this.maxPrice,
    this.inStockOnly = true,
    this.hideOwnProducts = false,
  });

  static const defaults = MarketplaceFilterState();

  final Set<String> categories;
  final MarketplaceSort sort;
  final double? minPrice;
  final double? maxPrice;
  final bool inStockOnly;
  final bool hideOwnProducts;

  bool get isAllCategories => categories.isEmpty;
  bool get isDefault => this == defaults;

  /// Selects one category from the horizontal chip row; "All" clears it.
  MarketplaceFilterState withSingleCategory(String category) =>
      copyWith(categories: _isAll(category) ? const {} : {category});

  /// Horizontal chip row tap. "All" clears the selection; tapping the category
  /// that is already the only selection clears it (back to "All"); any other
  /// tap selects just that category, replacing a multi-selection from the
  /// sheet. Names compare case-insensitively, like [apply].
  MarketplaceFilterState selectOrClearCategory(String category) {
    if (_isAll(category)) return copyWith(categories: const {});
    final wanted = category.trim().toLowerCase();
    final isOnlySelection =
        categories.length == 1 &&
        categories.first.trim().toLowerCase() == wanted;
    return copyWith(categories: isOnlySelection ? const {} : {category});
  }

  /// Multi-select toggle used by the sheet. "All" clears the other chips and
  /// removing the last category falls back to "All".
  MarketplaceFilterState toggleCategory(String category) {
    if (_isAll(category)) return copyWith(categories: const {});
    final next = {...categories};
    if (!next.remove(category)) next.add(category);
    return copyWith(categories: next);
  }

  MarketplaceFilterState copyWith({
    Set<String>? categories,
    MarketplaceSort? sort,
    double? Function()? minPrice,
    double? Function()? maxPrice,
    bool? inStockOnly,
    bool? hideOwnProducts,
  }) => MarketplaceFilterState(
    categories: categories ?? this.categories,
    sort: sort ?? this.sort,
    minPrice: minPrice == null ? this.minPrice : minPrice(),
    maxPrice: maxPrice == null ? this.maxPrice : maxPrice(),
    inStockOnly: inStockOnly ?? this.inStockOnly,
    hideOwnProducts: hideOwnProducts ?? this.hideOwnProducts,
  );

  /// Returns the products that pass every filter, in the chosen sort order.
  /// [viewerRef] identifies the signed-in seller (for example `mobile:7`).
  /// When [sort] is [MarketplaceSort.newest], items matching [preferredCategories]
  /// are placed first while preserving newest-first order within each group.
  List<ProductItem> apply(
    List<ProductItem> products, {
    String? viewerRef,
    List<String> preferredCategories = const [],
  }) {
    final wanted = categories.map((c) => c.trim().toLowerCase()).toSet();
    final low = minPrice;
    final high = maxPrice;
    final result = products.where((p) {
      if (wanted.isNotEmpty &&
          !wanted.contains(p.category.trim().toLowerCase())) {
        return false;
      }
      if (inStockOnly && !p.isPurchasable) return false;
      if (hideOwnProducts && viewerRef != null && p.sellerRef == viewerRef) {
        return false;
      }
      final price = p.basePrice;
      if (low != null && price < low) return false;
      if (high != null && price > high) return false;
      return true;
    }).toList();
    switch (sort) {
      case MarketplaceSort.popular:
        final epoch = DateTime.fromMillisecondsSinceEpoch(0);
        mergeSort<ProductItem>(
          result,
          compare: (a, b) {
            final sales = b.soldCount.compareTo(a.soldCount);
            return sales != 0
                ? sales
                : (b.submittedAt ?? epoch).compareTo(a.submittedAt ?? epoch);
          },
        );
      case MarketplaceSort.newest:
        // Unknown dates keep the API order and sit after dated products.
        final epoch = DateTime.fromMillisecondsSinceEpoch(0);
        mergeSort<ProductItem>(
          result,
          compare: (a, b) =>
              (b.submittedAt ?? epoch).compareTo(a.submittedAt ?? epoch),
        );
      case MarketplaceSort.priceLowToHigh:
        mergeSort<ProductItem>(
          result,
          compare: (a, b) => a.basePrice.compareTo(b.basePrice),
        );
      case MarketplaceSort.priceHighToLow:
        mergeSort<ProductItem>(
          result,
          compare: (a, b) => b.basePrice.compareTo(a.basePrice),
        );
    }
    final ordered = sort == MarketplaceSort.newest
        ? ProductItem.prioritizeCategories(result, preferredCategories)
        : result;
    return List.unmodifiable(ordered);
  }

  static bool _isAll(String category) => category.trim().toLowerCase() == 'all';

  @override
  bool operator ==(Object other) =>
      other is MarketplaceFilterState &&
      setEquals(other.categories, categories) &&
      other.sort == sort &&
      other.minPrice == minPrice &&
      other.maxPrice == maxPrice &&
      other.inStockOnly == inStockOnly &&
      other.hideOwnProducts == hideOwnProducts;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(categories),
    sort,
    minPrice,
    maxPrice,
    inStockOnly,
    hideOwnProducts,
  );
}
