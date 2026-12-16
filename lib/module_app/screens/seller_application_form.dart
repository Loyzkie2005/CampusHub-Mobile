import 'seller_application_page.dart';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/seller_application_service.dart';
import '../theme/app_typography.dart';
import '../widgets/home/home_preview_cards.dart';
import '../widgets/seller/product_inventory_fields.dart';
import '../widgets/common/success_burst.dart';
import '../widgets/facilities/booking_widgets.dart' show BookingSteps;
import 'seller_dashboard_page.dart';
import '../routes/app_routes.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/seller_application_form_controllers.dart';

class SellerApplicationForm extends StatefulWidget {
  const SellerApplicationForm({
    super.key,
    required this.user,
    this.service = const SellerApplicationService(),
    this.onMarketplace,
    this.onBackToCampusHub,
    this.onMessages,
    this.onNotifications,
    this.onSellerApproved,
  });
  final AuthUser user;
  final SellerApplicationService service;
  final VoidCallback? onMarketplace;
  final VoidCallback? onBackToCampusHub, onMessages, onNotifications;
  final VoidCallback? onSellerApproved;
  @override
  State<SellerApplicationForm> createState() => _SellerApplicationFormState();
}

class _SellerApplicationFormState extends State<SellerApplicationForm>
    with WidgetsBindingObserver {
  late final SellerApplicationFormController _screen =
      SellerApplicationFormController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<SellerApplicationFormController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );

  final _form = GlobalKey<FormState>();
  late final TextEditingController _contact;
  final _section = TextEditingController(),
      _intended = TextEditingController(),
      _reason = TextEditingController();

  static const _stepLabels = ['Applicant', 'Selling', 'Review'];
  static const _headings = [
    'Applicant Information',
    'Selling Information',
    'Review Application',
  ];
  static const _termLabels = {
    'accuracy': 'I confirm that the information provided is accurate.',
    'rules':
        'I agree to follow the CampusHub marketplace rules and seller policies.',
  };
  Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : {};
  List<Map<String, dynamic>> _rows(dynamic value) => value is List
      ? value
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList()
      : [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _contact = TextEditingController(text: widget.user.contactNumber);
    _load();
  }

  @override
  void dispose() {
    _screen.onDelete();
    WidgetsBinding.instance.removeObserver(this);
    _contact.dispose();
    _section.dispose();
    _intended.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_screen._loading) _load();
  }

  Future<void> _load() async {
    _screen.change(() {
      _screen._loading = true;
      _screen._animateSubmission = false;
      _screen._error = null;
    });
    try {
      final result = await widget.service.status();
      if (![
        'none',
        'pending',
        'approved',
        'rejected',
        'needs_revision',
        'suspended',
      ].contains(result['status'])) {
        throw const SellerApplicationException(
          'Unable to read your application status. Retry.',
        );
      }
      if (!mounted) return;
      _screen.change(() {
        final application = _map(result['seller_request']);
        // A status refresh must not overwrite an in-progress draft, including
        // a deliberately cleared Year & Section.
        final preserveDraft =
            _draft &&
            _screen._status == result['status'] &&
            _screen._application['id'] == application['id'];
        if (!preserveDraft) _screen._editingReviewSection = null;
        _screen._status = result['status'] as String;
        if (_screen._status != 'pending') _screen._submitted = false;
        _screen._profile = _map(result['applicant']);
        _screen._application = application;
        _screen._programs = _rows(result['programs']);
        _screen._majors = _rows(result['majors']);
        _screen._programId ??= _screen._profile['program_id'] as int?;
        _screen._majorId ??= _screen._profile['major_id'] as int?;
        if (!preserveDraft && _screen._application.isNotEmpty) {
          final saved = _map(_screen._application['application_data']);
          _intended.text = saved['products_intended'] as String? ?? '';
          _section.text =
              _screen._application['course_section'] as String? ?? '';
          _contact.text =
              _screen._application['contact_number'] as String? ??
              widget.user.contactNumber;
          _reason.text = _screen._application['message'] as String? ?? '';
        } else if (!preserveDraft && _screen._status == 'none') {
          final profileSection = _screen._profile['year_section'];
          _section.text =
              (profileSection is String
                      ? profileSection
                      : widget.user.yearSection)
                  .trim();
        }
      });
    } on SellerApplicationException catch (e) {
      if (mounted) _screen.change(() => _screen._error = e.message);
    } catch (_) {
      if (mounted) {
        _screen.change(
          () => _screen._error =
              'Unable to load your application. Check your connection and retry.',
        );
      }
    } finally {
      if (mounted) _screen.change(() => _screen._loading = false);
    }
    if (mounted && _screen._error == null && _screen._status == 'approved') {
      widget.onSellerApproved?.call();
    }
  }

  List<String> _applicationCategories(Map<String, dynamic> application) {
    final raw =
        application['categories'] ??
        _map(application['application_data'])['categories'];
    if (raw is List) {
      final names = raw
          .whereType<String>()
          .where((name) => name.trim().isNotEmpty)
          .toSet()
          .toList();
      if (names.isNotEmpty) return names;
    }
    final legacy = application['category'];
    return legacy is String && legacy.trim().isNotEmpty ? [legacy] : [];
  }

  bool get _majorApplies =>
      _screen._majors.any((row) => row['program_id'] == _screen._programId);
  bool get _draft =>
      _screen._status == 'none' ||
      (_screen._status == 'needs_revision' && _screen._editing);
  String get _programName =>
      _screen._programs
          .where((row) => row['id'] == _screen._programId)
          .map((row) => '${row['code']}')
          .firstOrNull ??
      '${_screen._profile['program'] ?? 'Unassigned'}';
  String get _majorName =>
      _screen._majors
          .where((row) => row['id'] == _screen._majorId)
          .map((row) => '${row['name']}')
          .firstOrNull ??
      '${_screen._profile['major'] ?? ''}';

  void _editReviewSection(int section) {
    if (!_draft ||
        _screen._sending ||
        _screen._step != 2 ||
        _screen._editingReviewSection != null ||
        section < 0 ||
        section > 1) {
      return;
    }
    FocusScope.of(context).unfocus();
    _screen.change(() {
      _screen._editingReviewSection = section;
      _screen._error = null;
    });
    // Keep the Review timeline and other summaries visible while editing.
  }

  void _saveReviewSection() {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    _screen.change(() {
      _screen._editingReviewSection = null;
      _screen._error = null;
    });
  }

  void _continue() {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    _screen.change(() {
      _screen._error = null;
      _screen._step++;
    });
  }

  Future<void> _submit() async {
    if (_screen._sending ||
        !_draft ||
        _screen._step != 2 ||
        _screen._editingReviewSection != null ||
        _intended.text.trim().isEmpty ||
        _contact.text.trim().isEmpty ||
        _screen._terms.values.any((value) => !value)) {
      return;
    }
    _screen.change(() {
      _screen._sending = true;
      _screen._error = null;
    });
    try {
      final result = await widget.service.submit({
        'products_intended': _intended.text.trim(),
        'course_section': _section.text.trim(),
        'contact_number': _contact.text.trim(),
        'program_id': _screen._programId,
        'major_id': _majorApplies ? _screen._majorId : null,
        'message': _reason.text.trim(),
        // The visible declaration explicitly links submission to the
        // administrator-approval acknowledgement required by older clients.
        'confirmations': {..._screen._terms, 'approval': true},
      });
      final application = _map(result['seller_request']);
      if (application['status'] != 'pending') {
        throw const SellerApplicationException(
          'Unable to confirm submission. Check your application status.',
        );
      }
      if (mounted) {
        _screen.change(() {
          _screen._application = application;
          _screen._status = 'pending';
          _screen._submitted = true;
          _screen._animateSubmission = true;
          _screen._editing = false;
        });
      }
    } on SellerApplicationException catch (e) {
      if (mounted) {
        _screen.change(() {
          _screen._error = e.message;
          _screen._status = null;
        });
      }
    } finally {
      if (mounted) _screen.change(() => _screen._sending = false);
    }
  }

  void _marketplace() {
    Navigator.of(context).popUntil((route) => route.isFirst);
    widget.onMarketplace?.call();
  }

  Widget _buildView(BuildContext context) => SellerApplicationTheme(
    child: Scaffold(
      backgroundColor: HomeAppColors.white,
      appBar: AppBar(
        title: const Text('Seller Application'),
        backgroundColor: HomeAppColors.white,
        foregroundColor: HomeAppColors.navy,
        surfaceTintColor: HomeAppColors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        child:
            !_screen._loading &&
                _screen._status == 'pending' &&
                !_screen._view &&
                _screen._error == null
            ? _pendingResult()
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: _screen._loading
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: HomeAppColors.navy,
                          ),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_screen._error != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: ProductFormStyle.error.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _screen._error!,
                                    style: const TextStyle(
                                      color: ProductFormStyle.error,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      height: 1.45,
                                    ),
                                  ),
                                  if (_screen._status == null)
                                    TextButton(
                                      onPressed: _load,
                                      child: const Text(
                                        'Check Application Status',
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (_draft)
                            _wizard()
                          else if (_screen._status != null)
                            _statusPanel(),
                        ],
                      ),
              ),
      ),
    ),
  );

  List<Widget> _applicantFields() => [
    _field(
      'Full Name *',
      initial: '${_screen._profile['full_name'] ?? widget.user.fullName}',
      readOnly: true,
    ),
    _field(
      'Student ID / User ID *',
      initial: '${_screen._profile['student_id'] ?? widget.user.studentId}',
      readOnly: true,
    ),
    if (_screen._profile['program_id'] != null)
      _field('Program *', initial: _programName, readOnly: true)
    else
      _select<int>(
        'Program *',
        'Select program',
        _screen._programId,
        _screen._programs
            .map(
              (row) => DropdownMenuItem(
                value: row['id'] as int,
                child: Text('${row['code']}'),
              ),
            )
            .toList(),
        (value) => _screen.change(() {
          _screen._programId = value;
          _screen._majorId = null;
        }),
      ),
    if (_majorApplies)
      if (_screen._profile['major_id'] != null)
        _field('Major', initial: _majorName, readOnly: true)
      else
        _select<int>(
          'Major *',
          'Select major',
          _screen._majorId,
          _screen._majors
              .where((row) => row['program_id'] == _screen._programId)
              .map(
                (row) => DropdownMenuItem(
                  value: row['id'] as int,
                  child: Text('${row['name']}'),
                ),
              )
              .toList(),
          (value) => _screen.change(() => _screen._majorId = value),
        ),
    _field(
      'Year & Section',
      controller: _section,
      hint: 'Enter year & section',
    ),
    _field(
      'Email Address *',
      initial: '${_screen._profile['email'] ?? widget.user.email}',
      readOnly: true,
    ),
    _field(
      'Contact Number *',
      controller: _contact,
      required: true,
      hint: 'Enter contact number',
      keyboard: TextInputType.phone,
    ),
  ];

  List<Widget> _sellingFields() => [
    _field(
      'Products Intended to Sell *',
      controller: _intended,
      required: true,
      lines: 3,
      hint: 'Enter the products you plan to sell',
      requiredMessage: 'Please enter the products you intend to sell.',
    ),
    _field(
      'Reason for Selling (Optional)',
      controller: _reason,
      lines: 3,
      hint: 'Describe why you want to sell',
    ),
  ];

  Widget _wizard() => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BookingSteps(
          _screen._step,
          key: const ValueKey('seller-application-timeline'),
          labels: _stepLabels,
          connected: _screen._step != 0,
          onCompletedStepTap:
              _screen._sending || _screen._editingReviewSection != null
              ? null
              : _screen._step == 2
              ? _editReviewSection
              : (step) => _screen.change(() {
                  _screen._step = step;
                  _screen._error = null;
                }),
        ),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ProductFormStyle.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _headings[_screen._step],
                style: AppTypography.sectionTitle.copyWith(
                  color: ProductFormStyle.navy,
                ),
              ),
              const SizedBox(height: 16),
              if (_screen._step == 0) ..._applicantFields(),
              if (_screen._step == 1) ..._sellingFields(),
              if (_screen._step == 2) _review(false),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_screen._step == 2)
          _button(
            _screen._sending
                ? 'Submitting Application?'
                : _screen._status == 'needs_revision'
                ? 'Resubmit Application'
                : 'Submit Application',
            _screen._sending ||
                    _screen._editingReviewSection != null ||
                    _screen._terms.values.any((agreed) => !agreed)
                ? null
                : _submit,
          )
        else
          Row(
            children: [
              Expanded(
                child: _secondaryButton(
                  'Back',
                  _screen._step > 0
                      ? () => _screen.change(() {
                          _screen._step--;
                          _screen._error = null;
                        })
                      : () => Navigator.pop(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: _button('Continue', _continue)),
            ],
          ),
      ],
    ),
  );

  Widget _pendingResult() {
    final submitted = _screen._submitted;
    return Column(
      key: const ValueKey('seller-application-result'),
      children: [
        Expanded(
          child: SingleChildScrollView(
            key: const ValueKey('seller-result-scroll'),
            padding: const EdgeInsets.fromLTRB(20, 32, 20, 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  children: [
                    if (submitted)
                      MediaQuery(
                        data: MediaQuery.of(context).copyWith(
                          disableAnimations:
                              MediaQuery.disableAnimationsOf(context) ||
                              !_screen._animateSubmission,
                        ),
                        child: const SuccessBurst(
                          key: ValueKey('seller-submission-success'),
                          size: 112,
                          semanticLabel: 'Application submitted',
                        ),
                      )
                    else
                      const Icon(
                        Icons.schedule_rounded,
                        color: ProductFormStyle.navy,
                        size: 56,
                      ),
                    const SizedBox(height: 16),
                    Semantics(
                      header: true,
                      child: Text(
                        submitted ? 'Application Submitted' : 'Pending Review',
                        textAlign: TextAlign.center,
                        style: AppTypography.screenHeader.copyWith(
                          color: ProductFormStyle.navy,
                          fontSize: 22,
                          height: 1.3,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      submitted
                          ? 'Your seller application has been submitted successfully.'
                          : 'Your seller application is awaiting administrator review.',
                      textAlign: TextAlign.center,
                      style: AppTypography.input.copyWith(
                        fontSize: 14,
                        color: const Color(0xFF515568),
                        height: 1.5,
                        letterSpacing: 0,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      key: const ValueKey('seller-result-pending-status'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF5DC),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 16,
                            color: Color(0xFF785414),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Status: Pending Review',
                              style: AppTypography.helper.copyWith(
                                color: const Color(0xFF785414),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'What happens next?',
                        style: AppTypography.sectionTitle.copyWith(
                          color: ProductFormStyle.navy,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final entry in const [
                      'The Marketplace Administrator reviews your application.',
                      'Check your application for its latest status or any requested changes.',
                      'Once approved, you can access seller features and list products.',
                    ].indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: ProductFormStyle.navy,
                                ),
                              ),
                              child: Text(
                                '${entry.$1 + 1}',
                                style: AppTypography.helper.copyWith(
                                  color: ProductFormStyle.navy,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                entry.$2,
                                style: AppTypography.helper.copyWith(
                                  color: const Color(0xFF515568),
                                  fontSize: 14,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                key: const ValueKey('seller-result-actions'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _button(
                    'View Application',
                    () => _screen.change(() {
                      _screen._animateSubmission = false;
                      _screen._view = true;
                    }),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: _marketplace,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ProductFormStyle.navy,
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: ProductFormStyle.navy),
                      minimumSize: const Size.fromHeight(48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: AppTypography.button,
                    ),
                    child: const Text(
                      'Back to Marketplace',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _statusPanel() {
    if (_screen._view) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _review(true),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => _screen.change(() => _screen._view = false),
            child: const Text('Back'),
          ),
        ],
      );
    }
    final heading = switch (_screen._status) {
      'pending' => 'Pending Review',
      'needs_revision' => 'Needs Revision',
      'approved' => 'Approved',
      'rejected' => 'Rejected',
      _ => 'Seller access suspended',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          heading,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: HomeAppColors.navy,
          ),
        ),
        const SizedBox(height: 12),
        Text(switch (_screen._status) {
          'pending' => 'Your application is currently being reviewed.',
          'needs_revision' =>
            'Your seller application requires changes before it can be reviewed again.',
          'approved' =>
            'Your seller application is approved. You can now add products and submit them for review.',
          'rejected' => 'Your seller application was not approved.',
          _ => 'Contact the Marketplace Administrator for assistance.',
        }, style: const TextStyle(color: HomeAppColors.secondaryText, height: 1.5)),
        if (_screen._status == 'needs_revision' &&
            '${_screen._application['revision_notes'] ?? ''}'.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text('${_screen._application['revision_notes']}'),
          ),
        if (_screen._status == 'rejected' &&
            '${_screen._application['rejection_reason'] ?? ''}'.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text('${_screen._application['rejection_reason']}'),
          ),
        const SizedBox(height: 20),
        OutlinedButton(
          onPressed: () => _screen.change(() => _screen._view = true),
          child: const Text('View Application'),
        ),
        if (_screen._status == 'needs_revision')
          _button(
            'Edit Application',
            () => _screen.change(() {
              _screen._editing = true;
              _screen._step = 0;
            }),
          ),
        if (_screen._status == 'approved')
          _button(
            'Open Seller Dashboard',
            widget.onSellerApproved ??
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    settings: const RouteSettings(
                      name: AppRoutes.sellerDashboard,
                    ),
                    builder: (_) => SellerDashboardPage(
                      user: widget.user,
                      service: widget.service,
                      onBackToCampusHub: widget.onBackToCampusHub,
                      onMessages: widget.onMessages,
                      onNotifications: widget.onNotifications,
                    ),
                  ),
                ),
          ),
        const SizedBox(height: 8),
        _button('Back to Marketplace', _marketplace),
      ],
    );
  }

  Widget _review(bool saved) {
    final data = saved
        ? _map(_screen._application['application_data'])
        : _screen._profile;
    final values = <String, String>{
      'Full Name': '${data['full_name'] ?? widget.user.fullName}',
      'Student ID / User ID': '${data['student_id'] ?? widget.user.studentId}',
      'Program': saved ? '${data['program'] ?? 'Unassigned'}' : _programName,
      if (saved ? '${data['major'] ?? ''}'.isNotEmpty : _majorApplies)
        'Major': saved ? '${data['major']}' : _majorName,
      'Year & Section': saved
          ? '${_screen._application['course_section'] ?? ''}'
          : _section.text,
      'Email Address': '${data['email'] ?? widget.user.email}',
      'Contact Number': saved
          ? '${_screen._application['contact_number'] ?? ''}'
          : _contact.text,
      'Products Intended to Sell': saved
          ? '${data['products_intended'] ?? ''}'
          : _intended.text,
      'Reason for Selling': saved
          ? '${_screen._application['message'] ?? ''}'
          : _reason.text,
    };
    final applicantEntries = values.entries.takeWhile(
      (entry) => entry.key != 'Products Intended to Sell',
    );
    final sellingEntries = values.entries.skipWhile(
      (entry) => entry.key != 'Products Intended to Sell',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _reviewSectionHeading('Applicant Information', 0, saved),
        if (!saved && _screen._editingReviewSection == 0) ...[
          ..._applicantFields(),
          _button('Save Changes', _saveReviewSection),
        ] else
          for (final entry in applicantEntries)
            _reviewValue(entry.key, entry.value),
        const Divider(height: 25, color: ProductFormStyle.border),
        _reviewSectionHeading('Selling Information', 1, saved),
        if (!saved && _screen._editingReviewSection == 1) ...[
          ..._sellingFields(),
          _button('Save Changes', _saveReviewSection),
        ] else
          for (final entry in sellingEntries)
            _reviewValue(entry.key, entry.value),
        if (saved && _applicationCategories(_screen._application).isNotEmpty)
          _reviewValue(
            'Previously Declared Categories',
            _applicationCategories(_screen._application).join(', '),
          ),
        const Divider(height: 25, color: ProductFormStyle.border),
        _reviewSectionHeading('Declaration and Agreement', null, saved),
        if (saved)
          for (final entry in {
            'accuracy': 'Information Accuracy',
            'rules': 'Marketplace Rules',
            'approval': 'Approval Requirement',
          }.entries)
            _reviewValue(
              entry.value,
              _map(data['confirmations'])[entry.key] == true
                  ? 'Agreed'
                  : 'Not recorded',
            )
        else ...[
          const SizedBox(height: 8),
          for (final term in _termLabels.entries) ...[
            _declarationRow(term.key, term.value),
            const SizedBox(height: 6),
          ],
          const SizedBox(height: 8),
          Text(
            'By submitting your application, you acknowledge that seller access '
            'requires Marketplace Administrator approval.',
            key: const ValueKey('seller-approval-note'),
            style: AppTypography.helper.copyWith(
              color: const Color(0xFF515568),
              fontSize: 13,
              letterSpacing: 0,
              height: 1.6,
            ),
          ),
        ],
      ],
    );
  }

  Widget _declarationRow(String key, String label) {
    final checked = _screen._terms[key] == true;
    final enabled = !_screen._sending;
    void toggle() => _screen.change(() => _screen._terms[key] = !checked);
    final style = AppTypography.input.copyWith(
      fontSize: 14,
      color: ProductFormStyle.ink,
      letterSpacing: 0,
      height: 1.45,
    );
    // Center the indicator on the first line, not the whole wrapped paragraph.
    final lineHeight = MediaQuery.textScalerOf(context).scale(14) * 1.45;
    final topInset = ((lineHeight - 20) / 2)
        .clamp(0.0, double.infinity)
        .toDouble();
    return Semantics(
      key: ValueKey('seller-term-$key'),
      label: label,
      checked: checked,
      enabled: enabled,
      onTap: enabled ? toggle : null,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.white,
          child: InkWell(
            excludeFromSemantics: true,
            onTap: enabled ? toggle : null,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: topInset),
                      child: SizedBox(
                        key: ValueKey('seller-term-indicator-$key'),
                        width: 20,
                        height: 20,
                        child: ExcludeFocus(
                          child: IgnorePointer(
                            child: Checkbox(
                              value: checked,
                              onChanged: enabled ? (_) => toggle() : null,
                              activeColor: ProductFormStyle.navy,
                              checkColor: Colors.white,
                              shape: const CircleBorder(),
                              side: const BorderSide(
                                color: Color(0xFF9CA3AF),
                                width: 1.5,
                              ),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: const VisualDensity(
                                horizontal: -4,
                                vertical: -4,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        key: ValueKey('seller-term-label-$key'),
                        style: style,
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

  Widget _reviewSectionHeading(String title, int? section, bool saved) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: AppTypography.sectionTitle.copyWith(
            fontSize: 15,
            color: ProductFormStyle.navy,
          ),
        ),
      ),
      if (!saved && _draft && section != null)
        IconButton(
          key: ValueKey('seller-review-edit-$section'),
          tooltip: 'Edit $title',
          onPressed: _screen._sending || _screen._editingReviewSection != null
              ? null
              : () => _editReviewSection(section),
          icon: const Icon(Icons.edit_outlined, size: 20),
          color: ProductFormStyle.navy,
        ),
    ],
  );

  Widget _reviewValue(String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.helper.copyWith(color: const Color(0xFF515568)),
        ),
        const SizedBox(height: 4),
        Text(
          value.trim().isEmpty ? 'Not provided' : value,
          style: AppTypography.fieldLabel.copyWith(
            color: ProductFormStyle.navy,
            fontWeight: FontWeight.w600,
            height: 1.4,
          ),
        ),
      ],
    ),
  );

  Widget _button(String text, VoidCallback? action) => FilledButton(
    onPressed: action,
    style: FilledButton.styleFrom(
      backgroundColor: ProductFormStyle.navy,
      foregroundColor: HomeAppColors.white,
      minimumSize: const Size.fromHeight(48),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: AppTypography.button,
    ),
    child: Text(text, textAlign: TextAlign.center),
  );

  Widget _secondaryButton(String text, VoidCallback? action) => OutlinedButton(
    onPressed: action,
    style: OutlinedButton.styleFrom(
      foregroundColor: ProductFormStyle.navy,
      backgroundColor: Colors.white,
      side: const BorderSide(color: ProductFormStyle.border),
      minimumSize: const Size.fromHeight(48),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: AppTypography.button,
    ),
    child: Text(text, textAlign: TextAlign.center),
  );

  Widget _select<T>(
    String label,
    String hint,
    T? value,
    List<DropdownMenuItem<T>> items,
    ValueChanged<T?> changed,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProductFieldLabel(label),
        const SizedBox(height: 8),
        Semantics(
          label: label,
          child: DropdownButtonFormField<T>(
            key: ValueKey('$label-${_screen._step}'),
            initialValue: value,
            isExpanded: true,
            style: _inputStyle,
            hint: Text(
              hint,
              style: AppTypography.placeholder.copyWith(
                color: const Color(0xFF515568),
              ),
            ),
            decoration: _decoration(null),
            items: items,
            validator: (value) => value == null
                ? 'Select ${label.replaceAll(' *', '').toLowerCase()}.'
                : null,
            onChanged: changed,
          ),
        ),
      ],
    ),
  );

  static final _inputStyle = AppTypography.input.copyWith(
    color: ProductFormStyle.navy,
    letterSpacing: 0,
    fontVariations: const [FontVariation('wght', 400)],
  );

  InputDecoration _decoration(
    String? hint, {
    bool hideCounter = false,
  }) => InputDecoration(
    hintText: hint,
    counterText: hideCounter ? '' : null,
    hintStyle: AppTypography.placeholder.copyWith(
      color: const Color(0xFF515568),
      letterSpacing: 0,
      fontVariations: const [FontVariation('wght', 400)],
    ),
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(ProductFormStyle.radius),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(ProductFormStyle.radius),
      borderSide: const BorderSide(color: ProductFormStyle.border),
    ),
    focusedBorder: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(ProductFormStyle.radius)),
      borderSide: BorderSide(width: 1.8, color: ProductFormStyle.navy),
    ),
    errorStyle: AppTypography.error.copyWith(color: ProductFormStyle.error),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(ProductFormStyle.radius),
      borderSide: const BorderSide(color: ProductFormStyle.error),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(ProductFormStyle.radius),
      borderSide: const BorderSide(color: ProductFormStyle.error, width: 1.8),
    ),
    errorMaxLines: 3,
  );

  Widget _field(
    String label, {
    String? initial,
    TextEditingController? controller,
    bool readOnly = false,
    bool required = false,
    String? requiredMessage,
    String? hint,
    int lines = 1,
    TextInputType? keyboard,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProductFieldLabel(label),
        const SizedBox(height: 8),
        Semantics(
          label: label,
          child: TextFormField(
            key: ValueKey('seller-$label'),
            initialValue: initial,
            controller: controller,
            readOnly: readOnly,
            maxLines: lines,
            minLines: lines > 1 ? lines : null,
            keyboardType: keyboard,
            style: _inputStyle,
            maxLength: label.contains('Contact')
                ? 30
                : lines > 1
                ? 3000
                : label.contains('Section')
                ? 120
                : null,
            decoration: _decoration(
              hint,
              hideCounter:
                  lines > 1 ||
                  label == 'Year & Section' ||
                  label.contains('Contact'),
            ),
            validator: (value) =>
                (required || readOnly) && (value?.trim().isEmpty ?? true)
                ? (requiredMessage ??
                      'Complete ${label.replaceAll(' *', '').toLowerCase()}.')
                : null,
          ),
        ),
      ],
    ),
  );
}
