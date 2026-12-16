import 'package:campushub/module_app/theme/app_typography.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../models/product_item.dart';
import '../services/product_service.dart';
import '../services/seller_application_service.dart';
import '../widgets/common/success_burst.dart';
import '../widgets/product_image.dart';
import '../widgets/seller/product_inventory_fields.dart';
import '../widgets/seller/product_options_fields.dart';
import '../widgets/seller/product_option_group_sheet.dart';
import '../widgets/seller/product_expiry_field.dart';
import '../widgets/seller/product_step_timeline.dart';
import '../widgets/seller/product_tag_input.dart';
import '../widgets/seller/product_upload_icon.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/seller_add_product_page_controllers.dart';

/// Five retained draft steps; ownership and approval remain enforced by Django.
enum ProductSubmissionDestination { products, home }

class SellerAddProductPage extends StatefulWidget {
  const SellerAddProductPage({
    super.key,
    required this.categories,
    this.defaultPickupSpot = '',
    this.service = const SellerApplicationService(),
  });

  final List<String> categories;

  /// Seller's default pickup spot from Django (blank until set).
  final String defaultPickupSpot;

  /// Saves the seller default when it is first set from the submit sheet.
  final SellerApplicationService service;

  @override
  State<SellerAddProductPage> createState() => _SellerAddProductPageState();
}

