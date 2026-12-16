import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../controllers/session_controller.dart';
import '../theme/app_typography.dart';
import '../widgets/seller/product_step_timeline.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/profile_setup_screen_controllers.dart';

class OnboardingColors {
  static const navy = Color(0xFF1A1851);
  static const ink = Color(0xFF17172A);
  static const mutedFill = Color(0xFFEEF0F8);
  static const border = Color(0xFFE2E8F0);
  static const successBg = Color(0xFFE1F5EE);
  static const success = Color(0xFF085041);
  static const error = Color(0xFFDC2626);
}

class OnboardingStepAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const OnboardingStepAppBar({
    super.key,
    required this.step,
    this.totalSteps = 4,
    this.onBack,
    this.title = 'Set Up Profile',
    this.showProgress = true,
  });

  final int step;
  final int totalSteps;
  final VoidCallback? onBack;
  final String title;
  final bool showProgress;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: 56,
      leadingWidth: 48,
      titleSpacing: 0,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: IconButton(
        onPressed: onBack,
        icon: const Icon(Icons.arrow_back, color: OnboardingColors.navy),
        tooltip: 'Back',
      ),
      title: Text(
        title,
        style: AppTypography.screenHeader.copyWith(color: OnboardingColors.navy),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      actions: const [SizedBox(width: 48)],
      centerTitle: true,
    );
  }
}

class OnboardingStepProgressBar extends StatelessWidget {
  const OnboardingStepProgressBar({
    super.key,
    required this.step,
    this.totalSteps = 4,
  });

  final int step;
  final int totalSteps;

  static const labels = ['Account Type', 'Details', 'Contact', 'Interests'];

