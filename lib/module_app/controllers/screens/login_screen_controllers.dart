part of '../../screens/login_screen.dart';

/// Presentation state for [LoginScreen]. Django remains authoritative.
class LoginScreenController extends CampusScreenController {
  LoginScreenController(this._readWidget);
  final LoginScreen Function() _readWidget;
  LoginScreen get widget => _readWidget();
  String _studentIdOrEmail = '';
  bool _obscurePassword = true;
  bool _isNavigating = false;
  bool _rememberMe = true;
  String? _loginError;
}
