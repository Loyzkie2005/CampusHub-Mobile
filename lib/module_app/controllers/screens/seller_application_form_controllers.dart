part of '../../screens/seller_application_form.dart';

/// Presentation state for [SellerApplicationForm]. Django remains authoritative.
class SellerApplicationFormController extends CampusScreenController {
  SellerApplicationFormController(this._readWidget);
  final SellerApplicationForm Function() _readWidget;
  SellerApplicationForm get widget => _readWidget();
  final _terms = <String, bool>{'accuracy': false, 'rules': false};
  Map<String, dynamic> _profile = {}, _application = {};
  List<Map<String, dynamic>> _programs = [], _majors = [];
  int? _programId, _majorId;
  bool _animateSubmission = false;
  String? _status, _error;
  int _step = 0;
  int? _editingReviewSection;
  bool _loading = true,
      _sending = false,
      _editing = false,
      _submitted = false,
      _view = false;
}
