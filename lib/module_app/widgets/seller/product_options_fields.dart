import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/app_typography.dart';
import 'product_inventory_fields.dart';

/// Seller-only draft. Customer customization models remain read-only API models.
class ProductOptionDraft {
  ProductOptionDraft({required String price, required int threshold})
    : price = TextEditingController(text: price),
      threshold = TextEditingController(text: '$threshold');

  final name = TextEditingController();
  final TextEditingController price;
  final stock = TextEditingController();
  final TextEditingController threshold;

  /// Data URL picked on this device, or an existing URL when editing.
  String image = '';
  String _bytesFor = '';
  Uint8List? _bytes;

  Uint8List? get imageBytes {
    if (!image.startsWith('data:')) return null;
    if (_bytesFor != image) {
      _bytes = UriData.parse(image).contentAsBytes();
      _bytesFor = image;
    }
    return _bytes;
  }

  void dispose() {
    for (final field in [name, price, stock, threshold]) {
      field.dispose();
    }
  }
}

class ProductOptionGroupDraft {
  ProductOptionGroupDraft({
    required this.isAddon,
    required String basePrice,
    required int threshold,
  }) : required = !isAddon {
    addOption(basePrice, threshold);
  }

  ProductOptionGroupDraft._empty(this.isAddon, this.required);

  /// Working copy for the sheet: Cancel throws it away, Save swaps it in.
  factory ProductOptionGroupDraft.copyOf(ProductOptionGroupDraft source) {
    final copy = ProductOptionGroupDraft._empty(
      source.isAddon,
      source.required,
    );
    copy.name.text = source.name.text;
    copy.maxChoices.text = source.maxChoices.text;
    for (final option in source.options) {
      copy.options.add(
        ProductOptionDraft(
            price: option.price.text,
            threshold: int.tryParse(option.threshold.text) ?? 5,
          )
          ..name.text = option.name.text
          ..stock.text = option.stock.text
          ..threshold.text = option.threshold.text
          ..image = option.image,
      );
    }
    return copy;
  }

  String get badgeLabel {
    if (!isAddon) return 'Variant \u00b7 Choose 1';
    final max = int.tryParse(maxChoices.text.trim());
    return max == null
        ? 'Add-ons \u00b7 Choose any'
        : 'Add-ons \u00b7 Up to $max';
  }

  static String _money(String raw) {
    final value = double.tryParse(raw.trim()) ?? 0;
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
  }

  static String moneyLabel(String raw) => _money(raw);

  String get pricesLine => options
      .map(
        (option) => isAddon
            ? '${option.name.text.trim()} +\u20b1${_money(option.price.text)}'
            : '${option.name.text.trim()} \u20b1${_money(option.price.text)}',
      )
      .join(' \u00b7 ');

  String get metaLine {
    final parts = <String>[required ? 'Required' : 'Optional'];
    if (isAddon) {
      final max = maxChoices.text.trim();
      if (max.isNotEmpty) parts.add('up to $max');
      parts.add('stock not tracked');
    } else {
      parts.add('$stock in stock');
    }
    return parts.join(' \u00b7 ');
  }

  final bool isAddon;
  bool required;
  final name = TextEditingController();
  final maxChoices = TextEditingController();
  final options = <ProductOptionDraft>[];
  final _removed = <ProductOptionDraft>[];

  void addOption(String basePrice, int threshold) => options.add(
    ProductOptionDraft(
      price: isAddon ? '0.00' : basePrice,
      threshold: threshold,
    ),
  );

  void removeOption(int index) => _removed.add(options.removeAt(index));

