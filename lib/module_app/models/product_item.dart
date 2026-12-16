import 'package:flutter/material.dart';

import 'product_bundle.dart';
import 'product_customization.dart';

/// Marketplace product parsed from `/api/products/approved/` and related endpoints.
class ProductItem {
  const ProductItem(
    this.name,
    this.price,
    this.icon,
    this.color, {
    this.id,
    this.sellerId,
    this.sellerRef,
    this.imageUrl = '',
    this.images = const [],
    this.seller = '',
    this.sellerPhotoUrl = '',
    this.sellerContact = '',
    this.program = '',
    this.pickupSpot = '',
    this.category = '',
    this.description = '',
    this.stock,
    this.expiryDate,
    this.inventoryStatus = 'in_stock',
    this.inventoryStatusLabel = 'In Stock',
    this.lowStockThreshold = 5,
    this.soldCount = 0,
    this.submittedAt,
    this.rating,
    this.reviewsCount = 0,
    this.customization = const ProductCustomizationConfig(),
    this.catalogPrice,
    this.productType = 'single',
    this.bundle,
  });

  factory ProductItem.fromJson(Map<String, dynamic> json) {
    final name = (json['name'] as String? ?? 'Untitled Product').trim();
    final category = canonicalCategory(
      (json['category'] as String? ?? '').trim(),
    );
    final priceDisplayRaw = (json['price_display'] as String? ?? '').trim();
    String price;
    if (priceDisplayRaw.isNotEmpty) {
      price = priceDisplayRaw;
    } else {
      final priceValue = (json['price']?.toString() ?? '0').trim();
      final numericOnly = priceValue.replaceAll(RegExp(r'[^0-9.]'), '');
      final parsedPrice = double.tryParse(numericOnly);
      if (parsedPrice != null) {
        price = formatPeso(parsedPrice);
      } else if (priceValue.isNotEmpty) {
        price = priceValue.startsWith('₱') ? priceValue : '₱$priceValue';
      } else {
        price = '₱0.00';
      }
    }
    final rawId = json['id'];
    final id = rawId is int ? rawId : int.tryParse('$rawId');
    final stockRaw = json['stock'];
    final stock = stockRaw is int ? stockRaw : int.tryParse('$stockRaw');
    final thresholdRaw = json['low_stock_threshold'];
    final lowStockThreshold = thresholdRaw is int
        ? thresholdRaw
        : int.tryParse('$thresholdRaw') ?? 5;
    final soldRaw = json['sold'] ?? json['sold_count'] ?? json['units_sold'];
    final soldCount = soldRaw is int ? soldRaw : int.tryParse('$soldRaw') ?? 0;
    final ratingRaw = json['rating'] ?? json['average_rating'];
    final rating = ratingRaw is num
        ? ratingRaw.toDouble()
        : double.tryParse('$ratingRaw');
    final reviewsRaw =
        json['reviews_count'] ?? json['reviews'] ?? json['total_reviews'];
    final reviewsCount = reviewsRaw is int
        ? reviewsRaw
        : (int.tryParse('$reviewsRaw') ?? 0);
    final primaryImage = (json['image_url'] as String? ?? '').trim();
    final images = _parseProductImages(json['images'], primaryImage);
    final rawType = '${json['product_type'] ?? 'single'}'.trim();
    final productType = rawType.isEmpty ? 'single' : rawType;

    return ProductItem(
      name.isEmpty ? 'Untitled Product' : name,
      price,
      iconForProduct(category.isEmpty ? name : category),
      colorForProduct(category.isEmpty ? name : category),
      id: id,
      sellerId: _parseInt(json['seller_id']),
      sellerRef: json['seller_ref'] as String?,
      imageUrl: images.isNotEmpty ? images.first : primaryImage,
      images: images,
      seller: (json['seller'] as String? ?? '').trim(),
      sellerPhotoUrl: (json['seller_photo_url'] as String? ?? '').trim(),
      sellerContact: (json['seller_contact'] as String? ?? '').trim(),
      program: (json['program'] as String? ?? '').trim(),
      pickupSpot: (json['effective_pickup_spot'] as String? ?? '').trim(),
      category: category,
      description: (json['description'] as String? ?? '').trim(),
      stock: stock,
      expiryDate: _parseExpiry(json['expiry_date']),
      inventoryStatus: (json['inventory_status'] as String? ?? 'in_stock')
          .trim(),
      inventoryStatusLabel:
          (json['inventory_status_label'] as String? ?? 'In Stock').trim(),
      lowStockThreshold: lowStockThreshold,
      soldCount: soldCount,
      submittedAt: DateTime.tryParse('${json['submitted_at'] ?? ''}'),
      rating: rating,
      reviewsCount: reviewsCount,
      customization: ProductCustomizationConfig.fromJson(json),
      catalogPrice: double.tryParse('${json['price']}'),
      productType: productType,
      bundle: productType == 'bundle'
          ? ProductBundleInfo.fromJson(json['bundle'])
          : null,
    );
  }

