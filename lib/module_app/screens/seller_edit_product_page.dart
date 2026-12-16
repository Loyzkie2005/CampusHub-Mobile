import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_typography.dart';
import '../services/seller_application_service.dart';
import '../widgets/product_image.dart';
import '../widgets/seller/product_expiry_field.dart';
import '../widgets/seller/product_inventory_fields.dart';

/// Existing listing and date corrections. Inventory movements stay in Inventory.
class SellerEditProductPage extends StatefulWidget {
  const SellerEditProductPage({
    super.key,
    required this.product,
    required this.service,
    required this.id,
  });
  final Map<String, dynamic> product;
  final SellerApplicationService service;
  final int id;

  @override
  State<SellerEditProductPage> createState() => _SellerEditProductPageState();
}

class _ExpiryDraft {
  _ExpiryDraft(
    this.group,
    this.option,
    this.stock,
    this.threshold,
    this.original,
    this.extraPrice,
  );
  final String group, option;
  final int stock, threshold;
  final String? original;
  final double extraPrice;
  String? date;
  String? get value => changed ? date : original;
  bool changed = false;
}

class _SellerEditProductPageState extends State<SellerEditProductPage> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: _text('name'));
  late final _description = TextEditingController(text: _text('description'));
  late final _price = TextEditingController(text: _text('price'));
  late final _pickup = TextEditingController(text: _text('pickup_spot'));
  late final List<String> _images = (widget.product['images'] as List? ?? [])
      .whereType<String>()
      .where((s) => s.isNotEmpty)
      .toList();
  late final List<_ExpiryDraft> _pools = _readPools();
  int _cover = 0;
  bool _busy = false, _dirty = false, _allowPop = false;
  String? _error;
  String _text(String key) => '${widget.product[key] ?? ''}';
  bool get _perishable =>
      widget.product['is_perishable'] == true ||
      const [
        'Meals',
        'Snacks',
        'Desserts',
        'Beverages',
        'Rice Meals',
        'Combo Meals',
        'Breakfast',
      ].contains(_text('category'));
  bool get _bundle => _text('product_type') == 'bundle';
  bool get _fifo => _text('inventory_method') == 'fifo';
  bool get _canEditDates => _perishable && !_bundle && !_fifo;
  String? _date(dynamic raw) => raw is String && raw.isNotEmpty ? raw : null;
  int _int(dynamic raw) => int.tryParse('$raw') ?? 0;

  List<_ExpiryDraft> _readPools() {
    final result = <_ExpiryDraft>[];
    for (final group
        in (widget.product['customization_options'] as List? ?? [])
            .whereType<Map>()) {
      for (final opt in (group['options'] as List? ?? []).whereType<Map>()) {
        if (!opt.containsKey('stock')) continue;
        result.add(
          _ExpiryDraft(
            '${group['name']}',
            '${opt['name']}',
            _int(opt['stock']),
            _int(opt['low_stock_threshold']),
            _date(opt['expiry_date']),
            double.tryParse('${opt['extra_price']}') ?? 0,
          ),
        );
      }
    }
    if (result.isEmpty && !_bundle) {
      result.add(
        _ExpiryDraft(
          '',
          '',
          _int(widget.product['stock']),
          _int(widget.product['low_stock_threshold']),
          _date(widget.product['expiry_date']),
          0,
        ),
      );
    }
    return result;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _pickup.dispose();
    super.dispose();
  }

  void _changed() => setState(() {
    _dirty = true;
    _error = null;
  });

  ThemeData get _editorTheme => AppTypography.theme(
    ThemeData(
      brightness: Brightness.light,
      useMaterial3: true,
      colorScheme: const ColorScheme.light(
        primary: ProductFormStyle.navy,
        secondary: ProductFormStyle.gold,
        surface: Colors.white,
        onSurface: ProductFormStyle.navy,
        outline: ProductFormStyle.border,
      ),
      scaffoldBackgroundColor: Colors.white,
      dividerColor: ProductFormStyle.border,
      cardTheme: const CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: ProductFormStyle.navy,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ProductFormStyle.navy,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ProductFormStyle.navy,
          backgroundColor: Colors.white,
          side: const BorderSide(color: ProductFormStyle.navy),
          minimumSize: const Size(0, 48),
        ),
      ),
      datePickerTheme: const DatePickerThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
    ),
  );

  Future<void> _leave() async {
    if (_busy) return;
    if (_dirty) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (ctx) => Theme(
          data: _editorTheme,
          child: AlertDialog(
            title: const Text('Discard unsaved changes?'),
            content: const Text('Your unsaved product edits will be lost.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Keep editing'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Discard'),
              ),
            ],
          ),
        ),
      );
      if (discard != true || !mounted) return;
    }
    _finish(false);
  }

  void _finish(bool saved) {
    setState(() {
      _allowPop = true;
      _busy = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(saved);
    });
  }

  Future<void> _save() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    final edits = [
      for (final p in _pools)
        if (p.changed && p.value != p.original)
          {'group': p.group, 'option': p.option, 'expiry_date': p.value},
    ];
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.service.manageProduct(widget.id, {
        'action': 'edit',
        'name': _name.text.trim(),
        'description': _description.text.trim(),
        'price': _price.text.trim(),
        'pickup_spot': _pickup.text.trim(),
        if (_text('updated_at').isNotEmpty)
          'expected_updated_at': _text('updated_at'),
        if (edits.isNotEmpty) 'expiry_changes': edits,
        if (_cover != 0) 'cover_index': _cover,
      });
      if (mounted) _finish(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is SellerApplicationException
              ? e.message
              : 'Unable to save. Refresh My Products before retrying.';
        });
      }
    }
  }

  InputDecoration _decoration(String label) => InputDecoration(
    labelText: label,
    filled: true,
    fillColor: Colors.white,
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(ProductFormStyle.radius),
      borderSide: const BorderSide(color: ProductFormStyle.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(ProductFormStyle.radius),
      borderSide: const BorderSide(color: ProductFormStyle.navy, width: 1.5),
    ),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(ProductFormStyle.radius),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    int? limit,
    int lines = 1,
    String? Function(String?)? validator,
    bool numeric = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      controller: controller,
      enabled: !_busy,
      maxLength: limit,
      maxLines: lines,
      decoration: _decoration(label),
      onChanged: (_) => _changed(),
      validator: validator,
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : null,
    ),
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 12),
    child: Text(
      text,
      style: AppTypography.sectionTitle.copyWith(color: ProductFormStyle.navy),
    ),
  );

  Widget _photoSection() {
    final images = _images.isNotEmpty ? _images : [_text('image_url')];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading('Product Images'),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: 2,
            child: ProductImage(imageUrl: images[_cover], fit: BoxFit.contain),
          ),
        ),
        if (_images.length > 1) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _images.length; i++)
                Semantics(
                  button: true,
                  selected: i == _cover,
                  label: 'Photo ${i + 1}, select as cover',
                  child: InkWell(
                    key: ValueKey('edit-cover-$i'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: _busy
                        ? null
                        : () => setState(() {
                            _cover = i;
                            _dirty = true;
                          }),
                    child: Container(
                      width: 76,
                      height: 76,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: i == _cover
                              ? ProductFormStyle.navy
                              : ProductFormStyle.border,
                          width: i == _cover ? 2 : 1,
                        ),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: ProductImage(imageUrl: _images[i]),
                          ),
                          if (i == _cover)
                            const Align(
                              alignment: Alignment.bottomRight,
                              child: CircleAvatar(
                                radius: 11,
                                backgroundColor: ProductFormStyle.navy,
                                child: Icon(
                                  Icons.check,
                                  size: 15,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 6),
        const Text(
          'Select an existing cover photo. Upload and removal are not available in this editor.',
        ),
      ],
    );
  }

  Future<void> _pickDate(_ExpiryDraft pool) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final existing = DateTime.tryParse(pool.value ?? '');
    final selected = existing ?? today;
    final earliest = DateTime(1900);
    final latest = DateTime(today.year + 100, 12, 31);
    final date = await showDatePicker(
      context: context,
      initialDate: selected.isBefore(earliest) || selected.isAfter(latest)
          ? today
          : selected,
      firstDate: earliest,
      lastDate: latest,
      builder: (context, child) => Theme(data: _editorTheme, child: child!),
    );
    if (date == null || !mounted) return;
    setState(() {
      pool.date = ProductFormStyle.date(date);
      pool.changed = true;
      _dirty = true;
      _error = null;
    });
  }

  Widget _inventoryCard(_ExpiryDraft pool) {
    final expiry = DateTime.tryParse(pool.value ?? '');
    final today = DateUtils.dateOnly(DateTime.now());
    final expired =
        expiry != null && DateUtils.dateOnly(expiry).isBefore(today);
    final locked =
        pool.stock > 0 &&
        pool.original != null &&
        (DateTime.tryParse(pool.original!)?.isBefore(today) ?? false);
    final status = pool.stock <= 0
        ? 'Out of stock'
        : expired
        ? 'Expired'
        : _perishable && expiry == null
        ? 'No expiry recorded'
        : expiry != null && expiry.difference(today).inDays <= 7
        ? 'Expiring soon'
        : pool.stock <= pool.threshold
        ? 'Low stock'
        : 'In stock';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: ProductFormStyle.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    pool.option.isEmpty ? 'Stock' : pool.option,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Flexible(
                  child: Text(
                    status,
                    style: TextStyle(
                      fontSize: 12,
                      color: expired ? ProductFormStyle.error : null,
                    ),
                  ),
                ),
              ],
            ),
            if (pool.group.isNotEmpty) Text(pool.group),
            const SizedBox(height: 10),
            Text(
              'Stock quantity: ${pool.stock}   /   Low stock at: ${pool.threshold}',
            ),
            if (pool.option.isNotEmpty)
              Text(
                'Variant price: ₱${((double.tryParse(_price.text) ?? 0) + pool.extraPrice).toStringAsFixed(2)}',
              ),
            if (_canEditDates) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: ValueKey(
                  'seller-edit-expiry-${pool.group}-${pool.option}',
                ),
                onPressed: _busy || locked ? null : () => _pickDate(pool),
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  expiry == null
                      ? 'Select expiry date'
                      : ProductExpiryField.format(expiry),
                ),
              ),
              if (locked)
                const Text('Remove expired stock before assigning a new date.')
              else if (expiry != null)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          pool.date = null;
                          pool.changed = true;
                          _dirty = true;
                          _error = null;
                        }),
                  child: const Text('Clear expiry date'),
                ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: _editorTheme,
    child: PopScope<bool>(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          title: const Text('Edit Product'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Back',
            onPressed: _busy ? null : _leave,
          ),
        ),
        body: SafeArea(
          child: Form(
            key: _form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _photoSection(),
                  const Divider(height: 30),
                  _heading('Product Information'),
                  _field(
                    _name,
                    'Product Name',
                    limit: 150,
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Enter product name.' : null,
                  ),
                  InputDecorator(
                    decoration: _decoration('Category'),
                    child: Text(_text('category')),
                  ),
                  const SizedBox(height: 14),
                  _field(_description, 'Description', limit: 10000, lines: 3),
                  _field(_pickup, 'Pickup Spot', limit: 180),
                  const Divider(height: 20),
                  _heading('Pricing & Inventory'),
                  _field(
                    _price,
                    'Price',
                    numeric: true,
                    validator: (v) {
                      final raw = (v ?? '').trim();
                      final amount = double.tryParse(raw);
                      return amount == null ||
                              !amount.isFinite ||
                              amount <= 0 ||
                              !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(raw)
                          ? 'Enter a valid positive price.'
                          : null;
                    },
                  ),
                  if (_bundle)
                    const Text(
                      'Bundle availability is derived from its components.',
                    )
                  else if (_fifo)
                    const Text(
                      'Batch quantities and expiry dates belong to individual stock batches. Use Inventory to manage stock.',
                    )
                  else ...[
                    if (_pools.any((p) => p.option.isNotEmpty))
                      _heading('Variants & Add-ons'),
                    for (final pool in _pools) _inventoryCard(pool),
                    const Text(
                      'Stock quantities and variant structure are managed separately. For expired stock, remove the old stock before recording fresh inventory.',
                    ),
                  ],
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(
                        _error!,
                        style: TextStyle(color: ProductFormStyle.error),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : _leave,
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    key: const ValueKey('seller-listing-confirm'),
                    onPressed: _busy ? null : _save,
                    child: Text(_busy ? 'Saving...' : 'Save Changes'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