  static String? moneyError(String? raw, {double minimum = 0}) {
    final text = (raw ?? '').trim();
    final value = double.tryParse(text);
    if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(text) ||
        value == null ||
        !value.isFinite ||
        value < 0) {
      return 'Enter a price of 0 or more with up to 2 decimal places.';
    }
    if (value < minimum) {
      return 'Variant price must be at least the selling price.';
    }
    return null;
  }

  String? get maxChoicesError {
    final raw = maxChoices.text.trim();
    if (!isAddon || raw.isEmpty) return null;
    final amount = int.tryParse(raw);
    return !RegExp(r'^\d+$').hasMatch(raw) ||
            amount == null ||
            amount < 1 ||
            amount > options.length
        ? 'Enter max choices from 1 to ${options.length}.'
        : null;
  }

  String? optionNameError(ProductOptionDraft option) {
    final value = option.name.text.trim();
    if (value.isEmpty) return 'Option name is required.';
    if (value.characters.length > 60) return 'Use 60 characters or fewer.';
    if (options
            .where(
              (row) =>
                  row.name.text.trim().toLowerCase() == value.toLowerCase(),
            )
            .length >
        1) {
      return 'Option names must be unique in this group.';
    }
    return null;
  }

  String? issue(double basePrice) {
    if (name.text.trim().isEmpty) return 'Group name is required.';
    if (options.isEmpty) return 'Add at least one option.';
    if (maxChoicesError != null) return maxChoicesError;
    for (final option in options) {
      final error =
          optionNameError(option) ??
          moneyError(option.price.text, minimum: isAddon ? 0 : basePrice) ??
          (isAddon ? null : ProductFormStyle.quantity(option.stock.text)) ??
          (isAddon ? null : ProductFormStyle.quantity(option.threshold.text));
      if (error != null) return error;
    }
    return null;
  }

  Map<String, dynamic> toJson(double basePrice, {String? expiryDate}) => {
    'name': name.text.trim(),
    'selection': isAddon ? 'multiple' : 'single',
    'required': required,
    if (isAddon && maxChoices.text.trim().isNotEmpty)
      'max_select': int.parse(maxChoices.text.trim()),
    'options': [
      for (final option in options)
        {
          'name': option.name.text.trim(),
          'extra_price':
              ((double.parse(option.price.text.trim()) * 100).round() -
                      (isAddon ? 0 : (basePrice * 100).round()))
                  .toDouble()
                  .dividedBy100,
          if (option.image.isNotEmpty) 'image': option.image,
          if (isAddon) 'track_stock': false,
          if (!isAddon) ...{
            'stock': int.parse(option.stock.text.trim()),
            'low_stock_threshold': int.parse(option.threshold.text.trim()),
            'expiry_date': ?expiryDate,
          },
        },
    ],
  };

  int get stock => isAddon
      ? 0
      : options.fold(
          0,
          (total, option) =>
              total + (int.tryParse(option.stock.text.trim()) ?? 0),
        );

  String get summary => options
      .map(
        (option) => isAddon
            ? '${option.name.text.trim()} +\u20b1${(double.tryParse(option.price.text) ?? 0).toStringAsFixed(2)}'
            : option.name.text.trim(),
      )
      .join(', ');

  void dispose() {
    name.dispose();
    maxChoices.dispose();
    for (final option in [...options, ..._removed]) {
      option.dispose();
    }
  }
}

extension on double {
  String get dividedBy100 => (this / 100).toStringAsFixed(2);
}

/// Step 3 page: empty tiles, or short summary cards that open the swipe-up editor.
class ProductOptionsFields extends StatelessWidget {
  const ProductOptionsFields({
    super.key,
    required this.groups,
    required this.basePrice,
    required this.onAdd,
    required this.onEdit,
    this.enabled = true,
  });

  final List<ProductOptionGroupDraft> groups;
  final String basePrice;
  final ValueChanged<bool> onAdd;
  final ValueChanged<ProductOptionGroupDraft> onEdit;
  final bool enabled;