  final int? id;
  final int? sellerId;
  final String? sellerRef;
  final String name;
  final String price;
  final IconData icon;
  final Color color;
  final String imageUrl;
  final List<String> images;
  final String seller;
  final String sellerPhotoUrl;
  final String sellerContact;
  final String program;
  final String pickupSpot;
  final String category;
  final String description;
  final int? stock;
  final DateTime? expiryDate;
  final String inventoryStatus;
  final String inventoryStatusLabel;
  final int lowStockThreshold;
  final int soldCount;
  final DateTime? submittedAt;
  final double? rating;
  final int reviewsCount;
  final ProductCustomizationConfig customization;
  final String productType;
  final ProductBundleInfo? bundle;

  bool get isBundle => productType == 'bundle' && bundle != null;

  bool get hasReviews => rating != null && rating! > 0 && reviewsCount > 0;

  // A displayed range already includes the cheapest required option.
  final double? catalogPrice;
  double get optionBasePrice => catalogPrice ?? basePrice;
  double get basePrice => parsePriceLabel(price);

  /// Lowest amount in a price label such as `₱50.00` or `₱50.00 – ₱80.00`.
  static double parsePriceLabel(String label) {
    final firstSegment = label.split(RegExp(r'[–\-]')).first;
    final cleaned = firstSegment.replaceAll(RegExp(r'[^0-9.]'), '');
    return double.tryParse(cleaned) ?? 0;
  }

  /// One peso format for cards and Product Details, matching the backend
  /// `price_display` (Product.get_price_display): `₱50.00`, `₱1,250.00`.
  static String formatPeso(num value) {
    final fixed = value.abs().toStringAsFixed(2);
    final dot = fixed.indexOf('.');
    final whole = fixed
        .substring(0, dot)
        .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
    return '${value < 0 ? '-' : ''}₱$whole${fixed.substring(dot)}';
  }

  bool get isPurchasable =>
      inventoryStatus != 'out_of_stock' &&
      inventoryStatus != 'expired' &&
      (stock ?? 0) > 0;

  String get stockDisplayLabel {
    if (inventoryStatusLabel.isNotEmpty) return inventoryStatusLabel;
    if (stock == null) return 'Available';
    return stock! > 0 ? 'In Stock' : 'Out of Stock';
  }

  Color get stockDisplayColor => statusColor(inventoryStatus, stock);

