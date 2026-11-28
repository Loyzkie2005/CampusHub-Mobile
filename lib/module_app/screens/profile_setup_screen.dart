import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../controllers/session_controller.dart';
import '../theme/app_typography.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/profile_setup_screen_controllers.dart';

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key, this.editingUser});
  final AuthUser? editingUser;

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  late final ProfileSetupScreenController _screen =
      ProfileSetupScreenController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<ProfileSetupScreenController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );

  static const _navy = Color(0xFF1A1851);

  final _institutionalIdFormKey = GlobalKey<FormState>();
  final _contactFormKey = GlobalKey<FormState>();
  final _institutionalIdController = TextEditingController();
  final _contactController = TextEditingController();
  final _yearSectionController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final user = widget.editingUser;
    if (user != null) {
      _screen._userType = user.userType;
      _screen._programId = user.programId;
      _screen._majorId = user.majorId;
      _institutionalIdController.text = user.userType == 'student'
          ? user.profileStudentId
          : user.institutionalId;
      _contactController.text = user.contactNumber;
      _yearSectionController.text = user.yearSection;
      _screen._section = 1;
    }
    for (final controller in [
      _institutionalIdController,
      _contactController,
      _yearSectionController,
    ]) {
      controller.addListener(_clearError);
    }
    _loadAcademic();
  }

  void _clearError() {
    if (_screen._error != null) _screen.change(() => _screen._error = null);
  }

  Future<void> _loadAcademic() async {
    _screen.change(() {
      _screen._academicLoading = true;
      _screen._academicError = null;
    });
    try {
      final data = await AuthService.academicOptions();
      if (!mounted) return;
      _screen.change(() {
        _screen._programs = (data['programs'] as List)
            .cast<Map<String, dynamic>>();
        _screen._majors = (data['majors'] as List).cast<Map<String, dynamic>>();
        _screen._academicLoading = false;
        if (_screen._programs.isEmpty) {
          _screen._academicError =
              'No programs configured. Contact the administrator.';
        }
      });
    } catch (_) {
      if (!mounted) return;
      _screen.change(() {
        _screen._academicLoading = false;
        _screen._academicError =
            'Unable to load programs. Check your connection and retry.';
      });
    }
  }

  List<Map<String, dynamic>> get _selectedMajors => _screen._majors
      .where((major) => major['program_id'] == _screen._programId)
      .toList();

  @override
  void dispose() {
    _screen.onDelete();
    _institutionalIdController.dispose();
    _contactController.dispose();
    _yearSectionController.dispose();
    super.dispose();
  }

  bool get _requiresInstitutionalId =>
      _screen._userType == 'student' || _screen._userType == 'faculty';

  Future<void> _handleBack() async {
    if (_screen._submitting) return;
    if (widget.editingUser != null && _screen._section <= 1) {
      Navigator.of(context).pop();
      return;
    }
    if (_screen._section > 0) {
      _screen.change(() {
        _screen._section -= 1;
        _screen._error = null;
      });
      return;
    }
    await SessionController.instance.clearUser();
    if (!mounted) return;
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  void _next() {
    if (_screen._userType == null) {
      _screen.change(
        () => _screen._error = 'Select an account type to continue.',
      );
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    _screen.change(() {
      _screen._section = 1;
      _screen._error = null;
      if (!_requiresInstitutionalId) {
        _institutionalIdController.clear();
      }
    });
  }

  void _nextToContact() {
    if (_screen._userType == 'student' &&
        (_screen._academicLoading || _screen._academicError != null)) {
      _screen.change(
        () => _screen._error =
            _screen._academicError ?? 'Wait for programs to load.',
      );
      return;
    }
    if (!(_institutionalIdFormKey.currentState?.validate() ?? false)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _screen.change(() {
      _screen._section = 2;
      _screen._error = null;
    });
  }

  Future<void> _finish() async {
    if (_screen._submitting ||
        !(_contactFormKey.currentState?.validate() ?? false)) {
      return;
    }

    final token = await SessionController.instance.loadChatToken();
    if (!mounted) return;
    if (token == null || token.isEmpty) {
      _screen.change(
        () => _screen._error = 'Your login expired. Please log in again.',
      );
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    _screen.change(() {
      _screen._submitting = true;
      _screen._error = null;
    });

    final result = await AuthService.completeProfile(
      token: token,
      userType: _screen._userType!,
      institutionalId: _institutionalIdController.text,
      contactNumber: _contactController.text,
      programId: _screen._userType == 'student' ? _screen._programId : null,
      majorId: _screen._userType == 'student' ? _screen._majorId : null,
      yearSection: _screen._userType == 'student'
          ? _yearSectionController.text
          : null,
    );
    if (!mounted) return;

    final user = result.user;
    if (!result.success || user == null) {
      _screen.change(() {
        _screen._submitting = false;
        _screen._error = result.message ?? 'Unable to save your profile.';
      });
      return;
    }

    final saved = await SessionController.instance.updateUser(
      user,
      chatToken: result.chatToken,
      expectedToken: token,
    );
    if (!mounted) return;
    if (!saved) {
      _screen.change(() {
        _screen._submitting = false;
        _screen._error = 'Your session changed. Please log in again.';
      });
      return;
    }
    if (widget.editingUser != null) {
      Navigator.of(context).pop(user);
      return;
    }
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.forUser(user), (_) => false);
  }

  Widget _buildView(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? const Color(0xFF24215F) : Colors.white;
    final foreground = isDark ? Colors.white : _navy;
    final muted = isDark ? Colors.white70 : const Color(0xFF64748B);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: surface,
        appBar: AppBar(
          toolbarHeight:
              56 *
              (MediaQuery.textScalerOf(context).scale(16) / 16).clamp(1, 2.5),
          backgroundColor: surface,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            onPressed: _screen._submitting ? null : _handleBack,
            icon: Icon(Icons.arrow_back, color: foreground),
            tooltip: 'Back',
          ),
          title: Text(
            widget.editingUser == null
                ? 'Additional Information'
                : 'Edit Profile',
            style: TextStyle(color: foreground, fontWeight: FontWeight.w700),
            maxLines: 2,
          ),
          centerTitle: true,
        ),
        bottomNavigationBar: widget.editingUser != null
            ? null
            : Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: ColoredBox(
                  color: surface,
                  child: SafeArea(
                    top: false,
                    child: Align(
                      heightFactor: 1,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
                          child: _primaryAction(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
        body: SafeArea(
          top: false,
          child: ColoredBox(
            color: surface,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
                  child: AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    child: _screen._section == 0
                        ? _buildTypeSection(foreground, muted, isDark)
                        : _requiresInstitutionalId && _screen._section == 1
                        ? _buildInstitutionalIdSection(
                            foreground,
                            muted,
                            isDark,
                          )
                        : _buildContactSection(foreground, muted, isDark),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _primaryAction() {
    final finishing =
        _screen._section != 0 &&
        !(_requiresInstitutionalId && _screen._section == 1);
    final style = FilledButton.styleFrom(
      backgroundColor: _navy,
      foregroundColor: Colors.white,
      minimumSize: const Size(double.infinity, 52),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      textStyle: AppTypography.cardTitle.copyWith(fontWeight: FontWeight.w700),
    );
    if (!finishing) {
      return FilledButton(
        key: const ValueKey('profile-setup-primary-action'),
        onPressed: _screen._submitting
            ? null
            : _screen._section == 0
            ? _next
            : _nextToContact,
        style: style,
        child: const Text('Next'),
      );
    }
    return FilledButton.icon(
      key: const ValueKey('profile-setup-primary-action'),
      onPressed: _screen._submitting ? null : _finish,
      style: style,
      icon: _screen._submitting
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.check, size: 19),
      label: Text(
        _screen._submitting
            ? 'Saving...'
            : widget.editingUser == null
            ? 'Finish'
            : 'Save Changes',
      ),
    );
  }

  Widget _buildTypeSection(Color foreground, Color muted, bool isDark) {
    return SizedBox(
      key: const ValueKey('account-type-section'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Tell us more about you',
            style: TextStyle(
              color: foreground,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Select how you will use CampusHub.',
            style: TextStyle(color: muted, fontSize: 14),
          ),
          const SizedBox(height: 24),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _screen._userType,
            decoration: _inputDecoration(
              hint: 'Select account type',
              icon: Icons.person_outline,
              isDark: isDark,
            ),
            items: const [
              DropdownMenuItem(value: 'student', child: Text('Student')),
              DropdownMenuItem(value: 'faculty', child: Text('Faculty')),
              DropdownMenuItem(value: 'guest', child: Text('Guest / Visitor')),
            ],
            onChanged: (value) => _screen.change(() {
              _screen._userType = value;
              _screen._error = null;
            }),
          ),
          if (_screen._error != null) _InlineError(message: _screen._error!),
          if (widget.editingUser != null) ...[
            const SizedBox(height: 34),
            _primaryAction(),
          ],
        ],
      ),
    );
  }

  Widget _buildInstitutionalIdSection(
    Color foreground,
    Color muted,
    bool isDark,
  ) {
    return SizedBox(
      key: const ValueKey('institutional-id-section'),
      child: Form(
        key: _institutionalIdFormKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _screen._userType == 'faculty'
                  ? 'Enter your faculty ID'
                  : 'Enter your student ID',
              style: TextStyle(
                color: foreground,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _screen._userType == 'faculty'
                  ? 'Provide your current faculty ID.'
                  : 'Provide your current student ID.',
              style: TextStyle(color: muted, fontSize: 14),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _institutionalIdController,
              textInputAction: TextInputAction.done,
              decoration: _inputDecoration(
                hint: _screen._userType == 'faculty'
                    ? 'Faculty ID'
                    : 'Student ID',
                icon: Icons.badge_outlined,
                isDark: isDark,
              ),
              onFieldSubmitted: (_) => _nextToContact(),
              validator: (value) {
                final id = value?.trim() ?? '';
                if (id.isEmpty) return 'This ID is required.';
                if (id.length < 5) return 'Enter a valid ID.';
                return null;
              },
            ),
            if (_screen._userType == 'student') ...[
              const SizedBox(height: 18),
              if (_screen._academicLoading)
                const LinearProgressIndicator(color: _navy),
              if (_screen._academicError != null) ...[
                Text(
                  _screen._academicError!,
                  style: TextStyle(color: foreground),
                ),
                TextButton(
                  onPressed: _loadAcademic,
                  child: const Text('Retry'),
                ),
              ],
              DropdownButtonFormField<int>(
                isExpanded: true,
                key: ValueKey(
                  'program-${_screen._programId}-${_screen._programs.length}',
                ),
                initialValue:
                    _screen._programs.any(
                      (item) => item['id'] == _screen._programId,
                    )
                    ? _screen._programId
                    : null,
                decoration:
                    _inputDecoration(
                      hint: 'Program *',
                      icon: Icons.school_outlined,
                      isDark: isDark,
                    ).copyWith(
                      labelText: 'Program *',
                      floatingLabelBehavior: FloatingLabelBehavior.auto,
                    ),
                items: _screen._programs
                    .map(
                      (program) => DropdownMenuItem<int>(
                        value: program['id'] as int,
                        child: Text(program['code'] as String),
                      ),
                    )
                    .toList(),
                onChanged: _screen._academicLoading
                    ? null
                    : (value) => _screen.change(() {
                        _screen._programId = value;
                        _screen._majorId = null;
                        _screen._error = null;
                      }),
                validator: (value) =>
                    value == null ? 'Select your program.' : null,
              ),
              if (_selectedMajors.isNotEmpty) ...[
                const SizedBox(height: 18),
                DropdownButtonFormField<int>(
                  key: ValueKey(
                    'major-${_screen._programId}-${_screen._majorId}-${_selectedMajors.length}',
                  ),
                  initialValue:
                      _selectedMajors.any(
                        (item) => item['id'] == _screen._majorId,
                      )
                      ? _screen._majorId
                      : null,
                  isExpanded: true,
                  decoration:
                      _inputDecoration(
                        hint: 'Major *',
                        icon: Icons.school_outlined,
                        isDark: isDark,
                      ).copyWith(
                        labelText: 'Major *',
                        floatingLabelBehavior: FloatingLabelBehavior.auto,
                      ),
                  items: _selectedMajors
                      .map(
                        (major) => DropdownMenuItem<int>(
                          value: major['id'] as int,
                          child: Text(
                            major['name'] as String,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => _screen.change(() {
                    _screen._majorId = value;
                    _screen._error = null;
                  }),
                  validator: (value) =>
                      value == null ? 'Select your BTLED major.' : null,
                ),
              ],
            ],
            if (_screen._error != null) _InlineError(message: _screen._error!),
            if (widget.editingUser != null) ...[
              const SizedBox(height: 34),
              _primaryAction(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildContactSection(Color foreground, Color muted, bool isDark) {
    return SizedBox(
      key: const ValueKey('contact-section'),
      child: Form(
        key: _contactFormKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Enter your phone number',
              style: TextStyle(
                color: foreground,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Provide your current contact number.',
              style: TextStyle(color: muted, fontSize: 14),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _contactController,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9+ -]')),
                LengthLimitingTextInputFormatter(16),
              ],
              decoration: _inputDecoration(
                hint: 'Phone number',
                icon: Icons.phone_outlined,
                isDark: isDark,
              ),
              onFieldSubmitted: (_) => _finish(),
              validator: (value) {
                final contact = (value ?? '').replaceAll(RegExp(r'[\s-]'), '');
                if (!RegExp(r'^(?:\+63|0)9\d{9}$').hasMatch(contact)) {
                  return 'Enter a valid Philippine mobile number.';
                }
                return null;
              },
            ),
            if (_screen._userType == 'student') ...[
              const SizedBox(height: 20),
              TextFormField(
                controller: _yearSectionController,
                key: const ValueKey('profile-year-section-input'),
                maxLength: 120,
                textInputAction: TextInputAction.done,
                decoration:
                    _inputDecoration(
                      hint: 'Enter your year and section',
                      icon: Icons.school_outlined,
                      isDark: isDark,
                    ).copyWith(
                      labelText: 'Year / Section',
                      helperText: 'Optional',
                      floatingLabelBehavior: FloatingLabelBehavior.auto,
                    ),
              ),
            ],
            if (_screen._error != null) _InlineError(message: _screen._error!),
            if (widget.editingUser != null) ...[
              const SizedBox(height: 34),
              _primaryAction(),
            ],
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    String? hint,
    required IconData icon,
    required bool isDark,
  }) {
    final borderColor = isDark ? Colors.white38 : const Color(0xFFCBD5E1);
    const radius = BorderRadius.all(Radius.circular(14));
    return InputDecoration(
      hintText: hint,
      errorMaxLines: 3,
      floatingLabelBehavior: FloatingLabelBehavior.never,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: _navy, width: 1.5),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: Color(0xFFDC2626)),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: Color(0xFFDC2626), width: 1.5),
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: Color(0xFFDC2626), size: 18),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
