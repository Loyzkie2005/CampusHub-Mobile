import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';

class AuthUser {
  const AuthUser({
    required this.id,
    required this.studentId,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.fullName,
    required this.role,
    required this.userType,
    required this.profileStudentId,
    required this.institutionalId,
    required this.contactNumber,
    required this.profileCompleted,
    this.programId,
    this.majorId,
    this.program = '',
    this.major = '',
    this.emailVerified = false,
    this.yearSection = '',
    this.profilePhotoUrl = '',
    this.coverPhotoUrl = '',
    this.onboardingStage = 'complete',
    this.preferredCategoryIds = const [],
  });

  final int id;
  final String studentId;
  final String email;
  final String firstName;
  final String lastName;
  final String fullName;
  final String role;
  final String userType;
  final String profileStudentId;
  final String institutionalId;
  final String contactNumber;
  final bool profileCompleted;
  final bool emailVerified;
  final int? programId;
  final int? majorId;
  final String program;
  final String major;
  final String yearSection;
  final String profilePhotoUrl;
  final String coverPhotoUrl;
  final String onboardingStage;
  final List<String> preferredCategoryIds;

  String get resolvedProfilePhotoUrl => _resolvePhotoUrl(profilePhotoUrl);
  String get resolvedCoverPhotoUrl => _resolvePhotoUrl(coverPhotoUrl);

  static String _resolvePhotoUrl(String path) => path.isEmpty
      ? ''
      : Uri.parse(ApiConfig.effectiveBaseUrl).resolve(path).toString();

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    return AuthUser(
      id: rawId is int ? rawId : int.tryParse('$rawId') ?? 0,
      studentId:
          json['username'] as String? ?? json['student_id'] as String? ?? '',
      email: json['email'] as String? ?? '',
      firstName: json['first_name'] as String? ?? '',
      lastName: json['last_name'] as String? ?? '',
      fullName: json['full_name'] as String? ?? '',
      role: json['role'] as String? ?? '',
      userType: json['user_type'] as String? ?? '',
      profileStudentId: json['student_id'] as String? ?? '',
      institutionalId: json['institutional_id'] as String? ?? '',
      contactNumber: json['contact_number'] as String? ?? '',
      profileCompleted: json['profile_completed'] == true,
      emailVerified: json['email_verified'] == true,
      programId: json['program_id'] as int?,
      majorId: json['major_id'] as int?,
      program: json['program'] as String? ?? '',
      major: json['major'] as String? ?? '',
      yearSection: json['year_section'] as String? ?? '',
      profilePhotoUrl: json['profile_photo_url'] as String? ?? '',
      coverPhotoUrl: json['cover_photo_url'] as String? ?? '',
      onboardingStage: json['onboarding_stage'] as String? ?? 'complete',
      preferredCategoryIds:
          (json['preferred_category_ids'] as List? ?? const [])
              .whereType<String>()
              .toList(growable: false),
    );
  }
}

class AuthResult {
  const AuthResult({
    required this.success,
    this.user,
    this.chatToken,
    this.message,
    this.emailSent = false,
    this.maskedEmail,
    this.recoveryGrant,
    this.recoveredUsername,
    this.expiresIn,
    this.resendAfter,
  });

  final bool success;
  final AuthUser? user;
  final String? chatToken;
  final String? message;

  final bool emailSent;
  final String? maskedEmail;
  final String? recoveryGrant;
  final String? recoveredUsername;
  final int? expiresIn;
  final int? resendAfter;
}

class AuthService {
  AuthService._();

  static List<String> get _baseUrls => ApiConfig.mobileApiUrls;

  /// Read the account authenticated by the saved bearer; never trust a cached
  /// profile alone. The existing profile GET performs Django's token checks.
  static Future<({AuthUser? user, bool rejected, String? baseUrl})>
  restoreSession(String token) async {
    final elapsed = Stopwatch()..start();
    for (final baseUrl in _baseUrls) {
      final remaining = const Duration(seconds: 10) - elapsed.elapsed;
      if (remaining <= Duration.zero) break;
      try {
        final response = await http
            .get(
              Uri.parse('$baseUrl/profile/photo/'),
              headers: {
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
              },
            )
            .timeout(
              remaining < const Duration(seconds: 3)
                  ? remaining
                  : const Duration(seconds: 3),
            );
        // An authenticated server's denial is final, not a reason to try a
        // different server with the same account's credentials.
        final data = _decodeJson(response.body);
        if (const [401, 403].contains(response.statusCode) ||
            (response.statusCode == 404 &&
                data['error'] == 'User account not found.')) {
          return (user: null, rejected: true, baseUrl: null);
        }
        if (response.statusCode != 200) continue;
        if (data['user'] is! Map<String, dynamic>) continue;
        final user = AuthUser.fromJson(data['user'] as Map<String, dynamic>);
        if (user.id <= 0) continue;
        return (
          user: user,
          rejected: false,
          baseUrl: baseUrl.replaceFirst(RegExp(r'/api/mobile/?$'), ''),
        );
      } catch (_) {
        // Connectivity/invalid responses cannot authenticate cached data.
      }
    }
    return (user: null, rejected: false, baseUrl: null);
  }

  static Future<AuthResult> login({
    required String studentIdOrEmail,
    required String password,
  }) async {
    return _post('login/', {
      'student_id_or_email': studentIdOrEmail.trim(),
      'password': password,
    }, expectUser: true);
  }