  @override
  Widget build(BuildContext context) {
    // Same numbered stepper as the Add Product form.
    final current = (step - 1).clamp(0, labels.length - 1);
    return ColoredBox(
      color: Colors.white,
      child: Align(
        heightFactor: 1,
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 2, 22, 12),
            child: Semantics(
              liveRegion: true,
              label: 'Step $step of $totalSteps',
              child: Container(
                padding: const EdgeInsets.only(bottom: 14),
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                ),
                child: ExcludeSemantics(
                  child: ProductStepTimeline(
                    current: current,
                    labels: labels,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class OnboardingBottomBar extends StatelessWidget {
  const OnboardingBottomBar({
    super.key,
    required this.buttonKey,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.topAction,
    this.includeKeyboardInset = true,
  });

  final Key buttonKey;
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final Widget? topAction;
  final bool includeKeyboardInset;

  @override
  Widget build(BuildContext context) {
    final bottomInset = includeKeyboardInset
        ? MediaQuery.viewInsetsOf(context).bottom
        : 0.0;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ColoredBox(
        color: Colors.white,
        child: SafeArea(
          top: false,
          child: Align(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (topAction != null) ...[
                      topAction!,
                      const SizedBox(height: 4),
                    ],
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: buttonKey,
                        onPressed: busy ? null : onPressed,
                        style: FilledButton.styleFrom(
                          backgroundColor: OnboardingColors.navy,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: OnboardingColors.mutedFill,
                          disabledForegroundColor:
                              OnboardingColors.navy.withValues(alpha: 0.4),
                          minimumSize: const Size(double.infinity, 52),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          textStyle: AppTypography.button,
                        ),
                        child: busy
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(label),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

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

  static const _navy = OnboardingColors.navy;
  static const _ink = OnboardingColors.ink;

  final _institutionalIdFormKey = GlobalKey<FormState>();
  final _contactFormKey = GlobalKey<FormState>();
  final _institutionalIdFieldKey = GlobalKey<FormFieldState<String>>();
  final _programFieldKey = GlobalKey<FormFieldState<int>>();
  final _majorFieldKey = GlobalKey<FormFieldState<int>>();
  final _contactFieldKey = GlobalKey<FormFieldState<String>>();

  final _institutionalIdController = TextEditingController();
  final _contactController = TextEditingController();
  final _yearSectionController = TextEditingController();

  final _institutionalIdFocus = FocusNode();
  final _contactFocus = FocusNode();

  static String formatContactForInput(String stored) {
    final cleaned = stored.replaceAll(RegExp(r'[\s-]'), '');
    if (cleaned.startsWith('+630')) return cleaned.substring(4);
    if (cleaned.startsWith('+63')) return cleaned.substring(3);
    if (cleaned.startsWith('63') && cleaned.length == 12) {
      return cleaned.substring(2);
    }
    if (cleaned.startsWith('09')) return cleaned.substring(1);
    return stored.trim();
  }

  static String normalizeContactNumber(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[\s-]'), '');
    if (cleaned.startsWith('+63')) return cleaned;
    if (cleaned.startsWith('63') && cleaned.length == 12) return '+$cleaned';
    if (cleaned.startsWith('0')) return cleaned;
    if (cleaned.startsWith('9')) return '+63$cleaned';
    return cleaned;
  }

  static String formatProgramLabel(Map<String, dynamic> program) {
    final code = (program['code']?.toString() ?? '').trim();
    final rawName = (program['name']?.toString() ?? '').trim();
    const fullNames = <String, String>{
      'BSIT': 'BS Information Technology',
      'BFPT': 'BS Food Processing Technology',
      'BTLED': 'Bachelor of Technology and Livelihood Education',
    };
    final upper = code.toUpperCase();
    final mapped = fullNames[upper];
    if (mapped != null) return '$mapped ($upper)';
    if (rawName.isNotEmpty && code.isNotEmpty && !rawName.contains(code)) {
      return '$rawName ($code)';
    }
    return rawName.isNotEmpty ? rawName : code;
  }

  static String _initialIdForUser(AuthUser user) {
    if (user.userType == 'student') {
      if (user.profileStudentId.trim().isNotEmpty) {
        return user.profileStudentId.trim();
      }
      if (user.institutionalId.trim().isNotEmpty) {
        return user.institutionalId.trim();
      }
      return user.studentId.trim();
    }
    return user.institutionalId.trim();
  }

  String get _existingEditingId {
    final user = widget.editingUser;
    return user == null ? '' : _initialIdForUser(user);
  }

  bool get _isPhoneOnlyEdit {
    final user = widget.editingUser;
    if (user == null || !user.profileCompleted) return false;
    if (_screen._userType != user.userType) return false;
    if (_institutionalIdController.text.trim().toLowerCase() !=
        _existingEditingId.toLowerCase()) {
      return false;
    }
    if (user.userType == 'student') {
      if (_screen._programId != user.programId ||
          _screen._majorId != user.majorId ||
          _yearSectionController.text.trim() != user.yearSection.trim()) {
        return false;
      }
    }
    return true;
  }

  static bool _isDetailsErrorMessage(String message) {
    final normalized = message.toLowerCase();
    return normalized.contains('student id') ||
        normalized.contains('faculty id') ||
        normalized.contains('student or faculty id') ||
        normalized.contains('program') ||
        normalized.contains('major') ||
        normalized.contains('year / section') ||
        normalized.contains('year/section');
  }

  @override
  void initState() {
    super.initState();
    final user = widget.editingUser;
    if (user != null) {
      _screen._userType = user.userType;
      _screen._programId = user.programId;
      _screen._majorId = user.majorId;
      _institutionalIdController.text = _initialIdForUser(user);
      _contactController.text = formatContactForInput(user.contactNumber);
      _yearSectionController.text = user.yearSection;
      _screen._section = user.userType == 'guest' ? 2 : 1;
    }
    _institutionalIdController.addListener(_onIdChanged);
    _contactController.addListener(_onContactChanged);
    _yearSectionController.addListener(_clearError);
    _institutionalIdFocus.addListener(() {
      if (!_institutionalIdFocus.hasFocus && !_screen._idTouched) {
        _screen.change(() => _screen._idTouched = true);
        _institutionalIdFieldKey.currentState?.validate();
      }
    });
    _contactFocus.addListener(() {
      if (!_contactFocus.hasFocus && !_screen._contactTouched) {
        _screen.change(() => _screen._contactTouched = true);
        _contactFieldKey.currentState?.validate();
      }
    });
    _loadAcademic();
  }

  void _onIdChanged() {
    if (!_screen._idTouched && _institutionalIdController.text.isNotEmpty) {
      _screen._idTouched = true;
    }
    _screen.change(() => _screen._error = null);
  }

  void _onContactChanged() {
    if (!_screen._contactTouched && _contactController.text.isNotEmpty) {
      _screen._contactTouched = true;
    }
    _screen.change(() => _screen._error = null);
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
    _institutionalIdFocus.dispose();
    _contactFocus.dispose();
    super.dispose();
  }

  bool get _requiresInstitutionalId =>
      _screen._userType == 'student' || _screen._userType == 'faculty';

  String? _validateInstitutionalId(String? value) {
    final id = value?.trim() ?? '';
    if (id.isEmpty) return 'This ID is required.';
    final existingId = _existingEditingId;
    if (existingId.isNotEmpty &&
        id.toLowerCase() == existingId.toLowerCase()) {
      return null;
    }
    if (id.length < 5) return 'Enter a valid ID.';
    return null;
  }

  String? _validateContact(String? value) {
    final contact = normalizeContactNumber(value ?? '');
    if (!RegExp(r'^(?:\+63|0)9\d{9}$').hasMatch(contact)) {
      return 'Enter a valid Philippine mobile number.';
    }
    return null;
  }

  bool get _isDetailsValid {
    if (_validateInstitutionalId(_institutionalIdController.text) != null) {
      return false;
    }
    if (_screen._userType != 'student') return true;
    if (_screen._academicLoading || _screen._academicError != null) {
      return false;
    }
    final hasProgram = _screen._programs.any(
      (item) => item['id'] == _screen._programId,
    );
    if (!hasProgram) return false;
    if (_selectedMajors.isNotEmpty) {
      return _selectedMajors.any((item) => item['id'] == _screen._majorId);
    }
    return true;
  }

  bool get _isCurrentStepValid {
    if (_screen._section == 0) return _screen._userType != null;
    if (_requiresInstitutionalId && _screen._section == 1) {
      return _isDetailsValid;
    }
    return _validateContact(_contactController.text) == null;
  }

  int get _currentStepNumber {
    if (_screen._section == 0) return 1;
    if (_requiresInstitutionalId && _screen._section == 1) return 2;
    return 3;
  }

  Future<void> _handleBack() async {
    if (_screen._submitting) return;
    if (widget.editingUser != null &&
        (_screen._section <= 1 || !_requiresInstitutionalId)) {
      Navigator.of(context).pop();
      return;
    }
    if (_screen._section > 0) {
      _screen.change(() {
        _screen._section = !_requiresInstitutionalId && _screen._section == 2
            ? 0
            : _screen._section - 1;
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
      _screen._section = _requiresInstitutionalId ? 1 : 2;
      _screen._error = null;
      if (!_requiresInstitutionalId) {
        _institutionalIdController.clear();
      }
    });
  }

  void _nextToContact() {
    _screen.change(() {
      _screen._detailsSubmitted = true;
      _screen._idTouched = true;
      _screen._programTouched = true;
      _screen._majorTouched = true;
    });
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
    _screen.change(() {
      _screen._contactSubmitted = true;
      _screen._contactTouched = true;
    });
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
      contactNumber: normalizeContactNumber(_contactController.text),
      programId: _screen._userType == 'student' ? _screen._programId : null,
      majorId: _screen._userType == 'student' ? _screen._majorId : null,
      yearSection: _screen._userType == 'student'
          ? _yearSectionController.text
          : null,
      contactOnly: _isPhoneOnlyEdit,
    );
    if (!mounted) return;

    final user = result.user;
    if (!result.success || user == null) {
      final message = result.message ?? 'Unable to save your profile.';
      _screen.change(() {
        _screen._submitting = false;
        if (_requiresInstitutionalId &&
            _screen._section == 2 &&
            _isDetailsErrorMessage(message)) {
          _screen._section = 1;
          _screen._detailsSubmitted = true;
          _screen._idTouched = true;
        }
        _screen._error = message;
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
    final step = _currentStepNumber;
    final finishing =
        _screen._section != 0 &&
        !(_requiresInstitutionalId && _screen._section == 1);
    final buttonLabel = finishing && widget.editingUser != null
        ? 'Finish'
        : 'Next';
    final VoidCallback? action = !_isCurrentStepValid
        ? null
        : _screen._section == 0
        ? _next
        : (_requiresInstitutionalId && _screen._section == 1)
        ? _nextToContact
        : _finish;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: OnboardingStepAppBar(
          step: step,
          onBack: _screen._submitting ? null : _handleBack,
        ),
        bottomNavigationBar: OnboardingBottomBar(
          buttonKey: const ValueKey('profile-setup-primary-action'),
          label: buttonLabel,
          busy: _screen._submitting,
          onPressed: action,
        ),
        body: SafeArea(
          top: false,
          child: ColoredBox(
            color: Colors.white,
            child: Column(
              children: [
                OnboardingStepProgressBar(step: step),
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
                        child: AnimatedSwitcher(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 180),
                          child: _screen._section == 0
                              ? _buildTypeSection()
                              : _requiresInstitutionalId &&
                                    _screen._section == 1
                              ? _buildInstitutionalIdSection()
                              : _buildContactSection(),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTypeSection() {
    const options = [
      (
        value: 'student',
        title: 'Student',
        hint: 'Buy, sell and book with your student account.',
        icon: Icons.school_outlined,
      ),
      (
        value: 'faculty',
        title: 'Faculty',
        hint: 'Book facilities and request services.',
        icon: Icons.work_outline_rounded,
      ),
      (
        value: 'guest',
        title: 'Guest / Visitor',
        hint: 'Browse and buy from campus sellers.',
        icon: Icons.person_outline_rounded,
      ),
    ];

    return SizedBox(
      key: const ValueKey('account-type-section'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Choose Your Account Type',
            style: TextStyle(
              fontFamily: AppTypography.family,
              color: _navy,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Select how you will use CampusHub.',
            style: TextStyle(
              fontFamily: AppTypography.family,
              color: _ink,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 20),
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            _AccountTypeCard(
              key: ValueKey('account-type-${options[i].value}'),
              icon: options[i].icon,
              title: options[i].title,
              hint: options[i].hint,
              selected: _screen._userType == options[i].value,
              onTap: () => _screen.change(() {
                _screen._userType = options[i].value;
                _screen._error = null;
              }),
            ),
          ],
          if (_screen._error != null) _InlineError(message: _screen._error!),
        ],
      ),
    );
  }

  Widget _sheetHeader(String title, String subtitle) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: AppTypography.family,
            color: _navy,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(
            fontFamily: AppTypography.family,
            color: _ink,
            fontSize: 13,
          ),
        ),
      ],
    ),
  );

  /// Card-style option (same pattern as the Account Type cards).
  Widget _pickerOption({
    required Key key,
    String code = '',
    required String title,
    required bool selected,
    required VoidCallback onTap,
  }) => Material(
    key: key,
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(
        color: selected ? _navy : OnboardingColors.border,
        width: selected ? 1.5 : 1,
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            if (code.isNotEmpty) ...[
              Container(
                width: 54,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF0F8),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  code,
                  maxLines: 1,
                  style: const TextStyle(
                    fontFamily: AppTypography.family,
                    color: _navy,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontFamily: AppTypography.family,
                  color: _navy,
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? _navy : Colors.white,
                border: Border.all(
                  color: selected ? _navy : OnboardingColors.border,
                  width: 1.5,
                ),
              ),
              child: selected
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : null,
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _openProgramSheet() async {
    if (_screen._academicLoading || _screen._programs.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(top: 10),
                  decoration: BoxDecoration(
                    color: OnboardingColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              _sheetHeader('Select Program', 'Choose the program you\'re enrolled in.'),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: _screen._programs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, index) {
                    final program = _screen._programs[index];
                    final id = program['id'] as int;
                    final code = (program['code']?.toString() ?? '')
                        .trim()
                        .toUpperCase();
                    var name = formatProgramLabel(program);
                    if (code.isNotEmpty && name.endsWith(' ($code)')) {
                      name = name.substring(0, name.length - code.length - 3);
                    }
                    return _pickerOption(
                      key: ValueKey('program-option-$id'),
                      code: code,
                      title: name,
                      selected: id == _screen._programId,
                      onTap: () => Navigator.of(sheetContext).pop(id),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    _screen.change(() {
      _screen._programTouched = true;
      if (picked != null) {
        _screen._programId = picked;
        _screen._majorId = null;
        _screen._majorTouched = false;
        _screen._error = null;
      }
    });
    if (picked != null) {
      _programFieldKey.currentState?.didChange(picked);
      _majorFieldKey.currentState?.didChange(null);
    }
    _programFieldKey.currentState?.validate();
  }

  Future<void> _openMajorSheet() async {
    final majors = _selectedMajors;
    if (majors.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(top: 10),
                  decoration: BoxDecoration(
                    color: OnboardingColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              _sheetHeader('Select Major', 'Choose your BTLED major.'),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: majors.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, index) {
                    final major = majors[index];
                    final id = major['id'] as int;
                    return _pickerOption(
                      key: ValueKey('major-option-$id'),
                      title: major['name']?.toString() ?? '',
                      selected: id == _screen._majorId,
                      onTap: () => Navigator.of(sheetContext).pop(id),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    _screen.change(() {
      _screen._majorTouched = true;
      if (picked != null) {
        _screen._majorId = picked;
        _screen._error = null;
      }
    });
    if (picked != null) {
      _majorFieldKey.currentState?.didChange(picked);
    }
    _majorFieldKey.currentState?.validate();
  }

  Widget _buildInstitutionalIdSection() {
    final isStudent = _screen._userType == 'student';
    final selectedProgram = _screen._programs
        .where((item) => item['id'] == _screen._programId)
        .firstOrNull;
    final selectedMajor = _selectedMajors
        .where((item) => item['id'] == _screen._majorId)
        .firstOrNull;

    return SizedBox(
      key: const ValueKey('institutional-id-section'),
      child: Form(
        key: _institutionalIdFormKey,
        autovalidateMode: AutovalidateMode.disabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isStudent ? 'Your Student Details' : 'Your Faculty Details',
              style: const TextStyle(
                fontFamily: AppTypography.family,
                color: _navy,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isStudent
                  ? 'Provide your current student ID, program and section.'
                  : 'Provide your current faculty ID.',
              style: const TextStyle(
                fontFamily: AppTypography.family,
                color: _ink,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 20),
            _fieldLabel(isStudent ? 'Student ID' : 'Faculty ID', required: true),
            TextFormField(
              key: _institutionalIdFieldKey,
              focusNode: _institutionalIdFocus,
              controller: _institutionalIdController,
              textInputAction: TextInputAction.next,
              autovalidateMode:
                  (_screen._idTouched || _screen._detailsSubmitted)
                  ? AutovalidateMode.always
                  : AutovalidateMode.disabled,
              style: const TextStyle(
                fontFamily: AppTypography.family,
                color: _ink,
                fontSize: 15,
              ),
              decoration: _inputDecoration(
                hint: isStudent ? 'e.g., 2023304753' : 'Enter your faculty ID',
                icon: Icons.badge_outlined,
              ),
              onFieldSubmitted: (_) => isStudent ? null : _nextToContact(),
              validator: _validateInstitutionalId,
            ),
            if (isStudent) ...[
              const SizedBox(height: 16),
              if (_screen._academicLoading)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(
                    color: _navy,
                    backgroundColor: OnboardingColors.mutedFill,
                  ),
                ),
              if (_screen._academicError != null) ...[
                Text(
                  _screen._academicError!,
                  style: const TextStyle(
                    fontFamily: AppTypography.family,
                    color: _ink,
                    fontSize: 13,
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _loadAcademic,
                    child: const Text('Retry'),
                  ),
                ),
              ],
              _fieldLabel('Program', required: true),
              FormField<int>(
                key: _programFieldKey,
                initialValue: selectedProgram?['id'] as int?,
                autovalidateMode:
                    (_screen._programTouched || _screen._detailsSubmitted)
                    ? AutovalidateMode.always
                    : AutovalidateMode.disabled,
                validator: (_) => _screen._programs.any(
                  (item) => item['id'] == _screen._programId,
                )
                    ? null
                    : 'Select your program.',
                builder: (state) => InkWell(
                  key: const ValueKey('profile-program-picker'),
                  borderRadius: BorderRadius.circular(14),
                  onTap: _screen._academicLoading || _screen._programs.isEmpty
                      ? null
                      : _openProgramSheet,
                  child: InputDecorator(
                    isEmpty: selectedProgram == null,
                    decoration: _inputDecoration(
                      hint: 'Select your program',
                      icon: Icons.school_outlined,
                    ).copyWith(
                      errorText: state.errorText,
                      suffixIcon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: _navy,
                      ),
                    ),
                    child: Text(
                      selectedProgram == null
                          ? ''
                          : formatProgramLabel(selectedProgram),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: AppTypography.family,
                        color: _ink,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ),
              if (_selectedMajors.isNotEmpty) ...[
                const SizedBox(height: 16),
                _fieldLabel('Major', required: true),
                FormField<int>(
                  key: _majorFieldKey,
                  initialValue: selectedMajor?['id'] as int?,
                  autovalidateMode:
                      (_screen._majorTouched || _screen._detailsSubmitted)
                      ? AutovalidateMode.always
                      : AutovalidateMode.disabled,
                  validator: (_) => _selectedMajors.any(
                    (item) => item['id'] == _screen._majorId,
                  )
                      ? null
                      : 'Select your BTLED major.',
                  builder: (state) => InkWell(
                    key: const ValueKey('profile-major-picker'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: _openMajorSheet,
                    child: InputDecorator(
                      isEmpty: selectedMajor == null,
                      decoration: _inputDecoration(
                        hint: 'Select your major',
                        icon: Icons.school_outlined,
                      ).copyWith(
                        errorText: state.errorText,
                        suffixIcon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: _navy,
                        ),
                      ),
                      child: Text(
                        selectedMajor == null
                            ? ''
                            : (selectedMajor['name']?.toString() ?? ''),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: AppTypography.family,
                          color: _ink,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              _fieldLabel('Year / Section (Optional)'),
              TextFormField(
                controller: _yearSectionController,
                key: const ValueKey('profile-year-section-input'),
                maxLength: 120,
                buildCounter: (
                  _, {
                  required currentLength,
                  required isFocused,
                  maxLength,
                }) => null,
                textInputAction: TextInputAction.done,
                style: const TextStyle(
                  fontFamily: AppTypography.family,
                  color: _ink,
                  fontSize: 15,
                ),
                decoration: _inputDecoration(
                  hint: () {
                    final code = (selectedProgram?['code']?.toString() ?? '')
                        .trim()
                        .toUpperCase();
                    return code.isEmpty
                        ? 'e.g., 4A'
                        : 'e.g., 4A (shows as $code 4A)';
                  }(),
                  icon: Icons.groups_outlined,
                ),
              ),
            ],
            if (_screen._error != null) _InlineError(message: _screen._error!),
          ],
        ),
      ),
    );
  }

  Widget _buildContactSection() {
    return SizedBox(
      key: const ValueKey('contact-section'),
      child: Form(
        key: _contactFormKey,
        autovalidateMode: AutovalidateMode.disabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Your Contact Number',
              style: TextStyle(
                fontFamily: AppTypography.family,
                color: _navy,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Provide your current contact number.',
              style: TextStyle(
                fontFamily: AppTypography.family,
                color: _ink,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 20),
            _fieldLabel('Phone Number', required: true),
            TextFormField(
              key: _contactFieldKey,
              focusNode: _contactFocus,
              controller: _contactController,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              autovalidateMode:
                  (_screen._contactTouched || _screen._contactSubmitted)
                  ? AutovalidateMode.always
                  : AutovalidateMode.disabled,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9+ -]')),
                LengthLimitingTextInputFormatter(16),
              ],
              style: const TextStyle(
                fontFamily: AppTypography.family,
                color: _ink,
                fontSize: 15,
              ),
              decoration: _inputDecoration(
                hint: '9XX XXX XXXX',
                icon: Icons.phone_outlined,
              ).copyWith(
                prefixText: '+63 ',
                prefixStyle: const TextStyle(
                  fontFamily: AppTypography.family,
                  color: _navy,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onFieldSubmitted: (_) => _finish(),
              validator: _validateContact,
            ),
            if (_screen._error != null) _InlineError(message: _screen._error!),
          ],
        ),
      ),
    );
  }

  /// Label above a field (same pattern as the Add Product form); hints stay inside.
  Widget _fieldLabel(String text, {bool required = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text.rich(
      TextSpan(
        text: text,
        children: [
          if (required)
            const TextSpan(
              text: ' *',
              style: TextStyle(color: OnboardingColors.error),
            ),
        ],
      ),
      style: const TextStyle(
        fontFamily: AppTypography.family,
        color: _navy,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
    ),
  );

  InputDecoration _inputDecoration({
    String? hint,
    required IconData icon,
  }) {
    const borderColor = OnboardingColors.border;
    const radius = BorderRadius.all(Radius.circular(14));
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        fontFamily: AppTypography.family,
        color: _ink,
        fontSize: 13,
      ),
      errorMaxLines: 3,
      floatingLabelBehavior: FloatingLabelBehavior.never,
      prefixIcon: Icon(icon, color: _navy),
      filled: true,
      fillColor: Colors.white,
      border: const OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: _navy, width: 1.5),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: OnboardingColors.error),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: OnboardingColors.error, width: 1.5),
      ),
    );
  }
}

class _AccountTypeCard extends StatelessWidget {
  const _AccountTypeCard({
    super.key,
    required this.icon,
    required this.title,
    required this.hint,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String hint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? OnboardingColors.navy : OnboardingColors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: OnboardingColors.mutedFill,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 20, color: OnboardingColors.navy),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: AppTypography.family,
                        color: OnboardingColors.navy,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hint,
                      style: const TextStyle(
                        fontFamily: AppTypography.family,
                        color: OnboardingColors.ink,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? OnboardingColors.navy : Colors.transparent,
                  border: Border.all(
                    color: selected
                        ? OnboardingColors.navy
                        : OnboardingColors.border,
                    width: 1.5,
                  ),
                ),
                child: selected
                    ? Center(
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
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
