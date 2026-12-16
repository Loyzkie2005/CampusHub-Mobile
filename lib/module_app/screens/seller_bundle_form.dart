import 'package:flutter/material.dart';
import 'dart:math';
import '../models/product_customization.dart';
import '../services/seller_application_service.dart';
import '../widgets/common/required_label.dart';
import '../widgets/profile/profile_widgets.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/seller_bundle_form_controllers.dart';

/// A recipe editor for the existing Product publishing workflow.
class SellerBundleForm extends StatefulWidget {
  const SellerBundleForm({
    super.key,
    required this.pairId,
    required this.products,
    required this.service,
    this.source = 'live',
    this.revision,
    this.suggestedPrice,
  });
  final String pairId;
  final List<Map<String, dynamic>> products;
  final SellerApplicationService service;
  final String source;
  final String? revision;
  final String? suggestedPrice;
  @override
  State<SellerBundleForm> createState() => _SellerBundleFormState();
}

class _SellerBundleFormState extends State<SellerBundleForm> {
  late final SellerBundleFormController _screen = SellerBundleFormController(
    () => widget,
  );

  @override
  Widget build(BuildContext context) => GetBuilder<SellerBundleFormController>(
    init: _screen,
    global: false,
    autoRemove: false,
    builder: (_) => _buildView(context),
  );

  static String _newSubmissionKey() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  final form = GlobalKey<FormState>();
  late final name = TextEditingController(
    text: widget.products.map((p) => p['name']).join(' + '),
  );
  late final price = TextEditingController(text: widget.suggestedPrice ?? '');
  final notes = TextEditingController();
  late final quantities = [
    for (final _ in widget.products) TextEditingController(text: '1'),
  ];

  @override
  void dispose() {
    _screen.onDelete();
    for (final controller in [name, price, notes, ...quantities]) {
      controller.dispose();
    }
    super.dispose();
  }

  List<ProductCustomizationGroup> groups(Map<String, dynamic> product) =>
      ProductCustomizationConfig.fromJson(product).groups;

  Future<void> submit() async {
    if (_screen.saving || !form.currentState!.validate()) return;
    _screen.change(() {
      _screen.saving = true;
      _screen.error = null;
    });
    try {
      final components = <Map<String, dynamic>>[];
      for (var i = 0; i < widget.products.length; i++) {
        final product = widget.products[i];
        components.add({
          'product_id': product['id'],
          'required_quantity': int.parse(quantities[i].text),
          'selections': [
            for (final group in groups(product))
              for (final option
                  in _screen.selections['${product['id']}:${group.name}'] ??
                      <String>{})
                {'group': group.name, 'option': option},
          ],
        });
      }
      await widget.service.createProduct({
        'name': name.text.trim(),
        'price': price.text.trim(),
        'category': _screen.category,
        'description': notes.text.trim(),
        'product_type': 'bundle',
        'suggestion_id': widget.pairId,
        'suggestion_source': widget.source,
        'submission_key': _screen.submissionKey,
        if (widget.revision != null) 'suggestion_revision': widget.revision,
        'bundle_components': components,
      });
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (failure) {
      if (mounted) {
        _screen.change(
          () => _screen.error = failure is SellerApplicationException
              ? failure.message
              : 'Unable to confirm submission. Check My Bundles before trying again.',
        );
      }
    } finally {
      if (mounted) _screen.change(() => _screen.saving = false);
    }
  }

  InputDecoration field(String label) =>
      InputDecoration(labelText: label, border: const OutlineInputBorder());
  Widget space(Widget child) =>
      Padding(padding: const EdgeInsets.only(bottom: 16), child: child);

  Widget _buildView(BuildContext context) => ProfileTheme(
    child: Scaffold(
      appBar: AppBar(title: const Text('Create Bundle')),
      body: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Publish this bundle directly. Availability comes from its component inventory.',
              style: ProfileStyle.text(13),
            ),
            const SizedBox(height: 20),
            space(
              TextFormField(
                controller: name,
                enabled: !_screen.saving,
                decoration: field('Bundle Name'),
                maxLength: 150,
                validator: (value) => (value ?? '').trim().isEmpty
                    ? 'Enter a bundle name.'
                    : null,
              ),
            ),
            space(
              TextFormField(
                controller: price,
                enabled: !_screen.saving,
                decoration: field('Bundle Price (₱)'),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (value) {
                  final number = double.tryParse(value ?? '');
                  return number == null ||
                          !number.isFinite ||
                          number <= 0 ||
                          !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(value!)
                      ? 'Enter a valid price with at most two decimal places.'
                      : null;
                },
              ),
            ),
            space(
              DropdownButtonFormField<String>(
                decoration: field('Category'),
                isExpanded: true,
                items: widget.products
                    .map((p) => '${p['category'] ?? ''}')
                    .where((s) => s.isNotEmpty)
                    .toSet()
                    .map(
                      (value) =>
                          DropdownMenuItem(value: value, child: Text(value)),
                    )
                    .toList(),
                onChanged: _screen.saving
                    ? null
                    : (value) => _screen.change(() => _screen.category = value),
                validator: (value) =>
                    value == null ? 'Select a category.' : null,
              ),
            ),
            for (var i = 0; i < widget.products.length; i++) ...[
              Text(
                '${widget.products[i]['name']}',
                style: ProfileStyle.text(15, weight: 700),
              ),
              const SizedBox(height: 12),
              space(
                TextFormField(
                  controller: quantities[i],
                  enabled: !_screen.saving,
                  decoration: field('Required Quantity'),
                  keyboardType: TextInputType.number,
                  validator: (value) => (int.tryParse(value ?? '') ?? 0) < 1
                      ? 'Enter a positive whole quantity.'
                      : null,
                ),
              ),
              for (final group in groups(widget.products[i]))
                space(
                  FormField<Set<String>>(
                    validator: (_) {
                      final selected =
                          _screen
                              .selections['${widget.products[i]['id']}:${group.name}'] ??
                          {};
                      return group.required && selected.isEmpty
                          ? 'Select ${group.name}.'
                          : null;
                    },
                    builder: (state) {
                      final key = '${widget.products[i]['id']}:${group.name}';
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          RequiredLabelText(
                            '${group.name}${group.required ? ' *' : ''}',
                            style: ProfileStyle.text(13, weight: 600),
                          ),
                          for (final option in group.options)
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: Text(option.name),
                              value:
                                  _screen.selections[key]?.contains(
                                    option.name,
                                  ) ??
                                  false,
                              onChanged: _screen.saving
                                  ? null
                                  : (checked) => _screen.change(() {
                                      final values = {
                                        ...?_screen.selections[key],
                                      };
                                      if (!group.isMultiple) values.clear();
                                      if (checked == true) {
                                        values.add(option.name);
                                      } else {
                                        values.remove(option.name);
                                      }
                                      _screen.selections[key] = values;
                                      state.didChange(values);
                                    }),
                            ),
                          if (state.errorText != null)
                            Text(
                              state.errorText!,
                              style: ProfileStyle.text(12),
                            ),
                        ],
                      );
                    },
                  ),
                ),
            ],
            space(
              TextFormField(
                controller: notes,
                enabled: !_screen.saving,
                decoration: field('Description'),
                maxLines: 3,
              ),
            ),
            if (_screen.error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(_screen.error!),
              ),
            FilledButton(
              onPressed: _screen.saving ? null : submit,
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                textStyle: ProfileStyle.text(13, weight: 600),
              ),
              child: Text(_screen.saving ? 'Submitting…' : 'Publish Bundle'),
            ),
          ],
        ),
      ),
    ),
  );
}
