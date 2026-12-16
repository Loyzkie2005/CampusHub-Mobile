import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/app_typography.dart';
import 'product_inventory_fields.dart';
import 'product_options_fields.dart';
import 'product_upload_icon.dart';
import 'package:get/get.dart' show GetBuilder;
import '../../controllers/screen_controller.dart';

part '../../controllers/screens/product_option_group_sheet_controllers.dart';

class OptionGroupSheetResult {
  const OptionGroupSheetResult.saved(ProductOptionGroupDraft this.group)
    : deleted = false;
  const OptionGroupSheetResult.deleted() : group = null, deleted = true;

  final ProductOptionGroupDraft? group;
  final bool deleted;
}

/// Swipe-up editor for one option group. [draft] is a working copy; the caller swaps it in on Save
/// and keeps it for disposal otherwise. Returns null when cancelled.
Future<OptionGroupSheetResult?> showProductOptionGroupSheet(
  BuildContext context, {
  required ProductOptionGroupDraft draft,
  required bool isNew,
  required String basePrice,
  required int threshold,
  required Set<String> otherNames,
  required Future<String?> Function() pickImage,
}) => showModalBottomSheet<OptionGroupSheetResult>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: false,
  enableDrag:
      false, // the sheet resizes by swiping; closing goes through Cancel/× so edits are never lost
  backgroundColor: Colors.transparent,
  barrierColor: Colors.black45,
  builder: (context) => Theme(
    // The modal is a separate route; do not inherit the global gold cursor.
    data: Theme.of(context).copyWith(
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: ProductFormStyle.navy,
        selectionHandleColor: ProductFormStyle.navy,
        selectionColor: Color(0x331A1851),
      ),
    ),
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: _OptionGroupSheet(
        draft: draft,
        isNew: isNew,
        basePrice: basePrice,
        threshold: threshold,
        otherNames: otherNames,
        pickImage: pickImage,
      ),
    ),
  ),
);

class _OptionGroupSheet extends StatefulWidget {
  const _OptionGroupSheet({
    required this.draft,
    required this.isNew,
    required this.basePrice,
    required this.threshold,
    required this.otherNames,
    required this.pickImage,
  });

  final ProductOptionGroupDraft draft;
  final bool isNew;
  final String basePrice;
  final int threshold;
  final Set<String> otherNames;
  final Future<String?> Function() pickImage;

  @override
  State<_OptionGroupSheet> createState() => _OptionGroupSheetState();
}

class _OptionGroupSheetState extends State<_OptionGroupSheet> {
  late final _OptionGroupSheetController _screen = _OptionGroupSheetController(
    () => widget,
  );

  @override
  Widget build(BuildContext context) => GetBuilder<_OptionGroupSheetController>(
    init: _screen,
    global: false,
    autoRemove: false,
    builder: (_) => _buildView(context),
  );

  static const _border = Color(0xFFE2E8F0);
  static const _error = Color(0xFFB42318);
  static const _handle = Color(0xFFC9CEE0);

  final _form = GlobalKey<FormState>();

  ProductOptionGroupDraft get g => widget.draft;

  String get _name => g.name.text.trim();
  String get _quoted => '"$_name"';
  String get _kind => g.isAddon ? 'add-ons' : 'variant';

  String get _title => _name.isEmpty
      ? (widget.isNew ? 'New $_kind' : 'Edit $_kind')
      : (widget.isNew ? 'New $_name' : 'Edit $_name');

  String get _optionsHeading => _name.isEmpty ? 'Options' : '$_name options';

  String get _addOptionLabel =>
      _name.isEmpty ? 'Add Option' : 'Add $_name Option';

  String get _ruleText {
    if (g.isAddon) {
      if (!g.required) {
        return _name.isEmpty
            ? 'Buyers can skip this.'
            : 'Buyers can skip $_quoted.';
      }
      return _name.isEmpty
          ? 'Buyers must add at least one.'
          : 'Buyers must add at least one from $_quoted.';
    }
    if (!g.required) {
      return _name.isEmpty
          ? 'Buyers can skip this.'
          : 'Buyers can skip $_quoted.';
    }
    return _name.isEmpty
        ? 'Buyers must choose one first.'
        : 'Buyers must choose from $_quoted first.';
  }

