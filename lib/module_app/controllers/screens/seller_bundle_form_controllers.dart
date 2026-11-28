part of '../../screens/seller_bundle_form.dart';

/// Presentation state for [SellerBundleForm]. Django remains authoritative.
class SellerBundleFormController extends CampusScreenController {
  SellerBundleFormController(this._readWidget);
  final SellerBundleForm Function() _readWidget;
  SellerBundleForm get widget => _readWidget();
  final submissionKey = _SellerBundleFormState._newSubmissionKey();
  final selections = <String, Set<String>>{};
  String? category, error;
  bool saving = false;
}
