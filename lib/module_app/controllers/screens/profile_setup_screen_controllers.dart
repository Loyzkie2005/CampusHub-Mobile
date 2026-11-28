part of '../../screens/profile_setup_screen.dart';

/// Presentation state for [ProfileSetupScreen]. Django remains authoritative.
class ProfileSetupScreenController extends CampusScreenController {
  ProfileSetupScreenController(this._readWidget);
  final ProfileSetupScreen Function() _readWidget;
  ProfileSetupScreen get widget => _readWidget();
  int _section = 0;
  String? _userType;
  String? _error;
  bool _submitting = false;
  bool _academicLoading = false;
  String? _academicError;
  List<Map<String, dynamic>> _programs = [], _majors = [];
  int? _programId, _majorId;
}
