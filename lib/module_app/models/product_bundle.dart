import 'product_item.dart';

class BundleComponent {
  const BundleComponent({
    required this.productId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.variant,
  });

  final int? productId;
  final String name;
  final int quantity;
  final double? unitPrice;
  final String variant; // e.g. "Size: Large" or ''

  double? get subtotal => unitPrice == null ? null : unitPrice! * quantity;

  factory BundleComponent.fromJson(Map<String, dynamic> j) => BundleComponent(
    productId: j['product_id'] is int
        ? j['product_id'] as int
        : int.tryParse('${j['product_id']}'),
    name: '${j['product_name'] ?? ''}'.trim(),
    quantity: j['required_quantity'] is int
        ? j['required_quantity'] as int
        : int.tryParse('${j['required_quantity']}') ?? 1,
    unitPrice: double.tryParse('${j['unit_price'] ?? ''}'),
    variant: _variantLabel(j['variant']),
  );

  static String _variantLabel(Object? raw) {
    final v = '${raw ?? ''}'.trim();
    return v == 'null' ? '' : v;
  }
}

class ProductBundleInfo {
  const ProductBundleInfo({
    required this.components,
    this.regularPrice,
    this.bundlePrice,
    this.available,
  });

  final List<BundleComponent> components;
  final double? regularPrice;
  final double? bundlePrice;
  final int? available;

  double get savings => (regularPrice != null && bundlePrice != null)
      ? regularPrice! - bundlePrice!
      : 0;

  /// Rounded DOWN so we never overstate the deal.
  int get percentOff => (regularPrice ?? 0) > 0 && savings > 0
      ? (savings / regularPrice! * 100).floor()
      : 0;

  /// "6% OFF", or "Save ₱10.00" when under 5%, or null when there is no saving.
  String? get dealLabel {
    if (savings <= 0) return null;
    return percentOff >= 5
        ? '$percentOff% OFF'
        : 'Save ${ProductItem.formatPeso(savings)}';
  }

  static ProductBundleInfo? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final m = Map<String, dynamic>.from(raw);
    final comps = (m['components'] as List? ?? const [])
        .whereType<Map>()
        .map((c) => BundleComponent.fromJson(Map<String, dynamic>.from(c)))
        .toList(growable: false);
    return ProductBundleInfo(
      components: comps,
      regularPrice: double.tryParse('${m['regular_price'] ?? ''}'),
      bundlePrice: double.tryParse('${m['bundle_price'] ?? ''}'),
      available: m['available'] is int
          ? m['available'] as int
          : int.tryParse('${m['available']}'),
    );
  }
}