  @override
  void dispose() {
    _screen.onDelete();
    _screen._sheet.dispose();
    super.dispose();
  }

  String? _currentIssue() {
    if (widget.otherNames.contains(g.name.text.trim().toLowerCase())) {
      return 'Group names must be unique.';
    }
    return g.issue(0);
  }

  void _changed() => _screen.change(() {
    _screen._dirty = true;
    if (_screen._tried) {
      _screen._issue = _form.currentState?.validate() == true
          ? _currentIssue()
          : null;
    }
  });

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text(
            title,
            style: AppTypography.cardTitle.copyWith(
              color: ProductFormStyle.navy,
            ),
          ),
          content: Text(
            body,
            style: AppTypography.helper.copyWith(color: ProductFormStyle.ink),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              style: TextButton.styleFrom(
                foregroundColor: ProductFormStyle.navy,
              ),
              child: const Text('Keep Editing'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(
                backgroundColor: ProductFormStyle.navy,
              ),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<bool> _confirmDiscard() async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => Dialog(
          key: const ValueKey('option-discard-dialog'),
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFFFDECEA),
                      ),
                      child: const Icon(
                        Icons.warning_amber_rounded,
                        size: 28,
                        color: _error,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Discard Changes?',
                    textAlign: TextAlign.center,
                    style: AppTypography.sectionTitle.copyWith(
                      color: ProductFormStyle.navy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your unsaved changes to this option group will be lost.',
                    textAlign: TextAlign.center,
                    style: AppTypography.helper.copyWith(
                      color: const Color(0xFF515568),
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final keep = OutlinedButton(
                        key: const ValueKey('option-discard-keep'),
                        autofocus: true,
                        onPressed: () => Navigator.pop(dialogContext, false),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: ProductFormStyle.navy,
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: ProductFormStyle.navy),
                          minimumSize: const Size(0, 48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 12,
                          ),
                          textStyle: AppTypography.button,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Keep Editing',
                          textAlign: TextAlign.center,
                        ),
                      );
                      final discard = FilledButton(
                        key: const ValueKey('option-discard-confirm'),
                        onPressed: () => Navigator.pop(dialogContext, true),
                        style: FilledButton.styleFrom(
                          backgroundColor: _error,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 12,
                          ),
                          textStyle: AppTypography.button,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Discard',
                          textAlign: TextAlign.center,
                        ),
                      );
                      // Keep actions readable instead of shrinking large text.
                      if (constraints.maxWidth <
                          240 * MediaQuery.textScalerOf(context).scale(1)) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [keep, const SizedBox(height: 10), discard],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: keep),
                          const SizedBox(width: 10),
                          Expanded(child: discard),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ) ??
      false;

  bool _discardPromptOpen = false;

  Future<void> _close() async {
    if (_discardPromptOpen) return;
    if (_screen._dirty) {
      _discardPromptOpen = true;
      bool confirmed;
      try {
        confirmed = await _confirmDiscard();
      } finally {
        _discardPromptOpen = false;
      }
      if (!confirmed) return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _save() {
    _screen.change(() => _screen._tried = true);
    final fieldsValid = _form.currentState!.validate();
    final issue = _currentIssue();
    _screen.change(() => _screen._issue = fieldsValid ? issue : null);
    if (!fieldsValid || issue != null) return;
    Navigator.of(context).pop(OptionGroupSheetResult.saved(g));
  }

  Future<void> _delete() async {
    if (!await _confirm(
      _name.isEmpty ? 'Delete this group?' : 'Delete $_quoted?',
      'Buyers will no longer see this group.',
      'Delete',
    )) {
      return;
    }
    if (mounted) {
      Navigator.of(context).pop(const OptionGroupSheetResult.deleted());
    }
  }

  static OutlineInputBorder _outline(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: color),
  );

  InputDecoration _decoration(String hint, {String? prefix}) => InputDecoration(
    hintText: hint,
    hintStyle: AppTypography.input.copyWith(color: const Color(0xFF515568)),
    prefixText: prefix,
    prefixStyle: AppTypography.input.copyWith(color: ProductFormStyle.navy),
    errorStyle: AppTypography.helper.copyWith(color: _error),
    errorMaxLines: 3,
    counterText: '',
    filled: true,
    fillColor: Colors.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
    border: _outline(_border),
    enabledBorder: _outline(_border),
    focusedBorder: _outline(ProductFormStyle.navy),
    errorBorder: _outline(_error),
    focusedErrorBorder: _outline(_error),
  );

  Widget _field({
    required String label,
    required Key key,
    required TextEditingController controller,
    required String hint,
    required String? Function(String?) validator,
    bool mandatory = true,
    bool money = false,
    bool number = false,
    String? prefix,
    int? maxLength,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text.rich(
        TextSpan(
          text: label,
          style: AppTypography.fieldLabel.copyWith(
            color: ProductFormStyle.navy,
          ),
          children: [
            if (mandatory)
              const TextSpan(
                text: ' *',
                style: TextStyle(color: _error),
              ),
          ],
        ),
      ),
      const SizedBox(height: 6),
      TextFormField(
        key: key,
        controller: controller,
        cursorColor: ProductFormStyle.navy,
        style: AppTypography.input.copyWith(
          color: ProductFormStyle.navy,
          letterSpacing: 0,
        ),
        textCapitalization: !money && !number
            ? TextCapitalization.sentences
            : TextCapitalization.none,
        inputFormatters: !money && !number
            ? const [_FirstLetterUpperCaseFormatter()]
            : null,
        keyboardType: money
            ? const TextInputType.numberWithOptions(decimal: true)
            : number
            ? TextInputType.number
            : TextInputType.text,
        maxLength: maxLength,
        decoration: _decoration(hint, prefix: prefix),
        validator: validator,
        onChanged: (_) => _changed(),
      ),
    ],
  );

  Widget _section(String title, {String? subtitle}) => Container(
    margin: const EdgeInsets.only(top: 16),
    padding: const EdgeInsets.only(top: 12),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: _border)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTypography.fieldLabel.copyWith(
            color: ProductFormStyle.navy,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: AppTypography.helper.copyWith(color: ProductFormStyle.ink),
          ),
        ],
      ],
    ),
  );

  Widget _switch() => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Required',
              style: AppTypography.fieldLabel.copyWith(
                color: ProductFormStyle.navy,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _ruleText,
              style: AppTypography.helper.copyWith(color: ProductFormStyle.ink),
            ),
          ],
        ),
      ),
      Semantics(
        label: 'Required. $_ruleText',
        child: Switch(
          key: const ValueKey('option-sheet-required'),
          value: g.required,
          thumbColor: const WidgetStatePropertyAll(Colors.white),
          trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? ProductFormStyle.navy
                : _border,
          ),
          trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          onChanged: (value) {
            g.required = value;
            _changed();
          },
        ),
      ),
    ],
  );

  Widget _maxPicks() {
    final current = int.tryParse(g.maxChoices.text.trim());
    final count = g.options.length;
    void set(int? value) {
      g.maxChoices.text = value == null ? '' : '$value';
      _changed();
    }

    final label = Text(
      'Max picks',
      style: AppTypography.fieldLabel.copyWith(color: ProductFormStyle.navy),
    );
    final control = SizedBox(
      width: 224,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        decoration: BoxDecoration(
          border: Border.all(color: _border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            IconButton(
              key: const ValueKey('option-sheet-max-minus'),
              tooltip: 'Fewer picks',
              onPressed: current == null
                  ? null
                  : () => set(current <= 1 ? null : current - 1),
              icon: const Icon(LucideIcons.minus, size: 18),
              color: ProductFormStyle.navy,
            ),
            Expanded(
              child: Text(
                current == null ? 'No limit' : '$current',
                textAlign: TextAlign.center,
                style: AppTypography.input.copyWith(
                  color: ProductFormStyle.navy,
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('option-sheet-max-plus'),
              tooltip: 'More picks',
              onPressed: current != null && current >= count
                  ? null
                  : () => set((current ?? 0) + 1),
              icon: const Icon(LucideIcons.plus, size: 18),
              color: ProductFormStyle.navy,
            ),
          ],
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 420 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.3) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [label, const SizedBox(height: 8), control],
          );
        }
        return Row(
          children: [
            Expanded(child: label),
            const SizedBox(width: 12),
            control,
          ],
        );
      },
    );
  }

  Future<void> _pickPhoto(ProductOptionDraft option) async {
    if (_screen._pickingOption != null) return;
    _screen.change(() {
      _screen._pickingOption = option;
      _screen._photoErrors.remove(option);
    });
    try {
      final image = await widget.pickImage();
      if (image != null && mounted) {
        _screen.change(() {
          option.image = image;
          _screen._dirty = true;
        });
      }
    } on FormatException catch (error) {
      if (mounted) {
        _screen.change(() => _screen._photoErrors[option] = error.message);
      }
    } catch (_) {
      if (mounted) {
        _screen.change(
          () => _screen._photoErrors[option] =
              'Could not open that photo. Choose another one.',
        );
      }
    } finally {
      if (mounted) _screen.change(() => _screen._pickingOption = null);
    }
  }

  Widget _photo(ProductOptionDraft option, int i) {
    final has = option.image.isNotEmpty;
    final picking = identical(_screen._pickingOption, option);
    final error = _screen._photoErrors[option];
    final name = option.name.text.trim().isEmpty
        ? 'this option'
        : option.name.text.trim();

    final message = error == null
        ? const <Widget>[]
        : <Widget>[
            const SizedBox(height: 6),
            Text(error, style: AppTypography.helper.copyWith(color: _error)),
          ];

    if (!has) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton(
            key: ValueKey('option-sheet-$i-photo'),
            onPressed: _screen._pickingOption == null
                ? () => _pickPhoto(option)
                : null,
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: ProductFormStyle.navy,
              disabledBackgroundColor: Colors.white,
              disabledForegroundColor: ProductFormStyle.navy,
              overlayColor: const Color(0x0F1A1851),
              side: BorderSide(
                color: error == null ? ProductFormStyle.border : _error,
              ),
              padding: const EdgeInsets.all(12),
              minimumSize: const Size(0, 72),
              alignment: Alignment.centerLeft,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(ProductFormStyle.radius),
              ),
            ),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 44,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: ProductFormStyle.navy,
                      borderRadius: BorderRadius.zero,
                    ),
                    child: Center(
                      child: picking
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            )
                          : const IconTheme(
                              data: IconThemeData(color: Colors.white),
                              child: SizedBox.square(
                                dimension: 24,
                                child: FittedBox(child: ProductUploadIcon()),
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        picking ? 'Opening photos…' : 'Add option photo',
                        style: AppTypography.cardTitle.copyWith(
                          color: ProductFormStyle.navy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        picking
                            ? 'Choose one photo from your gallery.'
                            : 'Optional · Shown when buyers pick $name.',
                        style: AppTypography.helper.copyWith(
                          color: const Color(0xFF515568),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          ...message,
        ],
      );
    }

    final change = TextButton(
      key: ValueKey('option-sheet-$i-photo-change'),
      onPressed: _screen._pickingOption == null
          ? () => _pickPhoto(option)
          : null,
      style: TextButton.styleFrom(
        foregroundColor: ProductFormStyle.navy,
        minimumSize: const Size(0, 44),
      ),
      child: const Text('Change'),
    );
    final remove = TextButton(
      key: ValueKey('option-sheet-$i-photo-remove'),
      onPressed: () => _screen.change(() {
        option.image = '';
        _screen._photoErrors.remove(option);
        _screen._dirty = true;
      }),
      style: TextButton.styleFrom(
        foregroundColor: ProductFormStyle.navy,
        minimumSize: const Size(0, 44),
      ),
      child: const Text('Remove'),
    );
    final thumb = ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox.square(
        dimension: 56,
        child: OptionImageThumb(option: option),
      ),
    );
    final photoTitle = option.name.text.trim().isEmpty
        ? 'Option photo'
        : '${option.name.text.trim()} photo';
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          photoTitle,
          style: AppTypography.cardTitle.copyWith(color: ProductFormStyle.navy),
        ),
        const SizedBox(height: 2),
        Text(
          'Shown when buyers pick it.',
          style: AppTypography.helper.copyWith(color: ProductFormStyle.ink),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(ProductFormStyle.radius),
            border: Border.all(
              color: error == null ? ProductFormStyle.border : _error,
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 280 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.3) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        thumb,
                        const SizedBox(width: 12),
                        Expanded(child: details),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [change, remove],
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  thumb,
                  const SizedBox(width: 12),
                  Expanded(child: details),
                  change,
                  remove,
                ],
              );
            },
          ),
        ),
        ...message,
      ],
    );
  }

  Widget _option(int i) {
    final option = g.options[i];
    final remove = g.options.length > 1
        ? IconButton(
            key: ValueKey('option-sheet-$i-remove'),
            tooltip: 'Remove option',
            onPressed: () => _screen.change(() {
              g.removeOption(i);
              _screen._photoErrors.remove(option);
              if (g.options.length < 2) g.maxChoices.text = '';
              final max = int.tryParse(g.maxChoices.text.trim());
              if (max != null && max > g.options.length) {
                g.maxChoices.text = '${g.options.length}';
              }
              _screen._dirty = true;
              if (_screen._tried) {
                _screen._issue = _form.currentState?.validate() == true
                    ? _currentIssue()
                    : null;
              }
            }),
            icon: const Icon(LucideIcons.x, size: 18),
            color: ProductFormStyle.navy,
          )
        : const SizedBox(width: 48);
    final name = _field(
      label: 'Option Name',
      key: ValueKey('option-sheet-$i-name'),
      controller: option.name,
      hint: 'Enter option name',
      validator: (_) => g.optionNameError(option),
      maxLength: 60,
    );
    final price = _field(
      label: g.isAddon ? 'Add-on Price' : 'Price',
      key: ValueKey('option-sheet-$i-price'),
      controller: option.price,
      hint: '0.00',
      prefix: g.isAddon ? '+\u20b1 ' : '\u20b1 ',
      money: true,
      validator: (raw) => ProductOptionGroupDraft.moneyError(raw),
    );
    return Container(
      key: ObjectKey(option),
      margin: EdgeInsets.only(top: i == 0 ? 8 : 12),
      padding: const EdgeInsets.only(top: 12),
      decoration: i == 0
          ? null
          : const BoxDecoration(
              border: Border(top: BorderSide(color: _border)),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: name),
              if (g.options.length > 1)
                Padding(padding: const EdgeInsets.only(top: 22), child: remove),
            ],
          ),
          const SizedBox(height: 10),
          if (g.isAddon)
            price
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: price),
                const SizedBox(width: 10),
                Expanded(
                  child: _field(
                    label: 'Stock',
                    key: ValueKey('option-sheet-$i-stock'),
                    controller: option.stock,
                    hint: '0',
                    number: true,
                    validator: ProductFormStyle.quantity,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 10),
          _photo(option, i),
        ],
      ),
    );
  }

  Widget _headerIcon({
    required Key key,
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
  }) => SizedBox.square(
    dimension: 44,
    child: Center(
      child: IconButton(
        key: key,
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          foregroundColor: ProductFormStyle.navy,
          fixedSize: const Size(44, 44),
          minimumSize: const Size(44, 44),
          padding: EdgeInsets.zero,
        ),
        icon: Icon(icon, size: 19),
      ),
    ),
  );

  Widget _actions() => LayoutBuilder(
    builder: (context, constraints) {
      final cancel = OutlinedButton(
        key: const ValueKey('option-sheet-cancel'),
        onPressed: _close,
        style: OutlinedButton.styleFrom(
          foregroundColor: ProductFormStyle.navy,
          side: const BorderSide(color: ProductFormStyle.navy),
          minimumSize: const Size(0, 48),
          textStyle: AppTypography.button,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: const Text('Cancel'),
      );
      final save = FilledButton(
        key: const ValueKey('option-sheet-save'),
        onPressed: _save,
        style: FilledButton.styleFrom(
          backgroundColor: ProductFormStyle.navy,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          textStyle: AppTypography.button,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(g.isAddon ? 'Save Add-ons' : 'Save Variant'),
      );
      if (constraints.maxWidth < 320 &&
          MediaQuery.textScalerOf(context).scale(1) > 1.3) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [cancel, const SizedBox(height: 8), save],
        );
      }
      return Row(
        children: [
          Expanded(child: cancel),
          const SizedBox(width: 12),
          Expanded(child: save),
        ],
      );
    },
  );

  Widget _buildView(BuildContext context) {
    return PopScope(
      canPop: !_screen._dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: DraggableScrollableSheet(
        controller: _screen._sheet,
        initialChildSize: .9,
        minChildSize: .5,
        maxChildSize: .95,
        expand: false,
        shouldCloseOnMinExtent: false,
        builder: (context, scroll) => DecoratedBox(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Form(
            key: _form,
            autovalidateMode: _screen._tried
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            child: Column(
              children: [
                const SizedBox(height: 8),
                GestureDetector(
                  key: const ValueKey('option-sheet-handle'),
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragUpdate: (details) {
                    if (!_screen._sheet.isAttached) return;
                    final height =
                        MediaQuery.sizeOf(context).height -
                        MediaQuery.viewInsetsOf(context).bottom;
                    _screen._sheet.jumpTo(
                      (_screen._sheet.size - details.delta.dy / height).clamp(
                        .5,
                        .95,
                      ),
                    );
                  },
                  child: SizedBox(
                    width: double.infinity,
                    height: 20,
                    child: Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: _handle,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 0, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              _title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.sectionTitle.copyWith(
                                color: ProductFormStyle.navy,
                              ),
                            ),
                            OptionGroupBadge(group: g),
                          ],
                        ),
                      ),
                      _headerIcon(
                        key: const ValueKey('option-sheet-close'),
                        tooltip: 'Close',
                        icon: LucideIcons.x,
                        onPressed: _close,
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: scroll,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    children: [
                      _field(
                        label: 'Group Name',
                        key: const ValueKey('option-sheet-name'),
                        controller: g.name,
                        hint: g.isAddon
                            ? 'Enter add-on group name'
                            : 'Enter variant group name',
                        maxLength: 60,
                        validator: (raw) {
                          final value = (raw ?? '').trim();
                          if (value.isEmpty) return 'Enter a group name';
                          if (widget.otherNames.contains(value.toLowerCase())) {
                            return 'Another group already uses this name';
                          }
                          return null;
                        },
                      ),
                      _section(
                        _optionsHeading,
                        subtitle: g.isAddon
                            ? 'Enter the additional price for each add-on.'
                            : 'Enter the full price of each option.',
                      ),
                      for (var i = 0; i < g.options.length; i++) _option(i),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          key: const ValueKey('option-sheet-add-option'),
                          onPressed: () => _screen.change(() {
                            g.addOption(widget.basePrice, widget.threshold);
                            _screen._dirty = true;
                            _screen._issue = null;
                          }),
                          style: TextButton.styleFrom(
                            foregroundColor: ProductFormStyle.navy,
                            minimumSize: const Size(0, 48),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(LucideIcons.plus, size: 18),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  _addOptionLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(top: 16, bottom: 8),
                        child: Divider(height: 1, color: _border),
                      ),
                      _switch(),
                      if (g.isAddon && g.options.length > 1) ...[
                        const SizedBox(height: 12),
                        _maxPicks(),
                      ],
                      if (g.isAddon) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(
                              LucideIcons.info,
                              size: 16,
                              color: ProductFormStyle.navy,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'No stock needed. Buyers can always add these extras.',
                                style: AppTypography.helper.copyWith(
                                  color: ProductFormStyle.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (_screen._issue != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            _screen._issue!,
                            style: AppTypography.helper.copyWith(color: _error),
                          ),
                        ),
                      if (!widget.isNew) ...[
                        const Padding(
                          padding: EdgeInsets.only(top: 20, bottom: 4),
                          child: Divider(height: 1, color: _border),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            key: const ValueKey('option-sheet-delete'),
                            onPressed: _delete,
                            style: TextButton.styleFrom(
                              foregroundColor: ProductFormStyle.navy,
                              minimumSize: const Size(0, 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                            ),
                            icon: const Icon(LucideIcons.trash2, size: 18),
                            label: Text(
                              _name.isEmpty
                                  ? 'Delete Group'
                                  : 'Delete "$_name" Group',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Container(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    8,
                    16,
                    8 + MediaQuery.paddingOf(context).bottom,
                  ),
                  decoration: const BoxDecoration(color: Colors.white),
                  child: _actions(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FirstLetterUpperCaseFormatter extends TextInputFormatter {
  const _FirstLetterUpperCaseFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    final index = text.indexOf(RegExp(r'\S'));
    if (index < 0) return newValue;
    final first = text[index];
    final upper = first.toUpperCase();
    if (first == upper) return newValue;
    return newValue.copyWith(
      text: '${text.substring(0, index)}$upper${text.substring(index + 1)}',
    );
  }
}