  static Future<AuthResult> signUp({
    required String firstName,
    required String lastName,
    required String studentId,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    return _post('signup/', {
      'first_name': firstName.trim(),
      'last_name': lastName.trim(),
      'student_id': studentId.trim(),
      'email': email.trim(),
      'password': password,
      'confirm_password': confirmPassword,
    }, expectUser: true);
  }

  static Future<AuthResult> completeProfile({
    required String token,
    required String userType,
    required String institutionalId,
    required String contactNumber,
    int? programId,
    int? majorId,
    String? yearSection,
    bool contactOnly = false,
  }) async {
    return _post(
      'profile/complete/',
      {
        'user_type': userType,
        'student_id': userType == 'student' ? institutionalId.trim() : '',
        'institutional_id': userType == 'faculty' ? institutionalId.trim() : '',
        'contact_number': contactNumber.trim(),
        'program_id': programId,
        'major_id': majorId,
        if (yearSection != null) 'year_section': yearSection.trim(),
        if (contactOnly) 'contact_only': true,
      },
      expectUser: true,
      authorizationToken: token,
    );
  }

  static Future<Map<String, dynamic>> academicOptions() async {
    for (final baseUrl in _baseUrls) {
      try {
        final response = await http
            .get(Uri.parse('$baseUrl/academic-options/'))
            .timeout(const Duration(seconds: 5));
        if (response.statusCode != 200) {
          throw Exception('Unable to load programs.');
        }
        final result = _decodeJson(response.body);
        if (result['programs'] is! List || result['majors'] is! List) {
          throw Exception('Invalid academic options.');
        }
        ApiConfig.recordWorkingBaseUrl(
          baseUrl.replaceFirst(RegExp(r'/api/mobile/?$'), ''),
        );
        return result;
      } catch (_) {
        // Try the configured server candidates, just like authentication.
      }
    }
    throw Exception(
      'Unable to load programs. Check your connection and retry.',
    );
  }

  static Future<AuthResult> sendRecoveryCode({
    required String email,
    required String purpose,
    String channel = 'email',
    String phone = '',
    String? token,
  }) => _post('password-reset/', {
    'channel': channel,
    if (channel == 'sms')
      'phone': phone.trim()
    else
      'email': email.trim().toLowerCase(),
    'purpose': purpose,
  }, authorizationToken: token);

  static Future<AuthResult> verifyRecoveryCode({
    required String email,
    required String code,
    required String purpose,
    String channel = 'email',
    String phone = '',
    String? token,
  }) => _post(
    'password-reset/verify/',
    {
      'channel': channel,
      if (channel == 'sms')
        'phone': phone.trim()
      else
        'email': email.trim().toLowerCase(),
      'code': code,
      'purpose': purpose,
    },
    authorizationToken: token,
    expectUser: token != null,
  );

  static Future<AuthResult> confirmPasswordReset({
    required String email,
    required String recoveryGrant,
    required String newPassword,
    required String confirmPassword,
    String channel = 'email',
    String phone = '',
  }) => _post('password-reset/confirm/', {
    'channel': channel,
    if (channel == 'sms')
      'phone': phone.trim()
    else
      'email': email.trim().toLowerCase(),
    'recovery_grant': recoveryGrant,
    'new_password': newPassword,
    'confirm_password': confirmPassword,
  });

  static Future<AuthResult> _post(
    String path,
    Map<String, dynamic> body, {
    bool expectUser = false,
    String? authorizationToken,
  }) async {
    String? lastError;

    for (final baseUrl in _baseUrls) {
      try {
        final response = await http
            .post(
              Uri.parse('$baseUrl/$path'),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                if (authorizationToken != null)
                  'Authorization': 'Bearer $authorizationToken',
              },
              body: jsonEncode(body),
            )
            .timeout(
              Duration(seconds: path.startsWith('password-reset') ? 20 : 5),
            );

        final decoded = _decodeJson(response.body);

        if (response.statusCode >= 200 && response.statusCode < 300) {
          ApiConfig.recordWorkingBaseUrl(
            baseUrl.replaceFirst(RegExp(r'/api/mobile/?$'), ''),
          );
          AuthUser? user;
          if (expectUser && decoded['user'] is Map<String, dynamic>) {
            user = AuthUser.fromJson(decoded['user'] as Map<String, dynamic>);
          }
          return AuthResult(
            success: true,
            user: user,
            chatToken: decoded['chat_token'] as String?,
            message: decoded['message'] as String?,
            emailSent: decoded['email_sent'] == true,
            maskedEmail: decoded['masked_email'] as String?,
            recoveryGrant: decoded['recovery_grant'] as String?,
            recoveredUsername: decoded['username'] as String?,
            expiresIn: int.tryParse('${decoded['expires_in']}'),
            resendAfter: int.tryParse('${decoded['resend_after']}'),
          );
        }

        return AuthResult(
          success: false,
          message:
              decoded['error'] as String? ??
              'Request failed (${response.statusCode}).',
        );
      } catch (e) {
        // Keep the primary server in the error instead of showing the last
        // historical fallback address that also failed.
        lastError ??= 'Could not reach $baseUrl';
      }
    }

    return AuthResult(
      success: false,
      message: ApiConfig.usesPublicServer
          ? 'Cannot reach CampusHub online. Check your internet connection and retry.'
          : lastError ??
                'Cannot reach server. Use the same Wi-Fi or hotspot. '
                    'Django: runserver 0.0.0.0:8000\n'
                    'Set IP in lib/module_app/config/api_config.dart → ${ApiConfig.hostIp}',
    );
  }

  static Map<String, dynamic> _decodeJson(String responseBody) {
    try {
      return jsonDecode(responseBody) as Map<String, dynamic>;
    } catch (_) {
      return {'error': 'Server returned an invalid response.'};
    }
  }
}
