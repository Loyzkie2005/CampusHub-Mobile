import 'dart:convert';

import 'product_customization.dart';

class CartItem {
  const CartItem({
    required this.id,
    this.productId,
    required this.productName,
    required this.imageUrl,
    required this.category,
    required this.sellerName,
    required this.sellerContact,
    this.sellerRef,
    this.pickupSpot = '',
    required this.basePrice,
    required this.quantity,
    required this.selections,
    required this.summary,
    required this.unitPrice,
    this.maxQuantity,
    this.addonGroups = const {},
    this.needsOptionCheck = false,
  });

  factory CartItem.fromJson(Map<String, dynamic> json) {
    final rawSelections = json['selections'];
    final selections = rawSelections is List
        ? rawSelections
              .whereType<Map>()
              .map(
                (row) => SelectedCustomization(
                  group: (row['group'] as String? ?? '').trim(),
                  option: (row['option'] as String? ?? '').trim(),
                  extraPrice:
                      double.tryParse('${row['extra_price'] ?? '0'}') ?? 0,
                ),
              )
              .toList(growable: false)
        : const <SelectedCustomization>[];

    final rawId = json['product_id'];
    final productId = rawId is int ? rawId : int.tryParse('$rawId');
    final productName = (json['product_name'] as String? ?? '').trim();
    final summary = (json['summary'] as String? ?? '').trim();
    final rawMax = int.tryParse('${json['max_quantity']}');
    final rawAddon = json['addon_groups'];
    return CartItem(
      id: _mergeKey(productId, productName, summary, selections),
      productId: productId,
      productName: (json['product_name'] as String? ?? '').trim(),
      imageUrl: (json['image_url'] as String? ?? '').trim(),
      category: (json['category'] as String? ?? '').trim(),
      sellerName: (json['seller_name'] as String? ?? '').trim(),
      sellerContact: (json['seller_contact'] as String? ?? '').trim(),
      sellerRef: json['seller_ref'] as String?,
      pickupSpot: (json['pickup_spot'] as String? ?? '').trim(),
      basePrice: double.tryParse('${json['base_price'] ?? '0'}') ?? 0,
      quantity: int.tryParse('${json['quantity'] ?? '1'}') ?? 1,
      selections: selections,
      summary: summary,
      needsOptionCheck: selections.isEmpty && json['options_checked'] != true,
      maxQuantity: rawMax != null && rawMax >= 0 ? rawMax : null,
      addonGroups: rawAddon is List
          ? rawAddon.whereType<String>().toSet()
          : const {},
      unitPrice: double.tryParse('${json['unit_price'] ?? '0'}') ?? 0,
    );
  }

  factory CartItem.fromProduct({
    required int? productId,
    required String productName,
    required String imageUrl,
    required String category,
    required String sellerName,
    required String sellerContact,
    String? sellerRef,
    String pickupSpot = '',
    required double basePrice,
    required BuySelection selection,
  }) {
    return CartItem(
      id: selectionId(productId, productName, selection),
      productId: productId,
      productName: productName,
      imageUrl: imageUrl,
      category: category,
      sellerName: sellerName,
      sellerContact: sellerContact,
      sellerRef: sellerRef,
      pickupSpot: pickupSpot,
      basePrice: basePrice,
      quantity: selection.quantity,
      selections: selection.selections,
      summary: selection.summary,
      maxQuantity: selection.maxQuantity,
      addonGroups: selection.addonGroups,
      unitPrice: selection.unitPrice,
    );
  }

  final String id;

  /// Older quick adds could save a configurable product without its options.
  final bool needsOptionCheck;
  final int? productId;
  final String productName;
  final String imageUrl;
  final String category;
  final String sellerName;
  final String sellerContact;
  final String? sellerRef;
  final String pickupSpot;
  final double basePrice;
  final int quantity;
  final List<SelectedCustomization> selections;
  final String summary;
  final double unitPrice;
  final int? maxQuantity;
  final Set<String> addonGroups;

  double get totalPrice => unitPrice * quantity;

  String get unitPriceLabel => '₱${unitPrice.toStringAsFixed(2)}';

  String get totalPriceLabel => '₱${totalPrice.toStringAsFixed(2)}';

  BuySelection get buySelection => BuySelection(
    quantity: quantity,
    selections: selections,
    summary: summary,
    maxQuantity: maxQuantity,
    addonGroups: addonGroups,
    unitPrice: unitPrice,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'product_id': productId,
    'product_name': productName,
    'image_url': imageUrl,
    'category': category,
    'seller_name': sellerName,
    'seller_contact': sellerContact,
    'seller_ref': sellerRef,
    'pickup_spot': pickupSpot,
    'base_price': basePrice.toStringAsFixed(2),
    'quantity': quantity,
    'selections': selections.map((row) => row.toJson()).toList(),
    'options_checked': !needsOptionCheck,
    'summary': summary,
    'max_quantity': maxQuantity,
    'addon_groups': addonGroups.toList()..sort(),
    'unit_price': unitPrice.toStringAsFixed(2),
  };

  CartItem copyWith({
    int? quantity,
    int? maxQuantity,
    Set<String>? addonGroups,
  }) {
    return CartItem(
      id: id,
      productId: productId,
      productName: productName,
      imageUrl: imageUrl,
      category: category,
      sellerName: sellerName,
      sellerContact: sellerContact,
      sellerRef: sellerRef,
      pickupSpot: pickupSpot,
      basePrice: basePrice,
      quantity: quantity ?? this.quantity,
      selections: selections,
      summary: summary,
      maxQuantity: maxQuantity ?? this.maxQuantity,
      needsOptionCheck: needsOptionCheck,
      addonGroups: addonGroups ?? this.addonGroups,
      unitPrice: unitPrice,
    );
  }

  static String selectionId(
    int? productId,
    String productName,
    BuySelection selection,
  ) => _mergeKey(productId, productName, selection.summary, selection.selections);

  static String _mergeKey(
    int? productId,
    String productName,
    String summary,
    List<SelectedCustomization> selections,
  ) {
    final base = productId?.toString() ?? productName.toLowerCase().trim();
    final pairs = selections.map((row) => '${row.group}=${row.option}').toList()
      ..sort();
    final variant = pairs.isNotEmpty
        ? pairs.join('|')
        : summary.toLowerCase().trim();
    return base.isEmpty ? variant : '$base|$variant';
  }

  static String encodeList(List<CartItem> items) =>
      jsonEncode(items.map((item) => item.toJson()).toList());

  static List<CartItem> decodeList(String raw) {
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((row) => CartItem.fromJson(row.map((k, v) => MapEntry('$k', v))))
          .toList(growable: false);
    } catch (_) {
      return [];
    }
  }
}
