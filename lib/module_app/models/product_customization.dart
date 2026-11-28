import 'dart:ui' show Color;

class ProductCustomizationOption {
  const ProductCustomizationOption({
    required this.name,
    this.extraPrice = 0,
    this.imageUrl = '',
    this.stock,
    this.lowStockThreshold = 5,
    this.color,
  });

  factory ProductCustomizationOption.fromJson(Map<String, dynamic> json) {
    final rawPrice = json['extra_price']?.toString() ?? '0';
    final rawStock = json['stock'];
    final rawThreshold = json['low_stock_threshold'];
    return ProductCustomizationOption(
      name: (json['name'] as String? ?? '').trim(),
      extraPrice: double.tryParse(rawPrice) ?? 0,
      imageUrl: (json['image'] as String? ?? json['image_url'] as String? ?? '')
          .trim(),
      stock: rawStock == null ? null : int.tryParse('$rawStock'),
      lowStockThreshold: rawThreshold == null
          ? 5
          : int.tryParse('$rawThreshold') ?? 5,
      color: parseHexColor(json['color']),
    );
  }

  final String name;
  final double extraPrice;
  final String imageUrl;

  /// Stock for this option, or null when the option is not stock-tracked.
  final int? stock;
  final int lowStockThreshold;

  /// Swatch color from the seller (backend `color`, "#RRGGBB"), if any.
  final Color? color;

  bool get isSoldOut => stock != null && stock! <= 0;

  bool get isTracked => stock != null;
  bool get isLowStock =>
      stock != null && stock! > 0 && stock! <= lowStockThreshold;

  String priceLabelFor(ProductCustomizationGroup group, double basePrice) {
    if (group.isAddon) {
      return extraPrice > 0 ? '+\u20b1${extraPrice.toStringAsFixed(2)}' : '';
    }
    return '\u20b1${(basePrice + extraPrice).toStringAsFixed(2)}';
  }

  String get lowStockLabel {
    if (!isLowStock) return '';
    return stock == 1 ? 'Last one' : 'Only $stock left';
  }
}

class ProductCustomizationGroup {
  const ProductCustomizationGroup({
    required this.name,
    required this.selection,
    required this.required,
    required this.options,
    this.maxSelect,
  });

  factory ProductCustomizationGroup.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'];
    final options = rawOptions is List
        ? rawOptions
              .whereType<Map>()
              .map(
                (item) => ProductCustomizationOption.fromJson(
                  item.map((key, value) => MapEntry('$key', value)),
                ),
              )
              .where((item) => item.name.isNotEmpty)
              .toList(growable: false)
        : const <ProductCustomizationOption>[];

    final selection =
        '${json['selection'] ?? 'single'}'.trim().toLowerCase() == 'multiple'
        ? 'multiple'
        : 'single';
    final rawRequired = json['required'];
    return ProductCustomizationGroup(
      name: (json['name'] as String? ?? '').trim(),
      selection: selection == 'multiple' ? 'multiple' : 'single',
      required: rawRequired is bool ? rawRequired : selection == 'single',
      maxSelect: selection == 'multiple'
          ? int.tryParse('${json['max_select']}')
          : null,
      options: options,
    );
  }

  final String name;
  final String selection;
  final bool required;
  final int? maxSelect;
  final List<ProductCustomizationOption> options;

  bool get isMultiple => selection == 'multiple';
  bool get isAddon => isMultiple;
}

class ProductCustomizationConfig {
  const ProductCustomizationConfig({
    this.enabled = false,
    this.groups = const [],
  });

  factory ProductCustomizationConfig.fromJson(Map<String, dynamic> json) {
    final rawGroups = json['customization_options'] ?? json['groups'];
    final groups = rawGroups is List
        ? rawGroups
              .whereType<Map>()
              .map(
                (item) => ProductCustomizationGroup.fromJson(
                  item.map((key, value) => MapEntry('$key', value)),
                ),
              )
              .where((item) => item.name.isNotEmpty && item.options.isNotEmpty)
              .toList(growable: false)
        : const <ProductCustomizationGroup>[];

    final enabled = json['customization_enabled'] == true && groups.isNotEmpty;
    return ProductCustomizationConfig(enabled: enabled, groups: groups);
  }

  final bool enabled;
  final List<ProductCustomizationGroup> groups;

  bool get hasOptions => enabled && groups.isNotEmpty;
}

class SelectedCustomization {
  const SelectedCustomization({
    required this.group,
    required this.option,
    required this.extraPrice,
  });

  Map<String, dynamic> toJson() => {
    'group': group,
    'option': option,
    'extra_price': extraPrice.toStringAsFixed(2),
  };

  final String group;
  final String option;
  final double extraPrice;
}

class BuySelection {
  const BuySelection({
    required this.quantity,
    required this.selections,
    required this.summary,
    required this.unitPrice,
    this.maxQuantity,
    this.addonGroups = const {},
  });

  final int quantity;
  final List<SelectedCustomization> selections;
  final String summary;
  final double unitPrice;
  final int? maxQuantity;
  final Set<String> addonGroups;

  List<Map<String, dynamic>> get customizationPayload =>
      selections.map((item) => item.toJson()).toList(growable: false);

  double get totalPrice => unitPrice * quantity;
}

/// "#RRGGBB" (any case) to an opaque [Color]; anything else is null.
Color? parseHexColor(Object? raw) {
  final value = '${raw ?? ''}'.trim();
  final match = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(value);
  if (match == null) return null;
  return Color(0xFF000000 | int.parse(match.group(1)!, radix: 16));
}

/// Snapshot of the selected tracked inventory; missing stock never constrains a line.
int? maxQuantityForSelections(
  ProductCustomizationConfig config,
  List<SelectedCustomization> selections,
  int? productStock,
) {
  int? limit;
  for (final group in config.groups) {
    for (final option in group.options) {
      if (option.stock != null &&
          selections.any(
            (row) => row.group == group.name && row.option == option.name,
          )) {
        if (limit == null || option.stock! < limit) limit = option.stock;
      }
    }
  }
  return limit ?? productStock;
}
