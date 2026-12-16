part of '../../screens/components/account_recovery_dialog.dart';

/// Presentation state for [AccountRecoveryDialog]. Django remains authoritative.
class AccountRecoveryDialogController extends CampusScreenController {
  AccountRecoveryDialogController(this._readWidget);
  final AccountRecoveryDialog Function() _readWidget;
  AccountRecoveryDialog get widget => _readWidget();
  late String _purpose = widget.verificationToken == null
      ? 'password'
      : 'email_verification';
  String _channel = 'email';
  _RecoveryStep _step = _RecoveryStep.email;
  String _code = '', _masked = '', _username = '';
  String? _grant, _error;
  bool _invalidCode = false;
  bool _busy = false, _showPassword = false, _showConfirmation = false;
  int _cooldown = 0, _codeVersion = 0, _expiry = 0;
}
