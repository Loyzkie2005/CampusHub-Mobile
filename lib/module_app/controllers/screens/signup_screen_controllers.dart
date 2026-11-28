part of '../../screens/signup_screen.dart';

/// Presentation state for [SignUpScreen]. Django remains authoritative.
class SignUpScreenController extends CampusScreenController {
  SignUpScreenController(this._readWidget);
  final SignUpScreen Function() _readWidget;
  SignUpScreen get widget => _readWidget();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _isSubmitting = false;
  bool _agreedToTerms = false;
  String? _firstNameError;
  String? _lastNameError;
  String? _usernameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmPasswordError;
  String? _termsError;
  String? _generalError;
}

/// Presentation state for [_AccountCreatedDialog]. Django remains authoritative.
class _AccountCreatedDialogController extends CampusScreenController {
  _AccountCreatedDialogController(this._readWidget);
  final _AccountCreatedDialog Function() _readWidget;
  _AccountCreatedDialog get widget => _readWidget();
  bool _animate = false;
}
