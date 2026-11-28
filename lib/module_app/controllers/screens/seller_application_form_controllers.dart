part of '../../screens/seller_application_form.dart';

/// Presentation state for [SellerApplicationForm]. Django remains authoritative.
class SellerApplicationFormController extends CampusScreenController {
  SellerApplicationFormController(this._readWidget);
  final SellerApplicationForm Function() _readWidget;
  SellerApplicationForm get widget => _readWidget();
  final _terms = <String, bool>{
    'accuracy': false,
    'rules': false,
    'approval': false,
  };
  Map<String, dynamic> _profile = {}, _application = {};
  List<Map<String, dynamic>> _programs = [], _majors = [];
  List<String> _categories = [];
  int? _programId, _majorId;
  String? _category, _status, _error;
  String? _documentName, _documentDataUrl, _documentError;
  int _step = 0;
  bool _loading = true,
      _sending = false,
      _pickingDocument = false,
      _editing = false,
      _submitted = false,
      _view = false;
}
