import 'package:campushub/module_app/theme/app_typography.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/auth_service.dart';
import '../../controllers/session_controller.dart';
import '../../validation/password_policy.dart';
import '../../widgets/seller/product_inventory_fields.dart';
import '../../widgets/six_digit_code_input.dart';
import 'package:get/get.dart' show GetBuilder;
import '../../controllers/screen_controller.dart';

part '../../controllers/screens/account_recovery_dialog_controllers.dart';

/// Owner-only recovery. A login token fixes initial verification to the saved email.
class AccountRecoveryDialog extends StatefulWidget {
  const AccountRecoveryDialog({
    super.key,
    this.initialEmail = '',
    this.initialPhone = '',
    this.verificationToken,
    this.allowUsernameRecovery = true,
  });
  final String initialEmail;
  final String initialPhone;
  final String? verificationToken;
  final bool allowUsernameRecovery;
  @override
  State<AccountRecoveryDialog> createState() => _AccountRecoveryDialogState();
}

enum _RecoveryStep { email, code, password, complete }

class _AccountRecoveryDialogState extends State<AccountRecoveryDialog> {
  late final AccountRecoveryDialogController _screen =
      AccountRecoveryDialogController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<AccountRecoveryDialogController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );

  static const _navy = Color(0xFF1A1851);
  static const _gold = Color(0xFFFCB315);
  static const _ink = Color(0xFF17172A);
  static const _muted = Color(0xFF667085);
  static const _border = Color(0xFFE2E8F0);
  static const _surfaceTint = Color(0xFFF7F8FC);
  static const _errorRed = Color(0xFFB42318);

  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(
    text: widget.initialEmail.contains('@') ? widget.initialEmail : '',
  );
  late final _phone = TextEditingController(text: widget.initialPhone.trim());
  final _password = TextEditingController(),
      _confirmation = TextEditingController();

  Timer? _timer;
  final _cooldowns = <String, DateTime>{};
  DateTime? _expiryDeadline;
  DateTime _lastTick = DateTime.now();

  DateTime get _now {
    final actual = DateTime.now();
    return actual.isAfter(_lastTick) ? actual : _lastTick;
  }

  String get _destinationKey {
    if (!_isSmsTab) return 'email:${_email.text.trim().toLowerCase()}';
    final digits = _phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    return 'sms:${digits.length >= 10 ? digits.substring(digits.length - 10) : digits}';
  }

  int _remaining(DateTime? deadline) {
    if (deadline == null) return 0;
    final ms = deadline.difference(_now).inMilliseconds;
    return ms <= 0 ? 0 : (ms + 999) ~/ 1000;
  }

  int get _contactCooldown => _remaining(_cooldowns[_destinationKey]);

  void _clearError() {
    _screen.change(() {
      _screen._error = null;
      _screen._invalidCode = false;
    });
  }

  @override
  void dispose() {
    _screen.onDelete();
    _timer?.cancel();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  bool get _isSmsTab =>
      widget.verificationToken == null &&
      _screen._purpose == 'password' &&
      _screen._channel == 'sms';

  // Match Add Product's field treatment, using its shared style/type tokens.
  InputDecoration _fieldDecoration(
    String hint, {
    String? helperText,
    int? helperMaxLines,
    Widget? suffixIcon,
  }) => InputDecoration(
    hintText: hint,
    hintStyle: AppTypography.placeholder.copyWith(color: _muted),
    helperText: helperText,
    helperStyle: AppTypography.helper.copyWith(color: _muted),
    helperMaxLines: helperMaxLines,
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: ProductFormStyle.border),
    ),
    focusedBorder: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
      borderSide: BorderSide(width: 1.8, color: _gold),
    ),
    errorStyle: AppTypography.error.copyWith(color: ProductFormStyle.error),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: ProductFormStyle.error),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: ProductFormStyle.error, width: 1.8),
    ),
    errorMaxLines: 3,
  );

  Widget _labeledField(String label, Widget field) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ProductFieldLabel(label),
      const SizedBox(height: 8),
      Semantics(label: label, child: field),
    ],
  );

  Widget _purposeTabs() => Container(
    key: const ValueKey('recovery-purpose-tabs'),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: _border)),
    ),
    child: Row(
      children: [
        for (final (label, value) in const [
          ('Forgot Username', 'username'),
          ('Forgot Password', 'password'),
        ])
          Expanded(
            child: Semantics(
              selected: _screen._purpose == value,
              child: InkWell(
                key: ValueKey('recovery-purpose-$value'),
                onTap: _screen._busy
                    ? null
                    : () {
                        if (_screen._purpose == value) return;
                        _screen.change(() {
                          _screen._purpose = value;
                          if (value == 'username') _screen._channel = 'email';
                          _screen._error = null;
                          _screen._grant = null;
                        });
                      },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(
                    vertical: 8,
                    horizontal: 4,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: _screen._purpose == value
                            ? _gold
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: _screen._purpose == value
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: _screen._purpose == value ? _navy : _muted,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _channelTabs() => Container(
    key: const ValueKey('recovery-channel-tabs'),
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: _surfaceTint,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _border),
    ),
    child: Row(
      children: [
        for (final (label, value, icon) in const [
          ('Email', 'email', Icons.mail_outline_rounded),
          ('SMS', 'sms', Icons.sms_outlined),
        ])
          Expanded(
            child: Semantics(
              selected: _screen._channel == value,
              child: TextButton(
                key: ValueKey('recovery-channel-tab-$value'),
                onPressed: _screen._busy
                    ? null
                    : () => _screen.change(() {
                        _screen._channel = value;
                        _screen._error = null;
                      }),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                  backgroundColor: _screen._channel == value
                      ? const Color(0xFFE9E9F4)
                      : Colors.transparent,
                  foregroundColor: _screen._channel == value ? _navy : _muted,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [Icon(icon, size: 17), Text(label)],
                ),
              ),
            ),
          ),
      ],
    ),
  );

  String get _maskedEmail {
    if (_screen._masked.isNotEmpty) return _screen._masked;
    if (_isSmsTab) return 'your registered mobile number';
    final parts = _email.text.trim().split('@');
    return parts.length == 2
        ? '${parts.first.substring(0, parts.first.length.clamp(0, 2))}***@${parts.last}'
        : '';
  }

  String _formatTime(int seconds) =>
      '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

  void _startCooldown(AuthResult result) {
    final now = _now;
    _cooldowns[_destinationKey] = now.add(
      Duration(seconds: (result.resendAfter ?? 60).clamp(0, 3600)),
    );
    _expiryDeadline = now.add(
      Duration(seconds: (result.expiresIn ?? 900).clamp(0, 86400)),
    );
    _screen._cooldown = _contactCooldown;
    _screen._expiry = _remaining(_expiryDeadline);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final scheduled = now.add(Duration(seconds: timer.tick));
      if (scheduled.isAfter(_lastTick)) _lastTick = scheduled;
      _cooldowns.removeWhere((key, value) => _remaining(value) == 0);
      _screen.change(() {
        _screen._cooldown = _contactCooldown;
        if (_screen._step == _RecoveryStep.code &&
            _screen._expiry > 0 &&
            !_screen._busy) {
          _screen._expiry = _remaining(_expiryDeadline);
          if (_screen._expiry == 0) _expireCode();
        }
      });
      if (_cooldowns.isEmpty &&
          _remaining(_expiryDeadline) == 0 &&
          !_screen._busy) {
        timer.cancel();
      }
    });
  }

  void _expireCode() {
    _expiryDeadline = null;
    _screen._expiry = 0;
    _screen._code = '';
    _screen._codeVersion++;
    _screen._invalidCode = false;
    _screen._error = 'Your verification code has expired. Request a new code.';
  }

  void _returnToContact() {
    _expiryDeadline = null;
    _screen.change(() {
      _screen._step = _RecoveryStep.email;
      _screen._grant = null;
      _screen._masked = '';
      _screen._invalidCode = false;
      _screen._expiry = 0;
      _screen._code = '';
      _screen._codeVersion++;
      _screen._error = null;
      _screen._showPassword = false;
      _screen._showConfirmation = false;
      _password.clear();
      _confirmation.clear();
    });
  }

  Future<void> _send() async {
    if (_screen._busy ||
        _contactCooldown > 0 ||
        (_screen._step == _RecoveryStep.email &&
            !(_formKey.currentState?.validate() ?? false))) {
      return;
    }
    _screen.change(() {
      _screen._busy = true;
      _screen._error = null;
    });
    final result = await AuthService.sendRecoveryCode(
      email: _email.text,
      purpose: _screen._purpose,
      channel: _isSmsTab ? 'sms' : 'email',
      phone: _phone.text,
      token: widget.verificationToken,
    );
    if (!mounted) return;
    _screen.change(() {
      _screen._busy = false;
      if (!result.success) {
        final message = result.message ?? 'Unable to send verification code.';
        _screen._error =
            message.toLowerCase().contains('sms otp is not configured')
            ? 'SMS recovery is currently unavailable. Please use Email.'
            : message;
        return;
      }
      _screen._invalidCode = false;
      _screen._masked = result.maskedEmail ?? '';
      _screen._code = '';
      _screen._grant = null;
      _screen._codeVersion++;
      _screen._step = _RecoveryStep.code;
      _startCooldown(result);
    });
  }

  Future<void> _verify() async {
    if (_screen._busy || _screen._code.length != 6) {
      return;
    }
    if (_remaining(_expiryDeadline) == 0) {
      _screen.change(_expireCode);
      return;
    }
    _screen.change(() {
      _screen._busy = true;
      _screen._error = null;
      _screen._invalidCode = false;
    });
    final result = await AuthService.verifyRecoveryCode(
      email: _email.text,
      code: _screen._code,
      purpose: _screen._purpose,
      channel: _isSmsTab ? 'sms' : 'email',
      phone: _phone.text,
      token: widget.verificationToken,
    );
    if (!mounted) return;
    if (result.success && result.user != null) {
      if (!await SessionController.instance.updateUser(
        result.user!,
        expectedToken: widget.verificationToken,
      )) {
        if (mounted) {
          _screen.change(() {
            _screen._busy = false;
            _screen._error = 'Your session changed. Please log in again.';
          });
        }
        return;
      }
    }
    if (!mounted) return;
    _screen.change(() {
      _screen._busy = false;
      if (!result.success) {
        final message = result.message ?? 'Invalid verification code.';
        if (message.toLowerCase().contains('expired') ||
            _remaining(_expiryDeadline) == 0) {
          _expireCode();
        } else {
          _screen._error = message;
          _screen._invalidCode = message.toLowerCase().contains(
            'invalid verification code',
          );
        }
        return;
      }
      _screen._code =
          ''; // The code has been consumed. Never reuse it for password completion.
      _expiryDeadline = null;
      _screen._grant = result.recoveryGrant;
      _screen._username = result.recoveredUsername ?? '';
      _screen._step = _screen._purpose == 'password'
          ? _RecoveryStep.password
          : _RecoveryStep.complete;
    });
  }

  Future<void> _save() async {
    if (_screen._busy ||
        _screen._grant == null ||
        !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    _screen.change(() {
      _screen._busy = true;
      _screen._error = null;
    });
    final result = await AuthService.confirmPasswordReset(
      email: _email.text,
      recoveryGrant: _screen._grant!,
      newPassword: _password.text,
      confirmPassword: _confirmation.text,
      channel: _isSmsTab ? 'sms' : 'email',
      phone: _phone.text,
    );
    if (!mounted) return;
    _screen.change(() {
      _screen._busy = false;
      if (!result.success) {
        _screen._error = result.message;
        return;
      }
      _screen._grant = null;
      _password.clear();
      _confirmation.clear();
      _screen._step = _RecoveryStep.complete;
    });
  }

  String get _title => switch (_screen._step) {
    _RecoveryStep.email =>
      widget.verificationToken != null ? 'Verify Email' : 'Account Recovery',
    _RecoveryStep.code => 'Verify Your Account',
    _RecoveryStep.password => 'Create New Password',
    _RecoveryStep.complete =>
      _screen._purpose == 'password'
          ? 'Password Updated Successfully'
          : _screen._purpose == 'username'
          ? 'Username Recovered'
          : 'Email Verified',
  };

  Widget _plainTextAction({
    Key? key,
    required String label,
    required VoidCallback? onTap,
    Color color = _navy,
    FontWeight weight = FontWeight.w600,
    double fontSize = 13,
  }) => TextButton(
    key: key,
    onPressed: onTap,
    style: TextButton.styleFrom(
      foregroundColor: color,
      disabledForegroundColor: _muted,
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      textStyle: InterTypography.text(fontSize: fontSize, fontWeight: weight),
    ),
    child: Text(label, textAlign: TextAlign.center),
  );

  Widget _primaryButton() {
    final disabled =
        _screen._busy ||
        (_screen._step == _RecoveryStep.email && _contactCooldown > 0) ||
        (_screen._step == _RecoveryStep.code &&
            (_screen._expiry == 0
                ? _screen._cooldown > 0
                : _screen._code.length != 6));
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: _navy,
          foregroundColor: Colors.white,
          disabledBackgroundColor: _navy.withValues(alpha: 0.35),
          disabledForegroundColor: Colors.white.withValues(alpha: 0.9),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          minimumSize: const Size.fromHeight(48),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          textStyle: AppTypography.button.copyWith(fontSize: 14),
        ),
        onPressed: disabled
            ? null
            : () {
                switch (_screen._step) {
                  case _RecoveryStep.email:
                    _send();
                  case _RecoveryStep.code:
                    if (_screen._expiry == 0) {
                      _send();
                    } else {
                      _verify();
                    }
                  case _RecoveryStep.password:
                    _save();
                  case _RecoveryStep.complete:
                    Navigator.pop(context, true);
                }
              },
        child: _screen._busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(switch (_screen._step) {
                _RecoveryStep.email =>
                  _contactCooldown > 0
                      ? 'Send code in ${_formatTime(_contactCooldown)}'
                      : 'Send Verification Code',
                _RecoveryStep.code =>
                  _screen._expiry == 0 ? 'Request New Code' : 'Verify Code',
                _RecoveryStep.password => 'Update Password',
                _RecoveryStep.complete =>
                  widget.verificationToken == null
                      ? 'Back to Login'
                      : 'Continue',
              }),
      ),
    );
  }

  Widget _buildView(BuildContext context) => Theme(
    data: AppTypography.theme(
      ThemeData.light().copyWith(
        colorScheme: const ColorScheme.light(primary: _navy, secondary: _gold),
        textTheme: ThemeData.light().textTheme.apply(
          fontFamily: AppTypography.family,
          bodyColor: _ink,
          displayColor: _navy,
        ),
      ),
    ),
    child: PopScope(
      canPop: !_screen._busy,
      child: Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (widget.verificationToken == null &&
                          (_screen._step == _RecoveryStep.code ||
                              _screen._step == _RecoveryStep.password))
                        IconButton(
                          tooltip: 'Back to account recovery',
                          onPressed: _screen._busy ? null : _returnToContact,
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: _navy,
                          ),
                        ),
                      Expanded(
                        child: Text(
                          _title,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: _navy,
                            height: 1.25,
                          ),
                        ),
                      ),
                      if (_screen._step != _RecoveryStep.complete)
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: IconButton(
                            key: const ValueKey('recovery-close-button'),
                            padding: EdgeInsets.zero,
                            iconSize: 20,
                            color: _muted,
                            tooltip: 'Close',
                            onPressed: _screen._busy
                                ? null
                                : () => Navigator.pop(context, false),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (_screen._step == _RecoveryStep.email) ...[
                    if (widget.verificationToken == null) ...[
                      if (widget.allowUsernameRecovery) ...[
                        _purposeTabs(),
                        const SizedBox(height: 14),
                      ],
                      Text(
                        _isSmsTab
                            ? 'Use your registered mobile number to receive a verification code by SMS.'
                            : _screen._purpose == 'username'
                            ? 'Enter your registered email to recover your username.'
                            : 'Enter your registered email to reset your password.',
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: _muted,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (_screen._purpose == 'password') ...[
                        const Text(
                          'Recovery Method',
                          style: AppTypography.fieldLabel,
                        ),
                        const SizedBox(height: 8),
                        _channelTabs(),
                        const SizedBox(height: 16),
                      ],
                      if (_isSmsTab) ...[
                        _labeledField(
                          'Mobile Number *',
                          TextFormField(
                            key: const ValueKey('recovery-phone-input'),
                            controller: _phone,
                            enabled: !_screen._busy,
                            keyboardType: TextInputType.phone,
                            style: AppTypography.input.copyWith(
                              color: ProductFormStyle.ink,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9+\s-]'),
                              ),
                              LengthLimitingTextInputFormatter(16),
                            ],
                            decoration: _fieldDecoration(
                              'e.g., 09XX XXX XXXX',
                              helperText: 'Use your registered mobile number.',
                            ),
                            onChanged: (_) => _clearError(),
                            autovalidateMode:
                                AutovalidateMode.onUserInteraction,
                            validator: (value) {
                              final digits = (value ?? '').replaceAll(
                                RegExp(r'[\s\-()]'),
                                '',
                              );
                              return RegExp(
                                    r'^(?:\+?63|0)?9\d{9}$',
                                  ).hasMatch(digits)
                                  ? null
                                  : 'Enter a valid Philippine mobile number.';
                            },
                          ),
                        ),
                      ] else ...[
                        _labeledField(
                          'Email Address *',
                          TextFormField(
                            key: const ValueKey('recovery-email-input'),
                            controller: _email,
                            enabled: !_screen._busy,
                            keyboardType: TextInputType.emailAddress,
                            style: AppTypography.input.copyWith(
                              color: ProductFormStyle.ink,
                            ),
                            decoration: _fieldDecoration(
                              'Enter your email address',
                              helperText:
                                  'Use the email associated with your account.',
                            ),
                            onChanged: (_) => _clearError(),
                            autovalidateMode:
                                AutovalidateMode.onUserInteraction,
                            validator: (value) =>
                                value != null &&
                                    RegExp(
                                      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                    ).hasMatch(value.trim())
                                ? null
                                : 'Enter a valid email address.',
                          ),
                        ),
                      ],
                    ] else ...[
                      const Text(
                        'We will send a 6-digit verification code to your registered email.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: _muted,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: _surfaceTint,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _border),
                        ),
                        child: Text(
                          _maskedEmail,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _navy,
                          ),
                        ),
                      ),
                    ],
                  ],
                  if (_screen._step == _RecoveryStep.code) ...[
                    Text.rich(
                      TextSpan(
                        text: 'Enter the 6-digit code sent to ',
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: _muted,
                        ),
                        children: [
                          TextSpan(
                            text: _maskedEmail,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: _navy,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Verification Code',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _navy,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SixDigitCodeInput(
                      key: ValueKey(_screen._codeVersion),
                      enabled: !_screen._busy && _screen._expiry > 0,
                      invalid: _screen._invalidCode,
                      onChanged: (value) => _screen.change(() {
                        _screen._code = value;
                        _screen._error = null;
                        _screen._invalidCode = false;
                      }),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _screen._expiry > 0
                          ? 'Code expires in ${_formatTime(_screen._expiry)}'
                          : 'Code expired',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: _screen._expiry > 0 ? _muted : _errorRed,
                      ),
                    ),
                  ],
                  if (_screen._step == _RecoveryStep.password) ...[
                    const Text(
                      'Enter a new password for your account.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: _muted,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _labeledField(
                      'New Password *',
                      TextFormField(
                        controller: _password,
                        obscureText: !_screen._showPassword,
                        enabled: !_screen._busy,
                        style: AppTypography.input.copyWith(
                          color: ProductFormStyle.ink,
                        ),
                        onChanged: (_) {
                          _clearError();
                          if (_confirmation.text.isNotEmpty) {
                            _formKey.currentState?.validate();
                          }
                        },
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        validator: PasswordPolicy.validate,
                        decoration: _fieldDecoration(
                          'Enter new password',
                          helperText: PasswordPolicy.requirements,
                          helperMaxLines: 4,
                          suffixIcon: IconButton(
                            tooltip: _screen._showPassword
                                ? 'Hide password'
                                : 'Show password',
                            onPressed: () => _screen.change(
                              () => _screen._showPassword =
                                  !_screen._showPassword,
                            ),
                            icon: Icon(
                              _screen._showPassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _labeledField(
                      'Confirm New Password *',
                      TextFormField(
                        controller: _confirmation,
                        obscureText: !_screen._showConfirmation,
                        enabled: !_screen._busy,
                        style: AppTypography.input.copyWith(
                          color: ProductFormStyle.ink,
                        ),
                        onChanged: (_) => _clearError(),
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        validator: (value) => value == null || value.isEmpty
                            ? 'Confirm your password.'
                            : value == _password.text
                            ? null
                            : 'Passwords do not match.',
                        decoration: _fieldDecoration(
                          'Re-enter new password',
                          suffixIcon: IconButton(
                            tooltip: _screen._showConfirmation
                                ? 'Hide confirmation'
                                : 'Show confirmation',
                            onPressed: () => _screen.change(
                              () => _screen._showConfirmation =
                                  !_screen._showConfirmation,
                            ),
                            icon: Icon(
                              _screen._showConfirmation
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (_screen._step == _RecoveryStep.complete) ...[
                    const SizedBox(height: 10),
                    if (_screen._purpose == 'username') ...[
                      const Text(
                        'Username / School ID',
                        style: TextStyle(fontSize: 12.5, color: _muted),
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        _screen._username,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _navy,
                        ),
                      ),
                    ] else ...[
                      Center(
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: const BoxDecoration(
                            color: Color(0xFFE1F5EE),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            size: 28,
                            color: Color(0xFF085041),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _screen._purpose == 'password'
                            ? 'Your password has been changed.'
                            : 'Your recorded email is now verified.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: _ink,
                        ),
                      ),
                    ],
                  ],
                  if (_screen._error != null) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _screen._error!,
                        textAlign: _screen._step == _RecoveryStep.code
                            ? TextAlign.center
                            : TextAlign.start,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: _errorRed,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  _primaryButton(),
                  if (_screen._step == _RecoveryStep.code) ...[
                    if (_screen._expiry > 0) ...[
                      const SizedBox(height: 16),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            "Didn't receive the code? ",
                            style: TextStyle(fontSize: 13, color: _muted),
                          ),
                          _plainTextAction(
                            key: const ValueKey('recovery-resend-text'),
                            label: _screen._cooldown > 0
                                ? 'Resend in ${_formatTime(_screen._cooldown)}'
                                : 'Resend Code',
                            onTap: _screen._busy || _screen._cooldown > 0
                                ? null
                                : _send,
                          ),
                        ],
                      ),
                    ],
                    if (widget.verificationToken == null) ...[
                      const SizedBox(height: 10),
                      Center(
                        child: _plainTextAction(
                          key: const ValueKey('recovery-change-email-text'),
                          label: _isSmsTab
                              ? 'Change Mobile Number'
                              : 'Change Email Address',
                          color: _muted,
                          weight: FontWeight.w500,
                          fontSize: 12.5,
                          onTap: _screen._busy ? null : _returnToContact,
                        ),
                      ),
                    ],
                  ] else if (_screen._step != _RecoveryStep.complete) ...[
                    const SizedBox(height: 14),
                    Center(
                      child: _plainTextAction(
                        key: const ValueKey('recovery-cancel-text'),
                        label: 'Cancel',
                        color: _muted,
                        weight: FontWeight.w500,
                        fontSize: 13.5,
                        onTap: _screen._busy
                            ? null
                            : () => Navigator.pop(context, false),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