  static const border = Color(0xFFE2E8F0);
  static const rowBorder = Color(0xFFEEF0F4);
  static const variantSurface = Color(0xFFEEF0F8);
  static const addonSurface = variantSurface;
  static const addonInk = ProductFormStyle.navy;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (groups.isEmpty) ...[
        Text(
          'Does your product come in choices, or can buyers add extras? Skip if not.',
          style: AppTypography.helper.copyWith(
            fontSize: 13,
            color: ProductFormStyle.ink,
          ),
        ),
        const SizedBox(height: 16),
        _tile(false),
        const SizedBox(height: 12),
        _tile(true),
      ] else ...[
        for (final group in groups) _summaryCard(group),
        Row(
          children: [
            for (final addon in [false, true]) ...[
              if (addon) const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  key: ValueKey(
                    addon ? 'add-addon-group' : 'add-variant-group',
                  ),
                  onPressed: enabled ? () => onAdd(addon) : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ProductFormStyle.navy,
                    side: const BorderSide(color: ProductFormStyle.navy),
                    minimumSize: const Size(0, 44),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: AppTypography.button.copyWith(fontSize: 14),
                  ),
                  icon: const Icon(LucideIcons.plus, size: 18),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(addon ? 'Add Add-ons' : 'Add Variant'),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    ],
  );

  Widget _tile(bool isAddon) => Semantics(
    button: true,
    label: isAddon ? 'Add add-ons group' : 'Add variant group',
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: border),
      ),
      child: InkWell(
        key: ValueKey(isAddon ? 'add-addon-group' : 'add-variant-group'),
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? () => onAdd(isAddon) : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isAddon ? addonSurface : variantSurface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isAddon ? LucideIcons.plusCircle : LucideIcons.layers,
                  size: 20,
                  color: isAddon ? addonInk : ProductFormStyle.navy,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAddon ? 'Add Add-ons' : 'Add Variant',
                      style: AppTypography.cardTitle.copyWith(
                        color: ProductFormStyle.navy,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAddon
                          ? 'Buyer can pick extras, like extra rice. Price is added on top.'
                          : 'Buyer picks one, like size or flavor. Each has its own price and stock.',
                      style: AppTypography.helper.copyWith(
                        color: ProductFormStyle.ink,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                LucideIcons.plus,
                size: 20,
                color: ProductFormStyle.navy,
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _summaryCard(ProductOptionGroupDraft group) => Padding(
    key: ObjectKey(group),
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? () => onEdit(group) : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          group.name.text.trim(),
                          style: AppTypography.cardTitle.copyWith(
                            color: ProductFormStyle.navy,
                          ),
                        ),
                        OptionGroupBadge(group: group),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Edit',
                    style: AppTypography.fieldLabel.copyWith(
                      color: ProductFormStyle.navy,
                    ),
                  ),
                  const Icon(
                    LucideIcons.chevronRight,
                    size: 18,
                    color: ProductFormStyle.navy,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              OptionListRows(group: group, showHeader: true),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      group.required ? 'Required' : 'Optional',
                      style: AppTypography.helper.copyWith(
                        color: const Color(0xFF515568),
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      group.isAddon
                          ? 'Stock not tracked'
                          : '${group.stock} units in stock',
                      textAlign: TextAlign.end,
                      style: AppTypography.helper.copyWith(
                        color: ProductFormStyle.navy,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class OptionListRows extends StatelessWidget {
  const OptionListRows({
    super.key,
    required this.group,
    this.showHeader = false,
  });

  final ProductOptionGroupDraft group;
  final bool showHeader;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: ProductOptionsFields.rowBorder),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          if (showHeader)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  Expanded(flex: 3, child: Text('Option', style: _columnStyle)),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: Text(
                      'Price',
                      textAlign: TextAlign.end,
                      style: _columnStyle,
                    ),
                  ),
                  if (!group.isAddon) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'Stock',
                        textAlign: TextAlign.end,
                        style: _columnStyle,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          for (var i = 0; i < group.options.length; i++)
            _optionRow(group.options[i], first: i == 0 && !showHeader),
        ],
      ),
    );
  }

