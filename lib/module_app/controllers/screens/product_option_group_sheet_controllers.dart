part of '../../widgets/seller/product_option_group_sheet.dart';

/// Presentation state for [_OptionGroupSheet]. Django remains authoritative.
class _OptionGroupSheetController extends CampusScreenController {
  _OptionGroupSheetController(this._readWidget);
  final _OptionGroupSheet Function() _readWidget;
  _OptionGroupSheet get widget => _readWidget();
  final _sheet = DraggableScrollableController();
  bool _dirty = false;
  ProductOptionDraft? _pickingOption;
  final _photoErrors = <ProductOptionDraft, String>{};
  bool _tried = false;
  String? _issue;
}