  String get expiryDisplayLabel {
    if (expiryDate == null) return 'Not set';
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
    final date = expiryDate!;
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  static Color statusColor(String status, int? stock) {
    switch (status) {
      case 'low_stock':
      case 'expiring_soon':
        return const Color(0xFFB45309);
      case 'out_of_stock':
      case 'expired':
        return const Color(0xFFDC2626);
      case 'in_stock':
      default:
        if (stock != null && stock <= 0) return const Color(0xFFDC2626);
        return const Color(0xFF16A34A);
    }
  }

  static DateTime? _parseExpiry(dynamic raw) {
    if (raw == null) return null;
    final value = raw.toString().trim();
    if (value.isEmpty) return null;
    return DateTime.tryParse(value.length > 10 ? value : '${value}T00:00:00');
  }

  static int? _parseInt(dynamic raw) {
    if (raw == null) return null;
    return raw is int ? raw : int.tryParse('$raw');
  }

  static const _legacyAliases = <String, String>{
    'Rice Meals': 'Meals',
    'Combo Meals': 'Meals',
    'Breakfast': 'Meals',
    'Clothing': 'Clothing and Merch',
    'Electronics': 'Others',
    'Stationery': 'School Supplies',
    'Books': 'Books and Reviewers',
    'Personal Care': 'Others',
    'Services': 'Others',
    'Home & Living': 'Others',
    'Sports': 'Others',
  };
  static Set<String> _perishableCategories = {
    'Meals',
    'Snacks',
    'Desserts',
    'Beverages',
  };

  /// Bridge old product records until the approved backend remap is applied.
  static String canonicalCategory(String? category) {
    final name = category?.trim() ?? '';
    return _legacyAliases[name] ?? name;
  }

  /// Places products matching [preferredCategories] first while preserving
  /// relative ordering within matching and non-matching groups.
  static List<ProductItem> prioritizeCategories(
    List<ProductItem> products,
    List<String> preferredCategories,
  ) {
    final preferred = {
      for (final raw in preferredCategories)
        if (canonicalCategory(raw).isNotEmpty)
          canonicalCategory(raw).toLowerCase(),
    };
    if (preferred.isEmpty || products.length < 2) return products;
    final matching = <ProductItem>[];
    final others = <ProductItem>[];
    for (final product in products) {
      final category = canonicalCategory(product.category).toLowerCase();
      if (category.isNotEmpty && preferred.contains(category)) {
        matching.add(product);
      } else {
        others.add(product);
      }
    }
    if (matching.isEmpty || others.isEmpty) return products;
    return [...matching, ...others];
  }

  static void updatePerishableCategories(Iterable<String> categories) {
    _perishableCategories = categories.map((e) => e.trim()).toSet();
  }

  /// Snapshot key for quiet marketplace polling: rebuilds only when listings,
  /// stock, prices, or sold counts change.
  static String listSignature(List<ProductItem> rows) =>
      // Anything a card shows: a change here refreshes Home/Marketplace live.
      rows
          .map(
            (p) =>
                '${p.id}:${p.stock}:${p.price}:${p.soldCount}:${p.rating}:'
                '${p.reviewsCount}:${p.name}:${p.imageUrl}:${p.category}',
          )
          .join('|');

  static bool isPerishableCategory(String? category) =>
      _perishableCategories.contains(canonicalCategory(category));
}

List<String> _parseProductImages(dynamic rawImages, String primaryImage) {
  final images = <String>[];

  void addImage(dynamic value) {
    final image = value?.toString().trim() ?? '';
    if (image.isNotEmpty && !images.contains(image)) images.add(image);
  }

  addImage(primaryImage);
  if (rawImages is List) {
    for (final image in rawImages) {
      addImage(image);
    }
  }
  return List.unmodifiable(images);
}

IconData iconForProduct(String value) {
  final lower = value.toLowerCase();
  if (lower.contains('beverage') ||
      lower.contains('coffee') ||
      lower.contains('drink') ||
      lower.contains('shake')) {
    return Icons.local_cafe_outlined;
  }
  if (lower.contains('dessert')) return Icons.icecream_outlined;
  if (lower.contains('snack') || lower.contains('fries')) {
    return Icons.fastfood_outlined;
  }
  if (lower.contains('breakfast')) return Icons.breakfast_dining_outlined;
  return Icons.lunch_dining_outlined;
}

Color colorForProduct(String value) {
  final lower = value.toLowerCase();
  if (lower.contains('beverage') ||
      lower.contains('coffee') ||
      lower.contains('drink') ||
      lower.contains('shake')) {
    return const Color(0xFFDDEBFF);
  }
  if (lower.contains('dessert')) return const Color(0xFFF3DCE6);
  if (lower.contains('snack')) return const Color(0xFFFFE0B2);
  if (lower.contains('breakfast')) return const Color(0xFFFFF4C7);
  return const Color(0xFFEAF7EE);
}
