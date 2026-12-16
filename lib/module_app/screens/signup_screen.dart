import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import '../validation/password_policy.dart';
import '../widgets/common/success_burst.dart';
import 'components/auth_form_shell.dart';
import 'components/campus_legal_dialog.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/signup_screen_controllers.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  late final SignUpScreenController _screen = SignUpScreenController(
    () => widget,
  );

  @override
  Widget build(BuildContext context) => GetBuilder<SignUpScreenController>(
    init: _screen,
    global: false,
    autoRemove: false,
    builder: (_) => _buildView(context),
  );

  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _studentIdController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  static const Color primaryNavy = AuthFormStyle.navy;

  @override
  void dispose() {
    _screen.onDelete();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _studentIdController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _signUp(BuildContext formContext) async {
    if (_screen._isSubmitting) return;

    _screen.change(_clearServerErrors);
    if (!Form.of(formContext).validate()) return;
    if (!_screen._agreedToTerms) {
      _screen.change(() {
        _screen._termsError =
            'Please agree to the Terms and Conditions and Privacy Policy.';
      });
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    _screen.change(() => _screen._isSubmitting = true);

    final result = await AuthService.signUp(
      firstName: _firstNameController.text,
      lastName: _lastNameController.text,
      studentId: _studentIdController.text,
      email: _emailController.text,
      password: _passwordController.text,
      confirmPassword: _confirmPasswordController.text,
    );

    if (!mounted) return;

    if (!result.success) {
      _showSignUpError(result.message ?? 'Account creation failed.');
      return;
    }

    _screen.change(() => _screen._isSubmitting = false);

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _AccountCreatedDialog(),
    );

    if (!mounted) return;

    Navigator.pop(
      context,
      result.user?.studentId ?? _studentIdController.text.trim(),
    );
  }

  void _clearServerErrors() {
    _screen._firstNameError = null;
    _screen._lastNameError = null;
    _screen._usernameError = null;
    _screen._emailError = null;
    _screen._passwordError = null;
    _screen._confirmPasswordError = null;
    _screen._termsError = null;
    _screen._generalError = null;
  }

  void _showSignUpError(String message) {
    final normalized = message.toLowerCase();

    _screen.change(() {
      _screen._isSubmitting = false;
      _clearServerErrors();

      if (normalized.contains('username') && normalized.contains('email')) {
        _screen._usernameError = message;
        _screen._emailError = message;
      } else if (normalized.contains('username') ||
          normalized.contains('student id')) {
        _screen._usernameError = message;
      } else if (normalized.contains('email')) {
        _screen._emailError = message;
      } else if (normalized.contains('do not match') ||
          normalized.contains('confirm password')) {
        _screen._confirmPasswordError = message;
      } else if (normalized.contains('password')) {
        _screen._passwordError = message;
      } else if (normalized.contains('first name')) {
        _screen._firstNameError = message;
      } else if (normalized.contains('last name')) {
        _screen._lastNameError = message;
      } else {
        _screen._generalError = message;
      }
    });
  }

  void _clearFieldError(VoidCallback clearError) {
    _screen.change(() {
      clearError();
      _screen._generalError = null;
    });
  }

  Widget _buildInlineError(String message) {
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: Color(0xFFEF4444), size: 16),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Color(0xFFEF4444), fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleTermsChanged(bool shouldAgree) async {
    if (!shouldAgree) {
      _screen.change(() {
        _screen._agreedToTerms = false;
        _screen._termsError = null;
      });
      return;
    }

    final accepted = await showCampusLegalDialog(context);
    if (!mounted) return;

    _screen.change(() {
      _screen._agreedToTerms = accepted;
      if (accepted) _screen._termsError = null;
    });
  }

  Future<void> _openTermsAndPrivacy() async {
    final accepted = await showCampusLegalDialog(context);
    if (!mounted || !accepted) return;

    _screen.change(() {
      _screen._agreedToTerms = true;
      _screen._termsError = null;
    });
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData? icon,
    bool obscure = false,
    VoidCallback? onToggleObscure,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization textCapitalization = TextCapitalization.none,
    List<TextInputFormatter>? inputFormatters,
    Widget? supporting,
    String? serverError,
    String? hintText,
    ValueChanged<String>? onChanged,
    String? Function(String?)? validator,
    TextInputAction textInputAction = TextInputAction.next,
  }) => AuthFormField(
    controller: controller,
    label: label,
    icon: icon,
    obscure: obscure,
    onToggleObscure: onToggleObscure,
    keyboardType: keyboardType,
    textCapitalization: textCapitalization,
    inputFormatters: inputFormatters,
    supporting: supporting,
    serverError: serverError,
    hintText: hintText,
    onChanged: onChanged,
    validator: validator,
    textInputAction: textInputAction,
  );

  Widget _buildView(BuildContext context) => AuthFormShell(
    page: 'signup',
    onBack: () => Navigator.pop(context),
    child: Form(
      child: Builder(
        builder: (formContext) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const AuthFormHeading(
              title: 'Create Account',
              subtitle: 'Create your account to get started.',
            ),
            // First Name & Last Name Row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildField(
                    controller: _firstNameController,
                    label: 'First Name',
                    hintText: 'First Name',
                    icon: null,
                    serverError: _screen._firstNameError,
                    onChanged: (_) {
                      if (_screen._firstNameError != null) {
                        _clearFieldError(() => _screen._firstNameError = null);
                      }
                    },
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: const [_InitialUppercaseFormatter()],
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Required' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildField(
                    controller: _lastNameController,
                    label: 'Last Name',
                    hintText: 'Last Name',
                    icon: null,
                    serverError: _screen._lastNameError,
                    onChanged: (_) {
                      if (_screen._lastNameError != null) {
                        _clearFieldError(() => _screen._lastNameError = null);
                      }
                    },
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: const [_InitialUppercaseFormatter()],
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Required' : null,
                  ),
                ),
              ],
            ),

            // Username Field
            _buildField(
              controller: _studentIdController,
              label: 'Username',
              icon: Icons.badge_outlined,
              serverError: _screen._usernameError,
              onChanged: (_) {
                if (_screen._usernameError != null) {
                  _clearFieldError(() => _screen._usernameError = null);
                }
              },
              validator: (v) {
                final value = v?.trim() ?? '';
                if (value.isEmpty) {
                  return 'Please enter a username';
                }
                if (value.length < 3) {
                  return 'At least 3 characters';
                }
                return null;
              },
            ),

            // Email Field
            _buildField(
              controller: _emailController,
              label: 'Email',
              icon: Icons.email_outlined,
              serverError: _screen._emailError,
              onChanged: (_) {
                if (_screen._emailError != null) {
                  _clearFieldError(() => _screen._emailError = null);
                }
              },
              keyboardType: TextInputType.emailAddress,
              validator: (v) {
                if (v == null || v.isEmpty) {
                  return 'Please enter your email';
                }
                if (!v.contains('@')) {
                  return 'Enter a valid email';
                }
                return null;
              },
            ),

            // Password Field
            _buildField(
              controller: _passwordController,
              label: 'Password',
              icon: Icons.lock_outline,
              serverError: _screen._passwordError,
              onChanged: (_) {
                if (_screen._passwordError != null) {
                  _clearFieldError(() => _screen._passwordError = null);
                }
              },
              obscure: _screen._obscurePassword,
              keyboardType: TextInputType.visiblePassword,
              supporting: Text(
                PasswordPolicy.requirements,
                style: AuthFormStyle.text(
                  size: 12,
                  color: Theme.of(formContext).colorScheme.onSurfaceVariant,
                ),
              ),
              onToggleObscure: () => _screen.change(
                () => _screen._obscurePassword = !_screen._obscurePassword,
              ),
              validator: PasswordPolicy.validate,
            ),

            // Confirm Password Field
            _buildField(
              controller: _confirmPasswordController,
              label: 'Confirm Password',
              textInputAction: TextInputAction.done,
              icon: Icons.lock_outline,
              serverError: _screen._confirmPasswordError,
              onChanged: (_) {
                if (_screen._confirmPasswordError != null) {
                  _clearFieldError(() => _screen._confirmPasswordError = null);
                }
              },
              obscure: _screen._obscureConfirm,
              keyboardType: TextInputType.visiblePassword,
              onToggleObscure: () => _screen.change(
                () => _screen._obscureConfirm = !_screen._obscureConfirm,
              ),
              validator: (v) {
                if (v == null || v.isEmpty) {
                  return 'Please confirm your password';
                }
                if (v != _passwordController.text) {
                  return 'Passwords do not match';
                }
                return null;
              },
            ),

            Row(
              key: const Key('signup-terms-row'),
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 32,
                  height: 48,
                  child: Checkbox(
                    key: const Key('signup-terms-checkbox'),
                    value: _screen._agreedToTerms,
                    onChanged: _screen._isSubmitting
                        ? null
                        : (value) => _handleTermsChanged(value ?? false),
                    activeColor: Theme.of(formContext).colorScheme.primary,
                    checkColor: Theme.of(formContext).colorScheme.onPrimary,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: TextButton(
                    key: const Key('signup-terms-link'),
                    onPressed: _screen._isSubmitting
                        ? null
                        : _openTermsAndPrivacy,
                    style: AuthFormStyle.linkButton(formContext).copyWith(
                      alignment: Alignment.centerLeft,
                      padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text.rich(
                        TextSpan(
                          text: 'I agree to the ',
                          children: [
                            TextSpan(
                              text: 'Terms and Conditions',
                              style: AuthFormStyle.text(
                                size: 12,
                                weight: FontWeight.w600,
                                color: Theme.of(
                                  formContext,
                                ).colorScheme.onSurface,
                              ).copyWith(decoration: TextDecoration.underline),
                            ),
                            const TextSpan(text: ' and '),
                            TextSpan(
                              text: 'Privacy Policy',
                              style: AuthFormStyle.text(
                                size: 12,
                                weight: FontWeight.w600,
                                color: Theme.of(
                                  formContext,
                                ).colorScheme.onSurface,
                              ).copyWith(decoration: TextDecoration.underline),
                            ),
                          ],
                        ),
                        key: const Key('signup-terms-label'),
                        maxLines: 1,
                        softWrap: false,
                        style: AuthFormStyle.text(
                          size: 12,
                          color: Theme.of(
                            formContext,
                          ).colorScheme.onSurfaceVariant,
                        ).copyWith(letterSpacing: 0),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_screen._termsError != null)
              _buildInlineError(_screen._termsError!),
            if (_screen._generalError != null)
              _buildInlineError(_screen._generalError!),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _screen._isSubmitting
                  ? null
                  : () => _signUp(formContext),
              style: AuthFormStyle.primaryButton,
              child: _screen._isSubmitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: primaryNavy,
                      ),
                    )
                  : const Text('Sign Up'),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Already have an account?',
                  style: AuthFormStyle.text(
                    size: 13,
                    color: Theme.of(formContext).colorScheme.onSurfaceVariant,
                  ),
                ),
                TextButton(
                  onPressed: _screen._isSubmitting
                      ? null
                      : () {
                          FocusManager.instance.primaryFocus?.unfocus();
                          Navigator.pop(context);
                        },
                  style: AuthFormStyle.linkButton(formContext),
                  child: const Text('Log In'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _InitialUppercaseFormatter extends TextInputFormatter {
  const _InitialUppercaseFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;

    final formatted =
        newValue.text[0].toUpperCase() + newValue.text.substring(1);
    return newValue.copyWith(text: formatted, composing: TextRange.empty);
  }
}

class _AccountCreatedDialog extends StatelessWidget {
  const _AccountCreatedDialog();

  @override
  Widget build(BuildContext context) {
    final colors = AuthFormStyle.theme(Theme.of(context)).colorScheme;
    const check = ExcludeSemantics(child: SuccessBurst(size: 112));
    final title = Semantics(
      header: true,
      child: Text(
        'Account created',
        textAlign: TextAlign.center,
        style: AuthFormStyle.text(
          size: 20,
          weight: FontWeight.w700,
          color: colors.onSurface,
        ),
      ),
    );
    return Dialog(
      backgroundColor: colors.surface,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      constraints: const BoxConstraints(maxWidth: 360),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final shortAndWide =
              constraints.maxHeight < 280 && constraints.maxWidth >= 340;
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    child: shortAndWide
                        ? Row(
                            children: [
                              check,
                              const SizedBox(width: 12),
                              Expanded(child: title),
                            ],
                          )
                        : Column(
                            children: [check, const SizedBox(height: 8), title],
                          ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: AuthFormStyle.primaryButton,
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Log In'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
