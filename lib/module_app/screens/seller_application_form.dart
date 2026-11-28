import 'dart:convert';
import 'seller_application_page.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/auth_service.dart';
import '../services/seller_application_service.dart';
import '../widgets/home/home_preview_cards.dart';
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
    this.pickDocumentImage,
    this.onMarketplace,
    this.onBackToCampusHub,
    this.onMessages,
    this.onNotifications,
    this.onSellerApproved,
  });
  final AuthUser user;
  final SellerApplicationService service;
  final Future<XFile?> Function(ImageSource source)? pickDocumentImage;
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

  static const _headings = [
    'Applicant Information',
    'Selling Information',
    'Seller Terms',
    'Review Application',
  ];
  static const _termLabels = {
    'accuracy': 'I confirm that the information provided is accurate.',
    'rules':
        'I agree to follow the CampusHub marketplace rules and seller policies.',
    'approval':
        'I understand that my application is subject to Marketplace Administrator approval.',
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
        _screen._status = result['status'] as String;
        _screen._profile = _map(result['applicant']);
        _screen._application = _map(result['seller_request']);
        _screen._programs = _rows(result['programs']);
        _screen._majors = _rows(result['majors']);
        _screen._categories = (result['categories'] as List? ?? [])
            .whereType<String>()
            .toList();
        _screen._programId ??= _screen._profile['program_id'] as int?;
        _screen._majorId ??= _screen._profile['major_id'] as int?;
        if (_screen._application.isNotEmpty) {
          final saved = _map(_screen._application['application_data']);
          _screen._category = _screen._application['category'] as String?;
          _intended.text = saved['products_intended'] as String? ?? '';
          _section.text =
              _screen._application['course_section'] as String? ?? '';
          _contact.text =
              _screen._application['contact_number'] as String? ??
              widget.user.contactNumber;
          _reason.text = _screen._application['message'] as String? ?? '';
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

  void _continue() {
    if (!_form.currentState!.validate()) return;
    if (_screen._step == 2 && _screen._terms.values.any((agreed) => !agreed)) {
      _screen.change(
        () => _screen._error =
            'Check all three confirmations before reviewing your application.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    _screen.change(() {
      _screen._error = null;
      _screen._step++;
    });
  }

  static const _maxDocumentBytes = 5 * 1024 * 1024;
  static const _documentErrorText = 'Upload a JPG, PNG or PDF up to 5 MB.';

  String? _detectImageMime(List<int> bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return 'image/png';
    }
    return null;
  }

  Future<void> _chooseSupportingDocument() async {
    if (_screen._pickingDocument) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: HomeAppColors.white,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const ValueKey('seller-doc-source-camera'),
              leading: const Icon(
                Icons.photo_camera_outlined,
                color: HomeAppColors.navy,
              ),
              title: const Text(
                'Take Photo',
                style: TextStyle(color: HomeAppColors.navy),
              ),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
            ),
            ListTile(
              key: const ValueKey('seller-doc-source-gallery'),
              leading: const Icon(
                Icons.photo_library_outlined,
                color: HomeAppColors.navy,
              ),
              title: const Text(
                'Choose from Gallery',
                style: TextStyle(color: HomeAppColors.navy),
              ),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    await _pickSupportingDocument(source);
  }

  Future<void> _pickSupportingDocument(ImageSource source) async {
    _screen.change(() {
      _screen._pickingDocument = true;
      _screen._documentError = null;
    });
    try {
      final file = widget.pickDocumentImage != null
          ? await widget.pickDocumentImage!(source)
          : await ImagePicker().pickImage(
              source: source,
              maxWidth: 1600,
              maxHeight: 1600,
              imageQuality: 85,
              requestFullMetadata: false,
            );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      final mime = _detectImageMime(bytes);
      if (bytes.isEmpty || bytes.length > _maxDocumentBytes || mime == null) {
        _screen.change(() => _screen._documentError = _documentErrorText);
        return;
      }
      final fallbackExt = mime == 'image/png' ? 'png' : 'jpg';
      final rawName = file.name.trim().isNotEmpty
          ? file.name.trim()
          : 'proof_of_enrollment.$fallbackExt';
      _screen.change(() {
        _screen._documentName = rawName;
        _screen._documentDataUrl = 'data:$mime;base64,${base64Encode(bytes)}';
        _screen._documentError = null;
      });
    } catch (_) {
      if (mounted) {
        _screen.change(() => _screen._documentError = _documentErrorText);
      }
    } finally {
      if (mounted) _screen.change(() => _screen._pickingDocument = false);
    }
  }

  void _removeSupportingDocument() {
    _screen.change(() {
      _screen._documentName = null;
      _screen._documentDataUrl = null;
      _screen._documentError = null;
    });
  }

  Future<void> _submit() async {
    if (_screen._sending ||
        !_draft ||
        _screen._step != 3 ||
        _screen._terms.values.any((value) => !value)) {
      return;
    }
    _screen.change(() {
      _screen._sending = true;
      _screen._error = null;
    });
    try {
      final result = await widget.service.submit({
        'category': _screen._category,
        'products_intended': _intended.text.trim(),
        'course_section': _section.text.trim(),
        'contact_number': _contact.text.trim(),
        'program_id': _screen._programId,
        'major_id': _majorApplies ? _screen._majorId : null,
        'message': _reason.text.trim(),
        'confirmations': _screen._terms,
        if (_screen._documentDataUrl != null)
          'supporting_document': _screen._documentDataUrl,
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
      backgroundColor: const Color(0xFFF7F8FC),
      appBar: AppBar(
        title: const Text('Seller Application'),
        backgroundColor: HomeAppColors.white,
        foregroundColor: HomeAppColors.navy,
        surfaceTintColor: HomeAppColors.white,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: _screen._loading
              ? const Center(
                  child: CircularProgressIndicator(color: HomeAppColors.navy),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_screen._error != null) ...[
                      Text(
                        _screen._error!,
                        style: const TextStyle(
                          color: HomeAppColors.navy,
                          height: 1.5,
                        ),
                      ),
                      if (_screen._status == null)
                        TextButton(
                          onPressed: _load,
                          child: const Text('Check Application Status'),
                        ),
                      const SizedBox(height: 16),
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

  Widget _wizard() => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Step ${_screen._step + 1} of 4',
          style: const TextStyle(color: HomeAppColors.secondaryText),
        ),
        const SizedBox(height: 8),
        Text(
          _headings[_screen._step],
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: HomeAppColors.navy,
          ),
        ),
        const SizedBox(height: 20),
        if (_screen._step == 0) ...[
          _field(
            'Full Name *',
            initial: '${_screen._profile['full_name'] ?? widget.user.fullName}',
            readOnly: true,
          ),
          _field(
            'Student ID / User ID *',
            initial:
                '${_screen._profile['student_id'] ?? widget.user.studentId}',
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
            'Year Level / Section',
            controller: _section,
            hint: 'Enter year level and section',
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
          _proofOfEnrollmentSection(),
        ],
        if (_screen._step == 1) ...[
          if (_screen._categories.isEmpty)
            const Text(
              'No marketplace categories are configured. Contact the Marketplace Administrator.',
            ),
          _select<String>(
            'Product Category *',
            'Select category',
            _screen._categories.contains(_screen._category)
                ? _screen._category
                : null,
            _screen._categories
                .map((name) => DropdownMenuItem(value: name, child: Text(name)))
                .toList(),
            (value) => _screen.change(() => _screen._category = value),
          ),
          _field(
            'Products Intended to Sell *',
            controller: _intended,
            required: true,
            lines: 4,
            hint: 'Example: baked products, snacks, school supplies',
          ),
          _field(
            'Short Description / Reason for Selling',
            controller: _reason,
            lines: 4,
            hint: 'Describe why you want to sell',
          ),
        ],
        if (_screen._step == 2)
          ..._termLabels.entries.map(
            (term) => CheckboxListTile(
              key: ValueKey('seller-term-${term.key}'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: HomeAppColors.navy,
              title: Text(term.value),
              value: _screen._terms[term.key],
              onChanged: (value) => _screen.change(
                () => _screen._terms[term.key] = value ?? false,
              ),
            ),
          ),
        if (_screen._step == 3) _review(false),
        const SizedBox(height: 20),
        if (_screen._step == 3) ...[
          OutlinedButton(
            onPressed: _screen._sending
                ? null
                : () => _screen.change(() => _screen._step = 0),
            child: const Text('Edit Application'),
          ),
          const SizedBox(height: 8),
          _button(
            _screen._sending
                ? 'Submitting Application?'
                : _screen._status == 'needs_revision'
                ? 'Resubmit Application'
                : 'Submit Application',
            _screen._sending ? null : _submit,
          ),
        ] else ...[
          if (_screen._step > 0)
            OutlinedButton(
              onPressed: () => _screen.change(() {
                _screen._step--;
                _screen._error = null;
              }),
              child: const Text('Back'),
            )
          else
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Back'),
            ),
          const SizedBox(height: 8),
          _button(
            _screen._step == 2 ? 'Review Application' : 'Continue',
            _continue,
          ),
        ],
      ],
    ),
  );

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
    final heading = _screen._submitted
        ? 'Application Submitted'
        : switch (_screen._status) {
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
        Text(
          _screen._submitted
              ? 'Your application to sell products on CampusHub has been submitted for review.'
              : switch (_screen._status) {
                  'pending' => 'Your application is currently being reviewed.',
                  'needs_revision' =>
                    'Your seller application requires changes before it can be reviewed again.',
                  'approved' =>
                    'Your seller application is approved. You can now add products and submit them for review.',
                  'rejected' => 'Your seller application was not approved.',
                  _ => 'Contact the Marketplace Administrator for assistance.',
                },
          style: const TextStyle(
            color: HomeAppColors.secondaryText,
            height: 1.5,
          ),
        ),
        if (_screen._submitted)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('Status: Pending Review'),
          ),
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
      'Year Level / Section': saved
          ? '${_screen._application['course_section'] ?? ''}'
          : _section.text,
      'Email Address': '${data['email'] ?? widget.user.email}',
      'Contact Number': saved
          ? '${_screen._application['contact_number'] ?? ''}'
          : _contact.text,
      'Product Category': saved
          ? '${_screen._application['category'] ?? ''}'
          : _screen._category ?? '',
      'Products Intended to Sell': saved
          ? '${data['products_intended'] ?? ''}'
          : _intended.text,
      'Short Description': saved
          ? '${_screen._application['message'] ?? ''}'
          : _reason.text,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in values.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (entry.key == 'Full Name' ||
                    entry.key == 'Product Category') ...[
                  Text(
                    entry.key == 'Full Name'
                        ? 'Applicant Information'
                        : 'Selling Information',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  entry.key,
                  style: const TextStyle(
                    color: HomeAppColors.secondaryText,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  entry.value.isEmpty ? 'Not provided' : entry.value,
                  style: const TextStyle(
                    color: HomeAppColors.navy,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        const Text(
          'Supporting Requirement',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        Text(
          saved
              ? (_screen._application['has_supporting_document'] == true
                    ? 'Proof of enrollment: Uploaded'
                    : 'Proof of enrollment: Not provided')
              : (_screen._documentName != null
                    ? 'Proof of enrollment: ${_screen._documentName}'
                    : (_screen._status == 'needs_revision' &&
                              _screen._application['has_supporting_document'] ==
                                  true
                          ? 'Proof of enrollment: Previously uploaded (kept)'
                          : 'Proof of enrollment: Not provided (optional)')),
          style: const TextStyle(color: Color(0xFF17172A)),
        ),
        const SizedBox(height: 16),
        const Text(
          'Seller Terms',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        for (final entry in {
          'accuracy': 'Information Accuracy',
          'rules': 'Marketplace Rules',
          'approval': 'Approval Requirement',
        }.entries)
          Text(
            '${entry.value}: ${(saved ? _map(data['confirmations'])[entry.key] == true : _screen._terms[entry.key] == true) ? 'Agreed' : 'Not recorded'}',
          ),
      ],
    );
  }

  Widget _proofOfEnrollmentSection() => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Proof of enrollment (School ID or COR)',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: HomeAppColors.navy,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Optional. Helps the admin verify you are a USTP student.',
          style: TextStyle(
            fontSize: 12.5,
            color: Color(0xFF17172A),
            height: 1.4,
          ),
        ),
        const SizedBox(height: 10),
        if (_screen._documentName != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: HomeAppColors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFD0D5DD)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.description_outlined,
                  size: 18,
                  color: HomeAppColors.navy,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _screen._documentName!,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF17172A),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('seller-remove-document'),
                  onPressed: _removeSupportingDocument,
                  tooltip: 'Remove file',
                  icon: const Icon(
                    Icons.close,
                    size: 18,
                    color: HomeAppColors.navy,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ] else if (_screen._status == 'needs_revision' &&
            _screen._application['has_supporting_document'] == true) ...[
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'A proof of enrollment is already on file. Upload a new image to replace it, or leave empty to keep it.',
              style: TextStyle(
                fontSize: 12,
                color: Color(0xFF17172A),
                height: 1.4,
              ),
            ),
          ),
        ],
        OutlinedButton.icon(
          key: const ValueKey('seller-upload-document'),
          onPressed: _screen._pickingDocument ? null : _chooseSupportingDocument,
          style: OutlinedButton.styleFrom(
            foregroundColor: HomeAppColors.navy,
            side: const BorderSide(color: HomeAppColors.navy),
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: const Icon(Icons.upload_file_outlined, size: 18),
          label: const Text('Upload File'),
        ),
        if (_screen._documentError != null) ...[
          const SizedBox(height: 6),
          Text(
            _screen._documentError!,
            style: const TextStyle(
              color: Color(0xFFB42318),
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    ),
  );

  Widget _button(String text, VoidCallback? action) => FilledButton(
    onPressed: action,
    style: FilledButton.styleFrom(
      backgroundColor: HomeAppColors.navy,
      foregroundColor: HomeAppColors.white,
      minimumSize: const Size.fromHeight(52),
      padding: const EdgeInsets.all(16),
    ),
    child: Text(text),
  );
  Widget _select<T>(
    String label,
    String hint,
    T? value,
    List<DropdownMenuItem<T>> items,
    ValueChanged<T?> changed,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: DropdownButtonFormField<T>(
      key: ValueKey('$label-${_screen._step}'),
      initialValue: value,
      isExpanded: true,
      decoration: _decoration(label, hint),
      items: items,
      validator: (value) => value == null
          ? 'Select ${label.replaceAll(' *', '').toLowerCase()}.'
          : null,
      onChanged: changed,
    ),
  );
  InputDecoration _decoration(String label, String? hint) => InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    fillColor: HomeAppColors.white,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
  );
  Widget _field(
    String label, {
    String? initial,
    TextEditingController? controller,
    bool readOnly = false,
    bool required = false,
    String? hint,
    int lines = 1,
    TextInputType? keyboard,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: TextFormField(
      key: ValueKey('seller-$label'),
      initialValue: initial,
      controller: controller,
      readOnly: readOnly,
      maxLines: lines,
      keyboardType: keyboard,
      maxLength: label.contains('Contact')
          ? 30
          : lines > 1
          ? 3000
          : label.contains('Section')
          ? 120
          : null,
      decoration: _decoration(label, hint),
      validator: (value) =>
          (required || readOnly) && (value?.trim().isEmpty ?? true)
          ? 'Complete ${label.replaceAll(' *', '').toLowerCase()}.'
          : null,
    ),
  );
}