  TextStyle get _columnStyle => AppTypography.helper.copyWith(
    color: const Color(0xFF515568),
    fontSize: 12,
  );

  Widget _optionRow(ProductOptionDraft option, {required bool first}) {
    final name = option.name.text.trim();
    final price = ProductOptionGroupDraft.moneyLabel(option.price.text);
    final stock = int.tryParse(option.stock.text.trim()) ?? 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        border: first
            ? null
            : const Border(
                top: BorderSide(color: ProductOptionsFields.rowBorder),
              ),
      ),
      child: showHeader
          ? Row(
              key: ValueKey('option-summary-row-$name'),
              children: [
                Expanded(
                  flex: 3,
                  child: Row(
                    children: [
                      if (option.image.isNotEmpty) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: SizedBox.square(
                            dimension: 30,
                            child: OptionImageThumb(option: option),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.helper.copyWith(
                            color: ProductFormStyle.navy,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: Text(
                    group.isAddon ? '+\u20b1$price' : '\u20b1$price',
                    textAlign: TextAlign.end,
                    style: AppTypography.helper.copyWith(
                      color: ProductFormStyle.navy,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (!group.isAddon) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: Text(
                      stock <= 0 ? 'Out of stock' : '$stock left',
                      textAlign: TextAlign.end,
                      style: _columnStyle,
                    ),
                  ),
                ],
              ],
            )
          : Row(
              children: [
                if (option.image.isNotEmpty) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox.square(
                      dimension: 30,
                      child: OptionImageThumb(option: option),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.helper.copyWith(
                      color: ProductFormStyle.ink,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  group.isAddon ? '+\u20b1$price' : '\u20b1$price',
                  style: AppTypography.helper.copyWith(
                    color: ProductFormStyle.navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (!group.isAddon)
                  SizedBox(
                    width: 76,
                    child: Text(
                      stock <= 0 ? 'Out of stock' : '$stock left',
                      textAlign: TextAlign.right,
                      style: AppTypography.helper.copyWith(
                        color: ProductFormStyle.ink,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Both option types use the navy palette; wording distinguishes their selection rules.
class OptionGroupBadge extends StatelessWidget {
  const OptionGroupBadge({super.key, required this.group});

  final ProductOptionGroupDraft group;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: group.isAddon
          ? ProductOptionsFields.addonSurface
          : ProductOptionsFields.variantSurface,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      group.badgeLabel,
      style: AppTypography.helper.copyWith(
        color: group.isAddon
            ? ProductOptionsFields.addonInk
            : ProductFormStyle.navy,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// Shared option photo for the editor and saved-group summaries.
class OptionImageThumb extends StatelessWidget {
  const OptionImageThumb({super.key, required this.option});

  final ProductOptionDraft option;

  @override
  Widget build(BuildContext context) {
    final bytes = option.imageBytes;
    if (bytes != null) {
      return Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true);
    }
    return Image.network(
      option.image,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) =>
          const Icon(LucideIcons.image, size: 18, color: ProductFormStyle.navy),
    );
  }
}

/// Named option thumbnails, compact in Review and larger in the Photos step.
class OptionPhotosStrip extends StatelessWidget {
  const OptionPhotosStrip({
    super.key,
    required this.options,
    this.thumbnailSize = 44,
  });

  final List<ProductOptionDraft> options;
  final double thumbnailSize;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 8,
    children: [
      for (final option in options)
        SizedBox(
          width: thumbnailSize + (thumbnailSize > 44 ? 2 : 12),
          child: Column(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: ProductFormStyle.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: SizedBox.square(
                  dimension: thumbnailSize,
                  child: OptionImageThumb(option: option),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                option.name.text.trim().isEmpty
                    ? 'Option'
                    : option.name.text.trim(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypography.helper.copyWith(
                  color: ProductFormStyle.ink,
                  fontSize: thumbnailSize > 44 ? 12 : 11,
                ),
              ),
            ],
          ),
        ),
    ],
  );
}