class _SellerAddProductPageState extends State<SellerAddProductPage> {
  late final SellerAddProductPageController _screen =
      SellerAddProductPageController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<SellerAddProductPageController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );

  static const _maxImageBytes = 5 * 1024 * 1024;
  static const _maxImages = 6;
  static const _line = ProductFormStyle.border;
  static const _muted = ProductFormStyle.muted;
  final _form = GlobalKey<FormState>();
  final _categoryLink = LayerLink();
  final _scroll = ScrollController();

  final _name = TextEditingController();
  final _description = TextEditingController();
  final _tags = TextEditingController();
  final _tagEntry = TextEditingController();
  final _price = TextEditingController();
  final _quantity = TextEditingController();
  // Prefilled with the backend default (CAMPUSHUB_LOW_STOCK_THRESHOLD = 5).
  final _lowStockThreshold = TextEditingController(text: '5');

  Timer? _reviewPoll;

  final _agreeKey = GlobalKey();
  late final TapGestureRecognizer _guidelinesTap = TapGestureRecognizer()
    ..onTap = _openSellerGuidelines;

  late final TextEditingController _pickupSpotField = TextEditingController(
    text: _screen._pickupSpot.isNotEmpty
        ? _screen._pickupSpot
        : _screen._defaultPickupSpot,
  );

  /// The current Details value (including unsaved typing).
  String get _effectivePickupSpot => _pickupSpotField.text.trim();

  bool get _busy => _screen._submitting || _screen._picking;
  int get _imageCount => _screen._selectedImages.whereType<String>().length;
  bool get _perishable => ProductItem.isPerishableCategory(_screen._category);
  bool get _hasVariants => _screen._optionGroups.any((group) => !group.isAddon);
  int get _variantStock =>
      _screen._optionGroups.fold(0, (total, group) => total + group.stock);

  double get _fromPrice {
    final base = double.tryParse(_price.text.trim()) ?? 0;
    var from = base;
    for (final group in _screen._optionGroups.where(
      (g) => g.required && g.options.isNotEmpty,
    )) {
      final lowest = group.options
          .map((o) => double.tryParse(o.price.text.trim()) ?? 0)
          .reduce(math.min);
      from += group.isAddon ? lowest : lowest - base;
    }
    return from;
  }

  int get _totalStock => _hasVariants
      ? _variantStock
      : _screen._inventoryMethod == 'fifo'
      ? _batchTotal
      : int.tryParse(_quantity.text.trim()) ?? 0;
  String? get _optionsIssue {
    final names = <String>{};
    for (final group in _screen._optionGroups) {
      if (!names.add(group.name.text.trim().toLowerCase())) {
        return 'Group names must be unique.';
      }
      final issue = group.issue(double.tryParse(_price.text) ?? 0);
      if (issue != null) return issue;
    }
    if (_variantStock > ProductFormStyle.maxQuantity) {
      return 'Combined variant stock exceeds the supported inventory limit.';
    }
    return null;
  }

  void _acceptNewOptionGroup(ProductOptionGroupDraft group) {
    if (!group.isAddon && _screen._inventoryMethod == 'fifo') {
      _screen._inventoryMethod = 'simple';
      _screen._methodNote =
          'Restock-date tracking is off for products with variants.';
    }
    _screen._optionGroups.add(group);
  }

  Future<void> _openOptionGroup({
    bool? isAddon,
    ProductOptionGroupDraft? existing,
  }) async {
    if (_busy) return;
    final threshold = int.tryParse(_lowStockThreshold.text) ?? 5;
    final draft = existing == null
        ? ProductOptionGroupDraft(
            isAddon: isAddon!,
            basePrice: _price.text.trim(),
            threshold: threshold,
          )
        : ProductOptionGroupDraft.copyOf(existing);
    final result = await showProductOptionGroupSheet(
      context,
      draft: draft,
      isNew: existing == null,
      basePrice: _price.text.trim(),
      threshold: threshold,
      pickImage: _pickOptionImage,
      otherNames: {
        for (final group in _screen._optionGroups)
          if (!identical(group, existing)) group.name.text.trim().toLowerCase(),
      },
    );
    if (!mounted) {
      draft.dispose();
      return;
    }
    if (result == null) {
      _screen._removedOptionGroups.add(
        draft,
      ); // disposed with the page, like removed groups today
      return;
    }
    String? priceNote;
    _screen.change(() {
      if (result.deleted) {
        _screen._removedOptionGroups.add(draft);
        if (existing != null) {
          _screen._removedOptionGroups.add(existing);
          _screen._optionGroups.remove(existing);
        }
        if (!_hasVariants) _screen._methodNote = null;
      } else {
        if (existing == null) {
          _acceptNewOptionGroup(draft);
        } else {
          _screen._optionGroups[_screen._optionGroups.indexOf(existing)] =
              draft;
          _screen._removedOptionGroups.add(existing);
        }
        priceNote = _syncStartingPrice(draft);
      }
      _screen._submitError = null;
    });
    if (priceNote != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(priceNote!),
          backgroundColor: ProductFormStyle.navy,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// Lower the starting price to the saved group's cheapest option and shift
  /// other variant groups equally so their additional prices stay unchanged.
  String? _syncStartingPrice(ProductOptionGroupDraft saved) {
    if (saved.isAddon || saved.options.isEmpty) return null;
    final base = double.tryParse(_price.text.trim()) ?? 0;
    final lowest = saved.options
        .map((option) => double.tryParse(option.price.text.trim()) ?? base)
        .reduce(math.min);
    if (lowest >= base) return null;
    final delta = base - lowest;
    for (final group in _screen._optionGroups) {
      if (group.isAddon || identical(group, saved)) continue;
      for (final option in group.options) {
        final price = double.tryParse(option.price.text.trim()) ?? base;
        option.price.text = (price - delta).toStringAsFixed(2);
      }
    }
    _price.text = lowest.toStringAsFixed(2);
    return 'Selling price changed to \u20b1${lowest.toStringAsFixed(2)}, the cheapest option.';
  }

  int get _batchTotal => _screen._batches.fold(0, (sum, batch) {
    final value = int.tryParse(batch.quantity.text.trim());
    return sum + (value != null && value > 0 ? value : 0);
  });
  List<String> get _orderedImages => [
    if (_screen._primaryImage != null &&
        _screen._selectedImages[_screen._primaryImage!] != null)
      _screen._selectedImages[_screen._primaryImage!]!,
    for (var i = 0; i < _screen._selectedImages.length; i++)
      if (i != _screen._primaryImage && _screen._selectedImages[i] != null)
        _screen._selectedImages[i]!,
  ];

  @override
  void dispose() {
    _screen.onDelete();
    _reviewPoll?.cancel();
    _guidelinesTap.dispose();
    for (final group in [
      ..._screen._optionGroups,
      ..._screen._removedOptionGroups,
    ]) {
      group.dispose();
    }
    _scroll.dispose();
    for (final batch in [..._screen._batches, ..._screen._removedBatches]) {
      batch.dispose();
    }
    for (final controller in [
      _name,
      _description,
      _tags,
      _tagEntry,
      _price,
      _quantity,
      _lowStockThreshold,
      _pickupSpotField,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _required(String? value, String label) =>
      (value ?? '').trim().isEmpty ? '$label is required.' : null;

  String? _validatePrice(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Selling price is required.';
    final amount = double.tryParse(text);
    if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(text) ||
        amount == null ||
        !amount.isFinite ||
        amount <= 0) {
      return 'Please enter a valid selling price.';
    }
    return null;
  }

  String? _validateStock(String? value) {
    return ProductFormStyle.quantity(value);
  }

  String? _validateLowStockThreshold(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Low stock threshold is required.';
    final parsed = int.tryParse(text);
    if (!RegExp(r'^\d+$').hasMatch(text) ||
        parsed == null ||
        parsed < 0 ||
        parsed > ProductFormStyle.maxQuantity) {
      return 'Enter a whole-number threshold of 0 or more.';
    }
    return null;
  }

  String? _imageMime(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 255 &&
        bytes[1] == 216 &&
        bytes[2] == 255) {
      return 'image/jpeg';
    }
    if (bytes.length >= 8 &&
        base64Encode(bytes.sublist(0, 8)) == 'iVBORw0KGgo=') {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == 'RIFF' &&
        ascii.decode(bytes.sublist(8, 12), allowInvalid: true) == 'WEBP') {
      return 'image/webp';
    }
    if (bytes.length >= 6 &&
        [
          'GIF87a',
          'GIF89a',
        ].contains(ascii.decode(bytes.sublist(0, 6), allowInvalid: true))) {
      return 'image/gif';
    }
    return null;
  }

  Future<String> _readImage(XFile file) async {
    if (await file.length() > _maxImageBytes) {
      throw const FormatException('Choose an image no larger than 5 MB.');
    }
    final bytes = await file.readAsBytes();
    final mime = _imageMime(bytes);
    if (bytes.isEmpty || bytes.length > _maxImageBytes || mime == null) {
      throw const FormatException(
        'This file is not a readable image. Choose another photo.',
      );
    }
    ui.Codec? codec;
    ui.Image? image;
    try {
      try {
        codec = await ui.instantiateImageCodec(bytes);
        image = (await codec.getNextFrame()).image;
      } catch (_) {
        throw const FormatException(
          'This file is not a readable image. Choose another photo.',
        );
      }
      if (image.width * image.height > 20000000) {
        throw const FormatException(
          'Choose an image smaller than 20 megapixels.',
        );
      }
    } finally {
      image?.dispose();
      codec?.dispose();
    }
    return 'data:$mime;base64,${base64Encode(bytes)}';
  }

  /// One photo per option. Reuse product photo format/size validation.
  Future<String?> _pickOptionImage() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 80,
      requestFullMetadata: false,
    );
    if (file == null) return null;
    return _readImage(file);
  }

  Future<ImageSource?> _chooseImageSource() {
    return showModalBottomSheet<ImageSource>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      barrierColor: Colors.black45,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          key: const ValueKey('product-photo-source-sheet'),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFC9CCDC),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Add Product Photos',
                      key: const ValueKey('product-photo-source-title'),
                      style: AppTypography.sectionTitle.copyWith(
                        color: ProductFormStyle.navy,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('product-photo-source-close'),
                    tooltip: 'Close',
                    color: ProductFormStyle.navy,
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: const Icon(LucideIcons.x, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _photoSourceTile(
                sheetContext,
                key: const ValueKey('product-photo-source-camera'),
                icon: LucideIcons.camera,
                title: 'Take Photo',
                description: 'Use your device camera',
                source: ImageSource.camera,
              ),
              const SizedBox(height: 4),
              _photoSourceTile(
                sheetContext,
                key: const ValueKey('product-photo-source-gallery'),
                icon: LucideIcons.image,
                title: 'Choose from Gallery',
                description: 'Select existing photos',
                source: ImageSource.gallery,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _photoSourceTile(
    BuildContext sheetContext, {
    required Key key,
    required IconData icon,
    required String title,
    required String description,
    required ImageSource source,
  }) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      key: key,
      borderRadius: BorderRadius.circular(12),
      splashColor: const Color(0x141A1851),
      highlightColor: const Color(0x0A1A1851),
      onTap: () => Navigator.of(sheetContext).pop(source),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFEEF0F8),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: ProductFormStyle.navy, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.cardTitle.copyWith(
                      color: ProductFormStyle.navy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: AppTypography.helper.copyWith(
                      color: const Color(0xFF515568),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              LucideIcons.chevronRight,
              color: ProductFormStyle.navy,
              size: 18,
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _pickImages({int? slot}) async {
    if (_busy) return;
    final remaining = _maxImages - _imageCount;
    if (slot == null && remaining == 0) return;
    final source = await _chooseImageSource();
    if (source == null || !mounted || _busy) return;
    _screen.change(() {
      _screen._picking = true;
      _screen._imageError = null;
    });
    try {
      final picker = ImagePicker();
      final List<XFile> files;
      if (source == ImageSource.camera || slot != null || remaining == 1) {
        final file = await picker.pickImage(
          source: source,
          maxWidth: 1280,
          maxHeight: 1280,
          imageQuality: 85,
          requestFullMetadata: false,
        );
        files = file == null ? [] : [file];
      } else {
        files = await picker.pickMultiImage(
          maxWidth: 1280,
          maxHeight: 1280,
          imageQuality: 85,
          requestFullMetadata: false,
          limit: remaining,
        );
      }
      if (files.isEmpty || !mounted) return;
      if (files.length > (slot == null ? remaining : 1)) {
        throw const FormatException(
          'You can upload up to 6 images. Select fewer images.',
        );
      }
      // Validate the whole batch before changing any existing slot.
      final images = <String>[];
      for (final file in files) {
        images.add(await _readImage(file));
      }
      if (mounted) {
        _screen.change(() {
          if (slot != null) {
            _screen._selectedImages[slot] = images.single;
          } else {
            final emptySlots = [
              for (var i = 0; i < _maxImages; i++)
                if (_screen._selectedImages[i] == null) i,
            ];
            for (var i = 0; i < images.length; i++) {
              _screen._selectedImages[emptySlots[i]] = images[i];
            }
          }
          _screen._primaryImage ??= _screen._selectedImages.indexWhere(
            (image) => image != null,
          );
        });
      }
    } catch (failure, stack) {
      debugPrint('Product photo picking failed: $failure');
      debugPrintStack(stackTrace: stack);
      if (mounted) {
        _screen.change(
          () => _screen._imageError = failure is FormatException
              ? failure.message
              : 'Unable to open this image. Try another photo.',
        );
      }
    } finally {
      if (mounted) _screen.change(() => _screen._picking = false);
    }
  }

  Widget _categoryField(List<String> categories) => FormField<String>(
    initialValue: _screen._category,
    validator: (_) =>
        _screen._category == null ? 'Category is required.' : null,
    builder: (state) => LayoutBuilder(
      builder: (context, constraints) => MenuAnchor(
        layerLink: _categoryLink,
        alignmentOffset: const Offset(0, 4),
        consumeOutsideTap: true,
        crossAxisUnconstrained: false,
        style: MenuStyle(
          alignment: AlignmentDirectional.bottomStart,
          backgroundColor: const WidgetStatePropertyAll(Colors.white),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.white),
          elevation: const WidgetStatePropertyAll(2),
          minimumSize: WidgetStatePropertyAll(Size(constraints.maxWidth, 0)),
          maximumSize: WidgetStatePropertyAll(Size(constraints.maxWidth, 320)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(vertical: 8),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: _line),
            ),
          ),
        ),
        menuChildren: [
          for (final category in categories)
            MenuItemButton(
              onPressed: () {
                _screen.change(() {
                  _screen._category = category;
                  if (!_perishable) {
                    _screen._expiry = null;
                    for (final batch in _screen._batches) {
                      batch.expiryDate = null;
                    }
                  }
                  if (!_perishable && _screen._inventoryMethod == 'fifo') {
                    final total = _batchTotal;
                    _screen._inventoryMethod = 'simple';
                    if (total > 0) _quantity.text = '$total';
                    _screen._methodNote =
                        'Restock-date tracking is for food items only.';
                  }
                });
                state.didChange(category);
              },
              style: MenuItemButton.styleFrom(
                minimumSize: Size(constraints.maxWidth, 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                foregroundColor: ProductFormStyle.navy,
                textStyle: AppTypography.input.copyWith(
                  fontWeight: category == _screen._category
                      ? FontWeight.w600
                      : FontWeight.w400,
                ),
              ),
              child: Text(category),
            ),
        ],
        builder: (context, controller, child) => InkWell(
          key: const ValueKey('product-category'),
          borderRadius: BorderRadius.circular(12),
          onTap: _busy || categories.isEmpty
              ? null
              : () {
                  FocusScope.of(context).unfocus();
                  if (controller.isOpen) {
                    controller.close();
                  } else {
                    controller.open();
                  }
                },
          child: InputDecorator(
            isEmpty: _screen._category == null,
            decoration: _decoration('Select product category').copyWith(
              errorText: state.errorText,
              enabled: !_busy && categories.isNotEmpty,
              suffixIcon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: ProductFormStyle.navy,
              ),
            ),
            child: Text(
              _screen._category ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.input.copyWith(color: ProductFormStyle.navy),
            ),
          ),
        ),
      ),
    ),
  );
  bool _validInventoryTotal() {
    if (_screen._inventoryMethod != 'fifo' ||
        (_screen._batches.isNotEmpty &&
            _batchTotal <= ProductFormStyle.maxQuantity)) {
      return true;
    }
    _screen.change(
      () => _screen._submitError =
          'Add at least one batch and keep total stock at 2,147,483,647 or less.',
    );
    return false;
  }

  void _changeStep(int step) {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    Tooltip.dismissAllToolTips();
    _screen.change(() {
      _screen._step = step;
      _screen._submitted = false;
      _screen._submitError = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
    });
  }

  void _back() {
    if (_busy) return;
    if (_screen._step > 0) {
      _changeStep(_screen._step - 1);
    } else {
      Navigator.of(context).pop();
    }
  }

  void _continue() {
    if (_busy || _screen._step == 4) return;
    if (_screen._step == 3 && _imageCount == 0) {
      _screen.change(
        () =>
            _screen._imageError = 'Add at least one product photo to continue.',
      );
      return;
    }
    if (_screen._step == 0) ProductTagInput.commit(_tags, _tagEntry);
    _screen.change(() => _screen._submitted = true);
    final formIsValid = _form.currentState!.validate();
    if (_screen._step == 0 && _pickupSpotField.text.trim().isEmpty) return;
    if (!formIsValid) return;
    if (_screen._step == 2) {
      String? note;
      _screen.change(() {
        for (final group
            in _screen._optionGroups
                .where((group) => !group.isAddon)
                .toList()) {
          note = _syncStartingPrice(group) ?? note;
        }
        _screen._submitError = null;
      });
      if (note != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(note!),
            backgroundColor: ProductFormStyle.navy,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
    if (_screen._step == 2 && _optionsIssue != null) {
      _screen.change(() => _screen._submitError = _optionsIssue);
      return;
    }
    if (_screen._step == 1 && !_validInventoryTotal()) return;
    _changeStep(_screen._step + 1);
  }

  (int, String)? _draftIssue() {
    if (_required(_name.text, 'Product name') != null ||
        _name.text.characters.length > 150 ||
        _screen._category == null ||
        !widget.categories.contains(_screen._category) ||
        _required(_description.text, 'Description') != null) {
      return (0, 'Check the required product information before submitting.');
    }
    if (_pickupSpotField.text.trim().isEmpty) return (0, 'Enter a pickup spot');
    final priceError = _validatePrice(_price.text);
    if (priceError != null) return (1, priceError);
    final thresholdError = _validateLowStockThreshold(_lowStockThreshold.text);
    if (thresholdError != null) return (1, thresholdError);
    if (_screen._inventoryMethod == 'simple') {
      final error =
          (_hasVariants ? null : _validateStock(_quantity.text)) ??
          (_perishable ? ProductFormStyle.expiryDate(_screen._expiry) : null);
      if (error != null) return (1, error);
    } else if (_screen._inventoryMethod == 'fifo') {
      if (_screen._batches.isEmpty ||
          _screen._batches.length > 100 ||
          _batchTotal > ProductFormStyle.maxQuantity) {
        return (
          1,
          'Add valid batches and keep total stock at 2,147,483,647 or less.',
        );
      }
      for (var i = 0; i < _screen._batches.length; i++) {
        final batch = _screen._batches[i];
        final error =
            ProductFormStyle.quantity(batch.quantity.text, positive: true) ??
            ProductFormStyle.receivedDate(batch.receivedAt) ??
            ProductFormStyle.unitCost(batch.unitCost.text) ??
            (_perishable
                ? ProductFormStyle.expiryDate(batch.expiryDate)
                : null);
        if (error != null) return (1, 'Batch ${i + 1}: $error');
      }
    } else {
      return (1, 'Select a valid stock method.');
    }
    if (_optionsIssue != null) return (2, _optionsIssue!);
    if (_imageCount == 0) {
      return (3, 'Please add at least one product photo.');
    }
    return null;
  }

  void _setAgreed(bool value) => _screen.change(() {
    _screen._agreed = value;
    if (value) _screen._agreeError = false;
  });

  Future<void> _openSellerGuidelines() async {
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) {
        const rules = [
          'Sell only items allowed on campus. No prohibited, illegal, or unsafe items.',
          'Use your own accurate photos, prices, and descriptions.',
          'Food must be fresh, safely prepared, and labeled with its expiry.',
          'Payment is cash on pickup or campus meet-up only.',
          'Keep your stock updated and respond to buyers on time.',
          'Administrators may reject, archive, or remove products that break these rules.',
        ];
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Seller Guidelines',
                  style: AppTypography.sectionTitle.copyWith(
                    color: ProductFormStyle.navy,
                  ),
                ),
                const SizedBox(height: 12),
                for (final rule in rules)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.only(top: 7, right: 10),
                          decoration: const BoxDecoration(
                            color: ProductFormStyle.navy,
                            shape: BoxShape.circle,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            rule,
                            style: AppTypography.helper.copyWith(
                              color: ProductFormStyle.ink,
                              fontSize: 13,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const ValueKey('seller-guidelines-got-it'),
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    style: FilledButton.styleFrom(
                      backgroundColor: ProductFormStyle.navy,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Got It'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _submit() async {
    if (_busy || _screen._step != 4 || _screen._submittedProduct != null) {
      return;
    }
    if (!_screen._agreed) {
      _screen.change(() => _screen._agreeError = true);
      final agreeContext = _agreeKey.currentContext;
      if (agreeContext != null) {
        Scrollable.ensureVisible(
          agreeContext,
          alignment: 0.8,
          duration: const Duration(milliseconds: 250),
        );
      }
      return;
    }
    _screen.change(() {
      for (final group
          in _screen._optionGroups.where((group) => !group.isAddon).toList()) {
        _syncStartingPrice(group);
      }
      _screen._submitError = null;
    });
    final issue = _draftIssue();
    if (issue != null) {
      _changeStep(issue.$1);
      _screen.change(() {
        _screen._submitted = true;
        _screen._submitError = issue.$2;
        if (issue.$1 == 3) _screen._imageError = issue.$2;
      });
      return;
    }
    _screen.change(() => _screen._submitted = true);
    if (!_validInventoryTotal()) return;
    FocusScope.of(context).unfocus();
    final spot = _pickupSpotField.text.trim();
    // The first product's typed spot becomes the seller default.
    final String? newDefault = _screen._defaultPickupSpot.isEmpty ? spot : null;
    _screen.change(() {
      _screen._submitting = true;
      _screen._submitError = null;
    });
    try {
      if (newDefault != null) {
        final stored = await widget.service.setDefaultPickupSpot(newDefault);
        if (!mounted) return;
        _screen.change(() => _screen._defaultPickupSpot = stored);
      }
      final thresholdText = _lowStockThreshold.text.trim();
      final product = await ProductService.submitProduct(
        // Blank (or the default itself) means "follow the seller default".
        pickupSpot: spot == _screen._defaultPickupSpot ? '' : spot,
        name: _name.text.trim(),
        price: _price.text.trim(),
        category: _screen._category!,
        stock: _totalStock,
        customizationOptions: [
          for (final group in _screen._optionGroups)
            group.toJson(
              double.parse(_price.text),
              expiryDate: _perishable && _screen._expiry != null
                  ? ProductFormStyle.date(_screen._expiry!)
                  : null,
            ),
        ],
        inventoryMethod: _screen._inventoryMethod,
        initialBatches: _screen._inventoryMethod == 'fifo'
            ? _screen._batches
                  .map((batch) => batch.toJson(includeExpiry: _perishable))
                  .toList()
            : null,
        lowStockThreshold: thresholdText.isNotEmpty
            ? int.tryParse(thresholdText)
            : null,
        tags: _tags.text.trim().isNotEmpty ? _tags.text.trim() : null,
        description: _description.text.trim(),
        expiryDate:
            _screen._inventoryMethod == 'simple' &&
                _perishable &&
                _screen._expiry != null
            ? '${_screen._expiry!.year}-${_screen._expiry!.month.toString().padLeft(2, '0')}-${_screen._expiry!.day.toString().padLeft(2, '0')}'
            : null,
        images: _orderedImages,
      );
      if (!mounted) return;
      final price = num.tryParse('${product['price']}');
      if (product['id'] is! int ||
          (product['id'] as int) <= 0 ||
          product['name'] is! String ||
          (product['name'] as String).trim().isEmpty ||
          product['category'] is! String ||
          (product['category'] as String).trim().isEmpty ||
          price == null ||
          !price.isFinite ||
          price <= 0 ||
          ![
            'pending',
            'approved',
            'rejected',
            'archived',
          ].contains(product['approval_status'])) {
        throw const SellerApplicationException(
          'Unable to confirm the submitted product details. Check My Products before trying again.',
        );
      }
      _screen.change(() {
        _screen._submittedProduct = Map<String, dynamic>.unmodifiable(product);
        _screen._submittedAt = DateTime.now();
        _screen._submitting = false;
      });
      if (product['approval_status'] == 'pending') _startReviewWatch();
    } catch (failure) {
      if (mounted) {
        _screen.change(
          () => _screen._submitError = failure is SellerApplicationException
              ? failure.message
              : 'Unable to confirm submission. Check My Products before trying again.',
        );
      }
    } finally {
      if (mounted) _screen.change(() => _screen._submitting = false);
    }
  }

  void _startReviewWatch() {
    _reviewPoll?.cancel();
    _screen._reviewPolls = 0;
    _reviewPoll = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _checkReview(),
    );
  }

  Future<void> _checkReview() async {
    final current = _screen._submittedProduct;
    if (!mounted ||
        current == null ||
        current['approval_status'] != 'pending' ||
        ++_screen._reviewPolls > 120) {
      _reviewPoll?.cancel(); // stop after a decision or 10 minutes
      return;
    }
    if (_screen._checkingReview) return;
    _screen._checkingReview = true;
    try {
      final rows = await widget.service.products();
      final fresh = rows.firstWhere(
        (row) => '${row['id']}' == '${current['id']}',
        orElse: () => const <String, dynamic>{},
      );
      final status = fresh['approval_status'];
      if (!mounted ||
          status is! String ||
          status == current['approval_status']) {
        return;
      }
      _reviewPoll?.cancel();
      _screen.change(
        () => _screen._submittedProduct = Map<String, dynamic>.unmodifiable({
          ...current,
          'approval_status': status,
          'rejection_reason': fresh['rejection_reason'] ?? '',
        }),
      );
    } catch (_) {
      // Network hiccup: keep polling quietly.
    } finally {
      _screen._checkingReview = false;
    }
  }

  Widget _submissionConfirmation(Map<String, dynamic> product) {
    final s = product['approval_status'];
    final status = switch (s) {
      'pending' => 'Pending Approval',
      'approved' => 'Published',
      'rejected' => 'Restricted',
      'archived' => 'Archived',
      _ => 'Status unavailable',
    };
    final (pillBg, pillFg) = switch (s) {
      'approved' => (const Color(0xFFE1F5EE), const Color(0xFF085041)),
      'rejected' => (const Color(0xFFFAECE7), const Color(0xFF712B13)),
      _ => (const Color(0xFFEEF0F8), ProductFormStyle.navy),
    };
    // The confirmed API payload carries normalized option groups. Do not
    // infer the published price or variant status from the editable draft.
    final groups = product['customization_options'];
    final hasConfirmedVariants =
        groups is List &&
        groups.any(
          (group) =>
              group is Map &&
              group['selection'] == 'single' &&
              group['options'] is List &&
              (group['options'] as List).isNotEmpty,
        );
    final images = product['images'];
    final cover = images is List && images.isNotEmpty && images.first is String
        ? images.first as String
        : product['image_url'] is String
        ? product['image_url'] as String
        : '';
    void leave(ProductSubmissionDestination destination) {
      if (!mounted || _screen._leavingConfirmation) return;
      _screen._leavingConfirmation = true;
      _reviewPoll?.cancel();
      Navigator.of(context).pop(destination);
    }

    return Theme(
      data: AppTypography.theme(
        Theme.of(context).copyWith(
          textTheme: Theme.of(context).textTheme.apply(
            bodyColor: ProductFormStyle.navy,
            displayColor: ProductFormStyle.navy,
          ),
          colorScheme: const ColorScheme.light(
            primary: ProductFormStyle.navy,
            secondary: ProductFormStyle.gold,
            surface: Colors.white,
            onSurface: ProductFormStyle.navy,
          ),
        ),
      ),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) leave(ProductSubmissionDestination.home);
        },
        child: Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    key: const ValueKey('submitted-content-viewport'),
                    builder: (context, constraints) => SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 32, 16, 16),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: Column(
                            key: const ValueKey(
                              'submitted-confirmation-content',
                            ),
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(
                                child: switch (s) {
                                  'rejected' => Container(
                                    width: 72,
                                    height: 72,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF993C1D),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.edit_outlined,
                                      size: 32,
                                      color: Colors.white,
                                    ),
                                  ),
                                  'approved' => const SuccessBurst(
                                    key: ValueKey('approved-burst'),
                                    size: 112,
                                    semanticLabel: 'Product published',
                                  ),
                                  _ => const SuccessBurst(
                                    size: 112,
                                    semanticLabel: 'Product submitted',
                                  ),
                                },
                              ),
                              const SizedBox(height: 16),
                              Semantics(
                                header: true,
                                liveRegion: true,
                                child: Text(
                                  switch (s) {
                                    'approved' => 'Product Published!',
                                    'rejected' => 'Changes Needed',
                                    _ => 'Product Submitted!',
                                  },
                                  textAlign: TextAlign.center,
                                  style: AppTypography.screenHeader.copyWith(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w600,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                switch (s) {
                                  'approved' =>
                                    'Your product has been published to the marketplace.',
                                  'rejected' =>
                                    "Your product wasn't approved yet. Open My Products to see why.",
                                  'pending' =>
                                    "Your product has been sent for review. You'll be notified once it's approved.",
                                  _ =>
                                    'Your product submission was confirmed. Its current status is shown below.',
                                },
                                textAlign: TextAlign.center,
                                style: AppTypography.helper.copyWith(
                                  color: const Color(0xFF515568),
                                  fontSize: 14,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: pillBg,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (s == 'approved')
                                        Icon(
                                          LucideIcons.checkCircle,
                                          size: 16,
                                          color: pillFg,
                                        )
                                      else
                                        Container(
                                          width: 7,
                                          height: 7,
                                          decoration: BoxDecoration(
                                            color: pillFg,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          status,
                                          style: AppTypography.progress
                                              .copyWith(
                                                color: pillFg,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Container(
                                key: const ValueKey(
                                  'submitted-product-summary',
                                ),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  border: Border.all(color: _line),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: SizedBox.square(
                                        dimension: 80,
                                        child: ProductImage(
                                          key: const ValueKey(
                                            'submitted-product-cover',
                                          ),
                                          imageUrl: cover,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            product['name'] as String,
                                            style: AppTypography.cardTitle
                                                .copyWith(fontSize: 16),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            product['category'] as String,
                                            style: AppTypography.helper
                                                .copyWith(
                                                  color: const Color(
                                                    0xFF515568,
                                                  ),
                                                ),
                                          ),
                                          const SizedBox(height: 6),
                                          if (hasConfirmedVariants)
                                            Text(
                                              'Starting Price',
                                              style: AppTypography.helper
                                                  .copyWith(
                                                    color: const Color(
                                                      0xFF515568,
                                                    ),
                                                    fontSize: 12,
                                                  ),
                                            ),
                                          Text(
                                            '\u20b1${num.parse('${product['price']}').toStringAsFixed(2)}',
                                            style: AppTypography.cardTitle
                                                .copyWith(
                                                  fontSize: 18,
                                                  color: ProductFormStyle.navy,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (s == 'approved') ...[
                                const SizedBox(height: 24),
                                Text(
                                  'What happens next?',
                                  style: AppTypography.sectionTitle.copyWith(
                                    fontSize: 16,
                                    color: ProductFormStyle.navy,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                for (final (icon, message) in const [
                                  (
                                    LucideIcons.shoppingBag,
                                    'Receive orders when stock and listing eligibility requirements are met.',
                                  ),
                                  (
                                    LucideIcons.package,
                                    'Manage prices and inventory in My Products.',
                                  ),
                                  (
                                    LucideIcons.clipboardList,
                                    'Track and fulfill incoming orders.',
                                  ),
                                ])
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 32,
                                          height: 32,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFEEF0F8),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Icon(
                                            icon,
                                            color: ProductFormStyle.navy,
                                            size: 18,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            message,
                                            style: AppTypography.helper
                                                .copyWith(
                                                  color: const Color(
                                                    0xFF515568,
                                                  ),
                                                  fontSize: 14,
                                                  height: 1.5,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                              if (const {
                                'pending',
                                'rejected',
                              }.contains(s)) ...[
                                const SizedBox(height: 16),
                                _approvalTimeline(context, s as String),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          // Equal action heights without shrinking accessibility text.
                          var actionHeight = 52.0;
                          for (final label in const [
                            'View My Products',
                            'Back to Home',
                          ]) {
                            final painter =
                                TextPainter(
                                  text: TextSpan(
                                    text: label,
                                    style: AppTypography.button,
                                  ),
                                  textDirection: Directionality.of(context),
                                  textScaler: MediaQuery.textScalerOf(context),
                                )..layout(
                                  maxWidth: math.max(
                                    0.0,
                                    constraints.maxWidth - 28,
                                  ),
                                );
                            actionHeight = math.max(
                              actionHeight,
                              painter.height.ceilToDouble() + 24,
                            );
                            painter.dispose();
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              FilledButton(
                                key: const ValueKey('submitted-view-products'),
                                onPressed: () => leave(
                                  ProductSubmissionDestination.products,
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: ProductFormStyle.navy,
                                  foregroundColor: Colors.white,
                                  minimumSize: Size(0, actionHeight),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  textStyle: AppTypography.button,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text(
                                  'View My Products',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton(
                                key: const ValueKey('submitted-back-home'),
                                onPressed: () =>
                                    leave(ProductSubmissionDestination.home),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: ProductFormStyle.navy,
                                  backgroundColor: Colors.white,
                                  side: const BorderSide(
                                    color: ProductFormStyle.navy,
                                  ),
                                  minimumSize: Size(0, actionHeight),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  textStyle: AppTypography.button,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text(
                                  'Back to Home',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _approvalTimeline(BuildContext context, String status) {
    final at = _screen._submittedAt ?? DateTime.now();
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(at),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    Widget step({
      required String title,
      required String subtitle,
      required int state,
      String? badge,
      bool last = false,
    }) {
      final Widget dot = switch (state) {
        0 => Container(
          width: 20,
          height: 20,
          decoration: const BoxDecoration(
            color: ProductFormStyle.gold,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.check,
            size: 12,
            color: ProductFormStyle.navy,
          ),
        ),
        1 => Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: ProductFormStyle.gold, width: 2),
          ),
          child: Center(
            child: Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: ProductFormStyle.gold,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
        3 => Container(
          width: 20,
          height: 20,
          decoration: const BoxDecoration(
            color: Color(0xFF993C1D),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.priority_high, size: 12, color: Colors.white),
        ),
        _ => Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: _line, width: 1.5),
          ),
        ),
      };
      final textColor = state == 2 ? _muted : ProductFormStyle.ink;
      final titleColor = state == 2 ? _muted : ProductFormStyle.navy;
      final isLiveBadge = badge == 'Live';
      final badgeBg = isLiveBadge
          ? const Color(0xFFE1F5EE)
          : const Color(0xFFEEF0F8);
      final badgeFg = isLiveBadge
          ? const Color(0xFF085041)
          : ProductFormStyle.navy;
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 22,
              child: Column(
                children: [
                  dot,
                  if (!last)
                    Expanded(
                      child: Container(
                        width: 2,
                        margin: const EdgeInsets.symmetric(vertical: 2),
                        color: ProductFormStyle.navy,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: last ? 0 : 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          title,
                          style: AppTypography.fieldLabel.copyWith(
                            color: titleColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (badge != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              badge,
                              style: AppTypography.helper.copyWith(
                                color: badgeFg,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTypography.helper.copyWith(
                        color: textColor,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final decided = status != 'pending';
    return Container(
      key: const ValueKey('submitted-approval-timeline'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'What happens next',
            style: AppTypography.cardTitle.copyWith(
              color: ProductFormStyle.navy,
            ),
          ),
          const SizedBox(height: 12),
          step(title: 'Submitted', subtitle: 'Today, $time', state: 0),
          step(
            title: decided ? 'Reviewed' : 'Pending review',
            subtitle: decided
                ? 'Checked by an administrator.'
                : 'An administrator is checking your product.',
            state: decided ? 0 : 1,
            badge: decided ? null : 'In progress',
          ),
          status == 'rejected'
              ? step(
                  title: 'Not approved',
                  subtitle:
                      'Open My Products to see why, then edit and resubmit.',
                  state: 3,
                  last: true,
                )
              : step(
                  title: 'Approved',
                  subtitle: status == 'approved'
                      ? 'Your product is now live in the marketplace.'
                      : 'Your product goes live in the marketplace.',
                  state: status == 'approved' ? 0 : 2,
                  last: true,
                ),
          if (!decided) ...[
            const SizedBox(height: 10),
            Text(
              "If changes are needed, you'll see the reason in My Products.",
              style: AppTypography.helper.copyWith(color: ProductFormStyle.ink),
            ),
          ],
        ],
      ),
    );
  }

  Widget _progress() => Semantics(
    liveRegion: true,
    label: 'Step ${_screen._step + 1} of 5',
    child: ProductStepTimeline(
      current: _screen._step,
      bookingStyle: true,
      labels: const ['Details', 'Price & Stock', 'Options', 'Photos', 'Review'],
      onTap: _busy
          ? null
          : (step) {
              if (step < _screen._step) _changeStep(step);
            },
    ),
  );

  Widget _reviewValue(
    String label,
    String value, {
    bool prominent = false,
    bool emphasize = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.helper.copyWith(color: const Color(0xFF515568)),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style:
              (prominent
                      ? AppTypography.screenHeader
                      : AppTypography.fieldLabel)
                  .copyWith(
                    color: ProductFormStyle.navy,
                    height: 1.45,
                    fontWeight: emphasize ? FontWeight.w600 : null,
                  ),
        ),
      ],
    ),
  );

  /// Review card: Edit returns to the appropriate existing step.
  Widget _reviewGroup(String title, int step, List<Widget> children) =>
      Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: _line),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final heading = Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: AppTypography.cardTitle.copyWith(
                      fontSize: 16,
                      color: ProductFormStyle.navy,
                    ),
                  ),
                );
                final edit = TextButton(
                  key: ValueKey('review-edit-$step'),
                  onPressed: _busy ? null : () => _changeStep(step),
                  style: TextButton.styleFrom(
                    foregroundColor: ProductFormStyle.navy,
                    minimumSize: const Size(48, 48),
                    textStyle: AppTypography.fieldLabel,
                    padding: EdgeInsets.zero,
                    alignment: AlignmentDirectional.centerEnd,
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  child: Semantics(
                    label: 'Edit $title',
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Edit'),
                        SizedBox(width: 4),
                        Icon(LucideIcons.chevronRight, size: 16),
                      ],
                    ),
                  ),
                );
                return Row(
                  children: [
                    Expanded(child: heading),
                    const SizedBox(width: 8),
                    edit,
                  ],
                );
              },
            ),
            const SizedBox(height: 4),
            ...children,
          ],
        ),
      );

  Widget _reviewDetails(List<Widget> details) => LayoutBuilder(
    builder: (context, constraints) {
      final columns =
          constraints.maxWidth >=
              300 * MediaQuery.textScalerOf(context).scale(1)
          ? 2
          : 1;
      final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
      return Wrap(
        spacing: 12,
        runSpacing: 4,
        children: [
          for (final detail in details) SizedBox(width: width, child: detail),
        ],
      );
    },
  );

  Widget _reviewNotice({
    required String title,
    required String message,
    required IconData icon,
    required Color background,
    bool fullWidthBody = false,
    Key? key,
  }) => Container(
    key: key,
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(12),
    ),
    child: fullWidthBody
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 20, color: ProductFormStyle.navy),
                  const SizedBox(width: 8),
                  Expanded(child: Text(title, style: AppTypography.cardTitle)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: AppTypography.helper.copyWith(color: _muted),
              ),
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: ProductFormStyle.navy),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTypography.cardTitle),
                    const SizedBox(height: 4),
                    Text(
                      message,
                      style: AppTypography.helper.copyWith(
                        color: ProductFormStyle.navy,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
  );

  Widget _review() {
    final total = _totalStock;
    final threshold = int.tryParse(_lowStockThreshold.text.trim());
    final tags = ProductTagInput.values(_tags);
    final images = _orderedImages;
    final optionPhotos = _screen._optionGroups
        .expand((g) => g.options)
        .where((o) => o.image.isNotEmpty)
        .toList();
    final sellingPrice = double.tryParse(_price.text.trim()) ?? 0;
    final showBuyersSee =
        _screen._optionGroups.isNotEmpty &&
        (_fromPrice - sellingPrice).abs() > 0.009;
    return _section('Review', [
      Text(
        'Check your product before publishing.',
        style: AppTypography.helper.copyWith(color: _muted),
      ),
      const SizedBox(height: 12),
      _reviewGroup('Details', 0, [
        _reviewValue('Product Name', _name.text.trim(), emphasize: true),
        _reviewDetails([
          _reviewValue('Category', _screen._category ?? ''),
          _reviewValue(
            'Pickup Spot',
            _effectivePickupSpot.isEmpty ? 'Not set' : _effectivePickupSpot,
          ),
        ]),
        _reviewValue('Description', _description.text.trim()),
        if (tags.isNotEmpty) ...[
          Text('Tags', style: AppTypography.helper.copyWith(color: _muted)),
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (context, constraints) => Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final tag in tags)
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                    child: Chip(
                      key: ValueKey('review-tag-$tag'),
                      label: Text(
                        tag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      labelStyle: AppTypography.helper.copyWith(
                        color: ProductFormStyle.navy,
                      ),
                      backgroundColor: ProductFormStyle.selectedSurface,
                      side: const BorderSide(color: _line),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      shape: const StadiumBorder(),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ]),
      _reviewGroup('Price & Stock', 1, [
        _reviewValue(
          _hasVariants ? 'Starting Price' : 'Selling Price',
          '₱${double.tryParse(_price.text.trim())?.toStringAsFixed(2) ?? _price.text.trim()}',
          prominent: true,
        ),
        if (showBuyersSee)
          _reviewValue('Buyers See', 'from ₱${_fromPrice.toStringAsFixed(2)}'),
        _reviewDetails([
          _reviewValue(
            'Stock Method',
            _hasVariants
                ? 'Variant Stock'
                : _screen._inventoryMethod == 'fifo'
                ? 'Track by restock date'
                : 'Standard Stock',
          ),
          _reviewValue(
            _hasVariants ? 'Total Variant Stock' : 'Available Stock',
            '$total units',
          ),
          _reviewValue('Low Stock Threshold', _lowStockThreshold.text.trim()),
          if (!_hasVariants && _screen._inventoryMethod == 'fifo')
            _reviewValue('Number of Batches', '${_screen._batches.length}'),
          _reviewValue(
            'Expiry Date',
            _screen._inventoryMethod == 'simple' &&
                    _perishable &&
                    _screen._expiry != null
                ? ProductExpiryField.format(_screen._expiry!)
                : 'None',
          ),
        ]),
        if (!_hasVariants && _screen._inventoryMethod == 'fifo')
          Material(
            type: MaterialType.transparency,
            child: ExpansionTile(
              key: const ValueKey('review-batches'),
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              title: const Text(
                'Batch Details',
                style: AppTypography.fieldLabel,
              ),
              children: [
                for (var i = 0; i < _screen._batches.length; i++)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: _reviewValue(
                      'Batch ${i + 1}',
                      '${_screen._batches[i].quantity.text.trim()} units · ${_screen._batches[i].receivedAt == null ? 'Date not selected' : ProductExpiryField.format(_screen._batches[i].receivedAt!)}'
                          '${_screen._batches[i].unitCost.text.trim().isEmpty ? '' : ' · Unit cost ₱${_screen._batches[i].unitCost.text.trim()}'}'
                          '${!_perishable || _screen._batches[i].expiryDate == null ? '' : ' · Expiry ${ProductExpiryField.format(_screen._batches[i].expiryDate!)}'}',
                    ),
                  ),
              ],
            ),
          ),
        if (threshold != null && total <= threshold) ...[
          const SizedBox(height: 4),
          _reviewNotice(
            key: const ValueKey('review-low-stock-notice'),
            title: 'Low Stock Notice',
            message:
                'Your available stock is already at or below your low-stock alert level.',
            icon: Icons.warning_amber_rounded,
            background: ProductFormStyle.gold.withValues(alpha: .12),
          ),
        ],
      ]),
      _reviewGroup('Options', 2, [
        if (_screen._optionGroups.isEmpty)
          Text(
            'No variants or add-ons',
            style: AppTypography.helper.copyWith(color: _muted),
          )
        else
          for (var i = 0; i < _screen._optionGroups.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _screen._optionGroups[i].name.text.trim(),
                  style: AppTypography.cardTitle.copyWith(
                    color: ProductFormStyle.navy,
                  ),
                ),
                OptionGroupBadge(group: _screen._optionGroups[i]),
              ],
            ),
            const SizedBox(height: 8),
            OptionListRows(group: _screen._optionGroups[i], showHeader: true),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    _screen._optionGroups[i].required ? 'Required' : 'Optional',
                    style: AppTypography.helper.copyWith(
                      color: const Color(0xFF515568),
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _screen._optionGroups[i].isAddon
                        ? 'Stock not tracked'
                        : '${_screen._optionGroups[i].stock} units in stock',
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
      ]),
      _reviewGroup('Product Photos', 3, [
        Text(
          '${images.length} of 6 photos',
          style: AppTypography.helper.copyWith(color: _muted),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns =
                constraints.maxWidth >=
                    280 * MediaQuery.textScalerOf(context).scale(1)
                ? 3
                : 2;
            final size = (constraints.maxWidth - (columns - 1) * 8) / columns;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < images.length; i++)
                  Semantics(
                    key: ValueKey('review-photo-card-$i'),
                    image: true,
                    label: i == 0
                        ? 'Cover product image'
                        : 'Product image ${i + 1}',
                    child: ExcludeSemantics(
                      child: SizedBox.square(
                        dimension: size,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: ProductImage(
                                  key: ValueKey('review-product-image-$i'),
                                  imageUrl: images[i],
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            if (i == 0)
                              Positioned(
                                left: 6,
                                bottom: 6,
                                child: Container(
                                  constraints: BoxConstraints(
                                    maxWidth: size - 12,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: _line),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'Cover',
                                      style: AppTypography.helper.copyWith(
                                        color: ProductFormStyle.navy,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (optionPhotos.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Option Photos (${optionPhotos.length})',
            style: AppTypography.fieldLabel.copyWith(
              color: ProductFormStyle.navy,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          OptionPhotosStrip(options: optionPhotos, thumbnailSize: 68),
        ],
      ]),
      _reviewNotice(
        key: const ValueKey('review-product-approval'),
        title: 'Product Publishing',
        message:
            "Your product will be published after successful validation. Marketplace rules still apply.",
        icon: Icons.verified_user_outlined,
        background: ProductFormStyle.selectedSurface,
        fullWidthBody: true,
      ),
      const SizedBox(height: 12),
      KeyedSubtree(
        key: _agreeKey,
        child: Container(
          key: const ValueKey('review-agree'),
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(ProductFormStyle.radius),
            border: Border.all(
              color: _screen._agreeError
                  ? const Color(0xFFB42318)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                key: const ValueKey('review-agree-checkbox'),
                value: _screen._agreed,
                activeColor: ProductFormStyle.navy,
                checkColor: Colors.white,
                shape: const CircleBorder(),
                materialTapTargetSize: MaterialTapTargetSize.padded,
                side: const BorderSide(color: Color(0xFF9CA3AF), width: 1.5),
                onChanged: _busy ? null : (value) => _setAgreed(value ?? false),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _busy ? null : () => _setAgreed(!_screen._agreed),
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: math.max(
                        0.0,
                        (48 -
                                MediaQuery.textScalerOf(context).scale(14) *
                                    1.45) /
                            2,
                      ),
                    ),
                    child: Text.rich(
                      TextSpan(
                        style: AppTypography.helper.copyWith(
                          color: ProductFormStyle.ink,
                          fontSize: 14,
                          height: 1.45,
                        ),
                        children: [
                          const TextSpan(
                            text:
                                'I confirm that the product details are accurate and comply with the ',
                          ),
                          TextSpan(
                            text: 'Seller Guidelines',
                            style: AppTypography.helper.copyWith(
                              color: ProductFormStyle.navy,
                              fontSize: 14,
                              height: 1.45,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                            ),
                            recognizer: _guidelinesTap,
                          ),
                          const TextSpan(text: '.'),
                          const TextSpan(
                            text: ' *',
                            style: TextStyle(color: Color(0xFFB42318)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      if (_screen._agreeError)
        Padding(
          padding: const EdgeInsets.only(top: 4, left: 12),
          child: Text(
            'Please confirm before submitting.',
            style: AppTypography.helper.copyWith(
              color: const Color(0xFFB42318),
            ),
          ),
        ),
    ]);
  }

  Widget _navigation(bool categoriesAvailable) {
    final primary = SizedBox(
      width: double.infinity,
      child: FilledButton(
        key: ValueKey(
          _screen._step == 4 ? 'submit-product' : 'continue-product',
        ),
        onPressed: _busy || !categoriesAvailable
            ? null
            : (_screen._step == 4 ? _submit : _continue),
        style: FilledButton.styleFrom(
          backgroundColor: ProductFormStyle.navy,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: _screen._step == 4
              ? AppTypography.button.copyWith(fontSize: 15)
              : AppTypography.button,
        ),
        child: _screen._submitting
            ? Semantics(
                label: 'Publishing product',
                child: const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
              )
            : Text(
                _screen._step == 4
                    ? 'Publish Product'
                    : _screen._step == 2 && _screen._optionGroups.isEmpty
                    ? 'Skip'
                    : 'Continue',
                textAlign: TextAlign.center,
              ),
      ),
    );
    return primary;
  }

  static final _detailsInputStyle = AppTypography.input.copyWith(
    color: ProductFormStyle.navy,
    letterSpacing: 0,
    fontVariations: const [FontVariation('wght', 400)],
  );

  InputDecoration _decoration(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: AppTypography.placeholder.copyWith(
      color: const Color(0xFF515568),
      letterSpacing: 0,
      fontVariations: const [FontVariation('wght', 400)],
    ),
    helperStyle: AppTypography.helper.copyWith(color: const Color(0xFF515568)),
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: _line),
    ),
    focusedBorder: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
      borderSide: BorderSide(width: 1.8, color: ProductFormStyle.navy),
    ),
    errorStyle: AppTypography.error.copyWith(color: ProductFormStyle.error),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: ProductFormStyle.error),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: ProductFormStyle.error, width: 1.8),
    ),
    errorMaxLines: 3,
  );

  Widget _label(String label, Widget field, {Widget? labelAction}) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (labelAction == null)
          ProductFieldLabel(label, requiredColor: ProductFormStyle.error)
        else
          Row(
            children: [
              Flexible(
                child: ProductFieldLabel(
                  label,
                  requiredColor: ProductFormStyle.error,
                ),
              ),
              const SizedBox(width: 4),
              labelAction,
            ],
          ),
        SizedBox(height: labelAction == null ? 8 : 0),
        Semantics(label: label, child: field),
      ],
    ),
  );
  Widget _section(String title, List<Widget> children, {Widget? trailing}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (trailing == null)
                Text(title, style: AppTypography.sectionTitle)
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(title, style: AppTypography.sectionTitle),
                    ),
                    const SizedBox(width: 8),
                    trailing,
                  ],
                ),
              const SizedBox(height: 16),
              ...children,
            ],
          ),
        ),
      );

  void _removeImage(int index) {
    if (_busy || _screen._selectedImages[index] == null) return;
    _screen.change(() {
      final remaining = [
        for (var i = 0; i < _maxImages; i++)
          if (i != index && _screen._selectedImages[i] != null) i,
      ];
      final cover = _screen._primaryImage == index
          ? (remaining.isEmpty ? null : remaining.first)
          : _screen._primaryImage;
      final images = [for (final i in remaining) _screen._selectedImages[i]];
      final coverIndex = remaining.indexOf(cover ?? -1);
      _screen._selectedImages.setAll(0, [
        ...images,
        ...List<String?>.filled(_maxImages - images.length, null),
      ]);
      _screen._primaryImage = coverIndex < 0 ? null : coverIndex;
      _screen._imageError = null;
    });
  }

  Widget _photoThumb(int index, {Key? key}) => ProductImage(
    key: key,
    imageUrl: _screen._selectedImages[index] ?? '',
    fit: BoxFit.cover,
  );

  Future<void> _showImageActions(int index) async {
    if (_busy || _screen._selectedImages[index] == null) return;
    final isCover = (_screen._primaryImage ?? 0) == index;
    final total = _imageCount;
    final action = await showModalBottomSheet<String>(
      context: _form.currentContext!,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (context) {
        Widget item(
          String value,
          IconData icon,
          String label, {
          String? sub,
          Key? key,
        }) => ListTile(
          key: key,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          leading: Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: Color(0xFFF1F2F8),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: ProductFormStyle.navy),
          ),
          title: Text(
            label,
            style: AppTypography.fieldLabel.copyWith(
              color: ProductFormStyle.navy,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: sub == null
              ? null
              : Text(
                  sub,
                  style: AppTypography.helper.copyWith(
                    color: ProductFormStyle.ink,
                  ),
                ),
          onTap: () => Navigator.of(context).pop(value),
        );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox.square(
                          dimension: 48,
                          child: _photoThumb(
                            index,
                            key: ValueKey('photo-sheet-thumb-$index'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Photo ${index + 1} of $total${isCover ? ' · Cover' : ''}',
                              style: AppTypography.cardTitle.copyWith(
                                color: ProductFormStyle.navy,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isCover
                                  ? 'This is the first photo buyers see.'
                                  : 'Choose what to do with this photo.',
                              style: AppTypography.helper.copyWith(
                                color: ProductFormStyle.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFE2E8F0)),
                const SizedBox(height: 4),
                if (!isCover && total > 1)
                  item(
                    'cover',
                    LucideIcons.star,
                    'Set as Cover',
                    sub: 'Shows first on your product card.',
                    key: ValueKey('primary-product-image-$index'),
                  ),
                item(
                  'replace',
                  LucideIcons.refreshCw,
                  'Replace Photo',
                  key: ValueKey('replace-product-image-$index'),
                ),
                item(
                  'remove',
                  LucideIcons.trash2,
                  'Remove Photo',
                  key: ValueKey('remove-product-image-sheet-$index'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: OutlinedButton(
                    key: ValueKey('cancel-product-image-$index'),
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ProductFormStyle.navy,
                      side: const BorderSide(color: ProductFormStyle.navy),
                      minimumSize: const Size(0, 46),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || _busy) return;
    if (action == 'cover') {
      _screen.change(() => _screen._primaryImage = index);
    } else if (action == 'replace') {
      await _pickImages(slot: index);
    } else if (action == 'remove') {
      _removeImage(index);
    }
  }

  Widget _imageSlot(int index, double size) {
    // Keep the remove target clear of the photo's center in compact 3-column grids.
    final removeTarget = size < ProductFormStyle.target * 2
        ? 32.0
        : ProductFormStyle.target;
    return SizedBox.square(
      key: ValueKey('product-image-slot-$index'),
      dimension: size,
      child: Stack(
        children: [
          Positioned.fill(
            child: Material(
              color: Colors.white,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(
                  color: _screen._primaryImage == index
                      ? ProductFormStyle.navy
                      : _line,
                  width: _screen._primaryImage == index ? 1.5 : 1,
                ),
              ),
              child: InkWell(
                onTap: _busy ? null : () => _showImageActions(index),
                child: Semantics(
                  button: true,
                  label:
                      'Photo ${index + 1}${_screen._primaryImage == index ? ', Cover' : ''}. Open photo options',
                  child: _photoThumb(
                    index,
                    key: ValueKey('product-image-preview-$index'),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: Semantics(
              label: 'Remove image ${index + 1}',
              button: true,
              child: IconButton(
                key: ValueKey('remove-product-image-$index'),
                constraints: BoxConstraints.tightFor(
                  width: removeTarget,
                  height: removeTarget,
                ),
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: _busy ? null : () => _removeImage(index),
                icon: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: _line),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    LucideIcons.x,
                    size: 16,
                    color: ProductFormStyle.navy,
                  ),
                ),
              ),
            ),
          ),
          if (_screen._primaryImage == index)
            Positioned(
              left: 6,
              bottom: 6,
              child: IgnorePointer(
                child: Container(
                  key: ValueKey('product-cover-$index'),
                  constraints: BoxConstraints(maxWidth: size - 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: _line),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Cover',
                      maxLines: 1,
                      style: AppTypography.helper.copyWith(
                        color: ProductFormStyle.navy,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // Option images already passed _readImage when chosen in Step 3.
  // Copy the validated draft data, not its option association.
  List<ProductOptionDraft> _reusableOptionPhotos(
    List<ProductOptionDraft> options,
  ) {
    final seen = _screen._selectedImages.whereType<String>().toSet();
    return [
      for (final option in options)
        if (option.image.startsWith('data:image/') && seen.add(option.image))
          option,
    ];
  }

  Future<void> _useOptionPhotos(List<ProductOptionDraft> options) async {
    if (_busy || _imageCount >= _maxImages) return;
    final candidates = _reusableOptionPhotos(options);
    if (candidates.isEmpty) return;
    final limit = _maxImages - _imageCount;
    final selected = <int>{};
    final chosen = await showModalBottomSheet<List<String>>(
      context: context,
      backgroundColor: Colors.white,
      barrierColor: Colors.black45,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, refresh) => SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Use Option Photos',
                        style: AppTypography.sectionTitle.copyWith(
                          color: ProductFormStyle.navy,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      key: const ValueKey('reuse-option-photos-close'),
                      color: ProductFormStyle.navy,
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(LucideIcons.x),
                    ),
                  ],
                ),
                Text(
                  'Select up to $limit photos to add to your product gallery.',
                  style: AppTypography.helper.copyWith(
                    color: const Color(0xFF515568),
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (var i = 0; i < candidates.length; i++)
                        CheckboxListTile(
                          key: ValueKey('reuse-option-photo-$i'),
                          contentPadding: EdgeInsets.zero,
                          activeColor: ProductFormStyle.navy,
                          checkColor: Colors.white,
                          value: selected.contains(i),
                          title: Text(
                            candidates[i].name.text.trim().isEmpty
                                ? 'Option'
                                : candidates[i].name.text.trim(),
                            style: AppTypography.fieldLabel.copyWith(
                              color: ProductFormStyle.navy,
                            ),
                          ),
                          secondary: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox.square(
                              dimension: 48,
                              child: OptionImageThumb(option: candidates[i]),
                            ),
                          ),
                          onChanged:
                              selected.contains(i) || selected.length < limit
                              ? (checked) => refresh(() {
                                  if (checked == true) {
                                    selected.add(i);
                                  } else {
                                    selected.remove(i);
                                  }
                                })
                              : null,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  key: const ValueKey('reuse-option-photos-confirm'),
                  onPressed: selected.isEmpty
                      ? null
                      : () => Navigator.pop(sheetContext, [
                          for (final i in selected) candidates[i].image,
                        ]),
                  style: FilledButton.styleFrom(
                    backgroundColor: ProductFormStyle.navy,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'Add ${selected.length} ${selected.length == 1 ? "Photo" : "Photos"}',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || _busy || chosen == null || chosen.isEmpty) return;
    _screen.change(() {
      final seen = _screen._selectedImages.whereType<String>().toSet();
      for (final image in chosen) {
        final slot = _screen._selectedImages.indexOf(null);
        if (slot < 0) break;
        if (seen.add(image)) _screen._selectedImages[slot] = image;
      }
      _screen._primaryImage ??= _screen._selectedImages.indexWhere(
        (image) => image != null,
      );
      _screen._imageError = null;
    });
  }

  Widget _compactPhotoAdd(double size) => SizedBox.square(
    dimension: size,
    child: OutlinedButton(
      key: const ValueKey('add-product-image'),
      onPressed: _busy ? null : _pickImages,
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        disabledBackgroundColor: Colors.white,
        foregroundColor: ProductFormStyle.navy,
        overlayColor: const Color(0x0F1A1851),
        padding: const EdgeInsets.all(6),
        side: const BorderSide(color: _line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.plus, size: 24),
            const SizedBox(height: 4),
            Text(
              _screen._picking ? 'Opening photos\u2026' : 'Add Photos',
              style: AppTypography.helper.copyWith(
                color: ProductFormStyle.navy,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _images() {
    final optionPhotos = _screen._optionGroups
        .expand((g) => g.options)
        .where((o) => o.image.isNotEmpty)
        .toList();
    return _section(
      'Product Photos',
      [
        Text(
          'The first photo is the cover on your product card.',
          style: AppTypography.helper.copyWith(color: const Color(0xFF515568)),
        ),
        const SizedBox(height: 12),
        if (_imageCount == 0)
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              key: const ValueKey('add-product-image'),
              onPressed: _busy || _imageCount == _maxImages
                  ? null
                  : _pickImages,
              style: OutlinedButton.styleFrom(
                textStyle: AppTypography.cardTitle,
                padding: const EdgeInsets.all(20),
                minimumSize: const Size(0, 112),
                backgroundColor: Colors.white,
                disabledBackgroundColor: Colors.white,
                overlayColor: ProductFormStyle.navy.withValues(alpha: .06),
                foregroundColor: ProductFormStyle.navy,
                disabledForegroundColor: ProductFormStyle.navy,
                side: const BorderSide(color: _line),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ProductFormStyle.radius),
                ),
              ),
              child: Column(
                children: [
                  const SizedBox.square(
                    key: ValueKey('product-upload-arrow'),
                    dimension: 58,
                    child: ColoredBox(
                      color: ProductFormStyle.navy,
                      child: Center(
                        child: IconTheme(
                          data: IconThemeData(color: Colors.white),
                          child: ProductUploadIcon(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _screen._picking
                        ? 'Opening photos…'
                        : _imageCount >= _maxImages
                        ? "You've added 6 photos"
                        : 'Add Product Photos',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Take a photo or choose from your gallery.',
                    textAlign: TextAlign.center,
                    style: AppTypography.helper.copyWith(
                      color: const Color(0xFF515568),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_imageCount > 0) ...[
          LayoutBuilder(
            builder: (context, constraints) {
              final size = (constraints.maxWidth - 16) / 3;
              return Wrap(
                key: const ValueKey('product-image-grid'),
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < _maxImages; i++)
                    if (_screen._selectedImages[i] != null) _imageSlot(i, size),
                  if (_imageCount < _maxImages) _compactPhotoAdd(size),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Text(
            'Tap a photo to set it as cover or replace it.',
            style: AppTypography.helper.copyWith(
              color: const Color(0xFF515568),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          'JPEG, PNG, WebP, GIF \u2022 Max 6 photos \u2022 5 MB each',
          style: AppTypography.helper.copyWith(color: const Color(0xFF515568)),
        ),
        if (optionPhotos.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            key: const ValueKey('option-photos-note'),
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: _line),
              borderRadius: BorderRadius.circular(ProductFormStyle.radius),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Option Photos (${optionPhotos.length})',
                        style: AppTypography.fieldLabel.copyWith(
                          color: ProductFormStyle.navy,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton(
                          key: const ValueKey('edit-option-photos'),
                          onPressed: _busy ? null : () => _changeStep(2),
                          style: TextButton.styleFrom(
                            foregroundColor: ProductFormStyle.navy,
                            textStyle: AppTypography.fieldLabel,
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(48, 48),
                            tapTargetSize: MaterialTapTargetSize.padded,
                            alignment: AlignmentDirectional.centerEnd,
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  'Edit Options',
                                  textAlign: TextAlign.end,
                                ),
                              ),
                              SizedBox(width: 4),
                              Icon(LucideIcons.chevronRight, size: 16),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                OptionPhotosStrip(options: optionPhotos, thumbnailSize: 68),
                const SizedBox(height: 8),
                Text(
                  'Option photos are separate from your product gallery.',
                  style: AppTypography.helper.copyWith(
                    color: const Color(0xFF515568),
                  ),
                ),
                if (_imageCount < _maxImages &&
                    _reusableOptionPhotos(optionPhotos).isNotEmpty) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const ValueKey('use-option-photos'),
                    onPressed: _busy
                        ? null
                        : () => _useOptionPhotos(optionPhotos),
                    icon: const Icon(LucideIcons.image, size: 18),
                    label: const Text('Use Option Photos'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ProductFormStyle.navy,
                      minimumSize: const Size(0, 48),
                      side: const BorderSide(color: ProductFormStyle.navy),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (_screen._imageError != null) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              _screen._imageError!,
              key: const ValueKey('product-image-error'),
              style: AppTypography.error.copyWith(
                color: ProductFormStyle.error,
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
      ],
      trailing: Semantics(
        liveRegion: true,
        excludeSemantics: true,
        label: '$_imageCount of $_maxImages product photos selected',
        child: Text(
          '$_imageCount of $_maxImages',
          key: const ValueKey('product-image-counter'),
          style: AppTypography.helper.copyWith(color: ProductFormStyle.navy),
        ),
      ),
    );
  }

  Widget _buildView(BuildContext context) {
    if (_screen._submittedProduct != null) {
      return _submissionConfirmation(_screen._submittedProduct!);
    }
    final original = Theme.of(context);
    final categories = widget.categories
        .where((item) => item.trim().isNotEmpty)
        .toSet()
        .toList();
    return Theme(
      data: AppTypography.theme(
        original.copyWith(
          scaffoldBackgroundColor: Colors.white,
          iconTheme: original.iconTheme.copyWith(
            color: ProductFormStyle.muted,
            opacity: 1,
          ),
          unselectedWidgetColor: ProductFormStyle.muted,
          textTheme: original.textTheme.apply(
            fontFamily: AppTypography.family,
            bodyColor: ProductFormStyle.navy,
            displayColor: ProductFormStyle.navy,
          ),
          colorScheme: original.colorScheme.copyWith(
            brightness: Brightness.light,
            primary: ProductFormStyle.navy,
            onPrimary: Colors.white,
            secondary: ProductFormStyle.gold,
            surface: Colors.white,
            onSurface: ProductFormStyle.navy,
            onSurfaceVariant: ProductFormStyle.muted,
            outline: ProductFormStyle.muted,
            outlineVariant: ProductFormStyle.border,
            error: ProductFormStyle.error,
            onError: Colors.white,
          ),
          textSelectionTheme: const TextSelectionThemeData(
            cursorColor: ProductFormStyle.navy,
            selectionHandleColor: ProductFormStyle.navy,
            selectionColor: Color(0x331A1851),
          ),
          tooltipTheme: const TooltipThemeData(
            triggerMode: TooltipTriggerMode.manual,
          ),
        ),
      ),
      child: PopScope(
        canPop: !_busy && _screen._step == 0,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && !_busy && _screen._step > 0) _back();
        },
        child: Scaffold(
          backgroundColor: Colors.white,
          resizeToAvoidBottomInset: true,
          appBar: AppBar(
            centerTitle: false,
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            foregroundColor: ProductFormStyle.navy,
            elevation: 0,
            scrolledUnderElevation: 0,
            title: Text(
              'Add Product',
              style: AppTypography.screenHeader.copyWith(
                color: ProductFormStyle.navy,
              ),
            ),
            leading: BackButton(onPressed: _busy ? null : _back),
          ),
          body: SafeArea(
            top: false,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Form(
                  key: _form,
                  autovalidateMode: _screen._submitted
                      ? AutovalidateMode.onUserInteraction
                      : AutovalidateMode.disabled,
                  child: Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          controller: _scroll,
                          key: const ValueKey('add-product-scroll'),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _progress(),
                              if (_screen._step == 0)
                                _section('Product Details', [
                                  _label(
                                    'Product Name *',
                                    TextFormField(
                                      key: const ValueKey('product-name'),
                                      controller: _name,
                                      enabled: !_busy,
                                      maxLength: 150,
                                      style: _detailsInputStyle,
                                      textCapitalization:
                                          TextCapitalization.sentences,
                                      textInputAction: TextInputAction.next,
                                      decoration: _decoration(
                                        'Enter product name',
                                      ).copyWith(counterText: ''),
                                      validator: (value) =>
                                          _required(value, 'Product name'),
                                    ),
                                  ),
                                  _label(
                                    'Category *',
                                    _categoryField(categories),
                                  ),
                                  if (categories.isEmpty)
                                    const Padding(
                                      padding: EdgeInsets.only(bottom: 16),
                                      child: Text(
                                        'No categories are available. Go back and reopen Add Product to retry.',
                                        style: TextStyle(fontSize: 13),
                                      ),
                                    ),
                                  _label(
                                    'Description *',
                                    TextFormField(
                                      key: const ValueKey(
                                        'product-description',
                                      ),
                                      controller: _description,
                                      enabled: !_busy,
                                      minLines: 3,
                                      maxLines: 5,
                                      style: _detailsInputStyle.copyWith(
                                        height: 1.45,
                                      ),
                                      keyboardType: TextInputType.multiline,
                                      decoration: _decoration(
                                        'Describe your product, including relevant details',
                                      ),
                                      validator: (value) =>
                                          _required(value, 'Description'),
                                    ),
                                  ),
                                  _label(
                                    'Tags (Optional)',
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        ProductTagInput(
                                          tags: _tags,
                                          entry: _tagEntry,
                                          enabled: !_busy,
                                          decoration: _decoration(
                                            'Enter product tags',
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 6,
                                          ),
                                          child: Text(
                                            'Press Enter or comma to add tags. Tags help buyers find your product.',
                                            style: AppTypography.helper
                                                .copyWith(
                                                  color: const Color(
                                                    0xFF515568,
                                                  ),
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  _label(
                                    'Pickup Spot *',
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        TextFormField(
                                          key: const ValueKey(
                                            'product-pickup-spot',
                                          ),
                                          controller: _pickupSpotField,
                                          enabled: !_busy,
                                          maxLength: 180,
                                          style: _detailsInputStyle,
                                          buildCounter:
                                              (
                                                _, {
                                                required currentLength,
                                                required isFocused,
                                                maxLength,
                                              }) => null,
                                          textInputAction: TextInputAction.done,
                                          decoration: _decoration(
                                            'Enter pickup location',
                                          ),
                                          validator: (value) =>
                                              (value ?? '').trim().isEmpty
                                              ? 'Enter a pickup spot'
                                              : null,
                                          onChanged: (value) {
                                            final spot = value.trim();
                                            _screen._pickupSpot =
                                                spot ==
                                                    _screen._defaultPickupSpot
                                                ? ''
                                                : spot;
                                          },
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 6,
                                          ),
                                          child: Text(
                                            _screen._defaultPickupSpot.isEmpty
                                                ? 'Buyers will collect orders here. This location will be saved as your default.'
                                                : 'Your default pickup location is filled in. You can change it for this product.',
                                            style: AppTypography.helper
                                                .copyWith(
                                                  color: const Color(
                                                    0xFF515568,
                                                  ),
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ]),
                              if (_screen._step == 1)
                                _section('Price & Stock', [
                                  _label(
                                    'Selling Price (₱) *',
                                    TextFormField(
                                      key: const ValueKey('product-price'),
                                      controller: _price,
                                      style: _detailsInputStyle,
                                      enabled: !_busy,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      textInputAction: TextInputAction.next,
                                      decoration: _decoration('0.00').copyWith(
                                        prefixText: '₱ ',
                                        prefixStyle: _detailsInputStyle,
                                      ),
                                      validator: _validatePrice,
                                    ),
                                  ),
                                  if (!_hasVariants)
                                    _label(
                                      'Stock Method',
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          ProductInventorySelector(
                                            key: const ValueKey(
                                              'product-inventory-method',
                                            ),
                                            value: _screen._inventoryMethod,
                                            allowRestockTracking: _perishable,
                                            onChanged: _busy
                                                ? null
                                                : (value) => _screen.change(() {
                                                    _screen._inventoryMethod =
                                                        value;
                                                    _screen._methodNote = null;
                                                    _screen._submitError = null;
                                                  }),
                                          ),
                                          if (_screen._methodNote != null)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                top: 4,
                                              ),
                                              child: Text(
                                                _screen._methodNote!,
                                                style: AppTypography.helper
                                                    .copyWith(
                                                      color:
                                                          ProductFormStyle.ink,
                                                    ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  if (_hasVariants) ...[
                                    Container(
                                      key: const ValueKey(
                                        'variant-stock-summary',
                                      ),
                                      width: double.infinity,
                                      padding: const EdgeInsets.fromLTRB(
                                        12,
                                        12,
                                        12,
                                        4,
                                      ),
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color: ProductFormStyle.border,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  'Total Variant Stock',
                                                  style: AppTypography
                                                      .fieldLabel
                                                      .copyWith(
                                                        color: ProductFormStyle
                                                            .navy,
                                                      ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  '$_variantStock units',
                                                  textAlign: TextAlign.end,
                                                  style: AppTypography.cardTitle
                                                      .copyWith(
                                                        color: ProductFormStyle
                                                            .navy,
                                                      ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            'Stock is managed individually for each variant.',
                                            style: AppTypography.helper
                                                .copyWith(
                                                  color: const Color(
                                                    0xFF515568,
                                                  ),
                                                ),
                                          ),
                                          Align(
                                            alignment: AlignmentDirectional
                                                .centerStart,
                                            child: TextButton(
                                              key: const ValueKey(
                                                'edit-variant-stock',
                                              ),
                                              onPressed: _busy
                                                  ? null
                                                  : _continue,
                                              style: TextButton.styleFrom(
                                                foregroundColor:
                                                    ProductFormStyle.navy,
                                                padding: EdgeInsets.zero,
                                                minimumSize: const Size(48, 48),
                                                tapTargetSize:
                                                    MaterialTapTargetSize
                                                        .padded,
                                                alignment: AlignmentDirectional
                                                    .centerStart,
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      'Edit Options',
                                                      style:
                                                          AppTypography.button,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  const Icon(
                                                    LucideIcons.chevronRight,
                                                    size: 16,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (_screen._methodNote != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: Text(
                                          _screen._methodNote!,
                                          style: AppTypography.helper.copyWith(
                                            color: ProductFormStyle.ink,
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 16),
                                  ] else if (_screen._inventoryMethod ==
                                      'simple')
                                    _label(
                                      'Available Stock *',
                                      TextFormField(
                                        key: const ValueKey('product-quantity'),
                                        controller: _quantity,
                                        style: _detailsInputStyle,
                                        enabled: !_busy,
                                        keyboardType: TextInputType.number,
                                        textInputAction: TextInputAction.next,
                                        decoration: _decoration(
                                          'Enter available stock',
                                        ),
                                        validator: _validateStock,
                                      ),
                                    )
                                  else ...[
                                    for (
                                      var i = 0;
                                      i < _screen._batches.length;
                                      i++
                                    )
                                      ProductBatchFields(
                                        key: ObjectKey(_screen._batches[i]),
                                        draft: _screen._batches[i],
                                        showExpiry: _perishable,
                                        number: i + 1,
                                        decoration: _decoration,
                                        enabled: !_busy,
                                        onChanged: () => _screen.change(() {}),
                                        onRemove: () => _screen.change(() {
                                          _screen._removedBatches.add(
                                            _screen._batches.removeAt(i),
                                          );
                                        }),
                                      ),
                                    OutlinedButton.icon(
                                      key: const ValueKey('add-product-batch'),
                                      onPressed:
                                          _busy ||
                                              _screen._batches.length >= 100
                                          ? null
                                          : () => _screen.change(
                                              () => _screen._batches.add(
                                                ProductBatchDraft(),
                                              ),
                                            ),
                                      icon: const Icon(
                                        LucideIcons.plus,
                                        size: 18,
                                      ),
                                      label: const Text('Add Another Batch'),
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(
                                          double.infinity,
                                          48,
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      child: Semantics(
                                        liveRegion: true,
                                        child: Text(
                                          'Total Available Stock: $_batchTotal units',
                                          key: const ValueKey('batch-total'),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (_screen._batches.isEmpty)
                                      const Padding(
                                        padding: EdgeInsets.only(bottom: 16),
                                        child: Text(
                                          'Add at least one batch before previewing or submitting.',
                                        ),
                                      ),
                                  ],
                                  _label(
                                    'Low Stock Threshold *',
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        TextFormField(
                                          key: const ValueKey(
                                            'product-low-stock-threshold',
                                          ),
                                          controller: _lowStockThreshold,
                                          style: _detailsInputStyle,
                                          enabled: !_busy,
                                          keyboardType: TextInputType.number,
                                          textInputAction: TextInputAction.done,
                                          decoration: _decoration(
                                            'Enter low stock threshold',
                                          ),
                                          validator: _validateLowStockThreshold,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Receive an alert when stock reaches this quantity or lower.',
                                          style: AppTypography.helper.copyWith(
                                            color: const Color(0xFF515568),
                                          ),
                                        ),
                                      ],
                                    ),
                                    labelAction: const ProductInventoryInfo(
                                      id: 'low-stock-threshold-info',
                                      contentKey:
                                          'low-stock-threshold-tooltip-content',
                                      title: 'Low Stock Threshold',
                                      message: ProductInventoryInfo
                                          .lowStockExplanation,
                                    ),
                                  ),
                                  if (_perishable &&
                                      _screen._inventoryMethod == 'simple')
                                    ProductExpiryField(
                                      id: 'product-expiry',
                                      value: _screen._expiry,
                                      enabled: !_busy,
                                      decoration: _decoration,
                                      onChanged: (value) => _screen.change(
                                        () => _screen._expiry = value,
                                      ),
                                    ),
                                ]),
                              if (_screen._step == 2)
                                _section('Options (Optional)', [
                                  ProductOptionsFields(
                                    groups: _screen._optionGroups,
                                    basePrice: _price.text.trim(),
                                    enabled: !_busy,
                                    onAdd: (isAddon) =>
                                        _openOptionGroup(isAddon: isAddon),
                                    onEdit: (group) =>
                                        _openOptionGroup(existing: group),
                                  ),
                                ]),
                              if (_screen._step == 3) _images(),
                              if (_screen._step == 4) _review(),
                              if (_screen._submitError != null)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  child: Semantics(
                                    liveRegion: true,
                                    child: Text(
                                      _screen._submitError!,
                                      key: const ValueKey(
                                        'product-submit-error',
                                      ),
                                      style: AppTypography.error.copyWith(
                                        color: ProductFormStyle.error,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        key: const ValueKey('product-form-navigation'),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        child: _navigation(categories.isNotEmpty),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
