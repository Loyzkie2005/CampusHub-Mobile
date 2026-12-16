import 'package:get/get.dart';
import 'controller_registry.dart';
import 'cart_controller.dart';
import 'favorites_controller.dart';
import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import '../services/auth_service.dart';
import '../services/push_device_api.dart';
import 'push_notification_controller.dart';

/// Persists the logged-in user across app restarts.
class SessionController extends GetxController {
  SessionController();

  static SessionController get instance =>
      permanentController(SessionController.new);
  AuthUser? _user;
  String? _snapshot;
  AuthUser? get user => _user;

  static const String _userKey = 'campushub_logged_user';
  static const String _chatTokenKey = 'campushub_chat_token';
  static const String _rememberKey = 'campushub_remember_login';
  // Login-form preference is separate from authenticated session restoration.
  static const String _rememberIdentifierKey = 'campushub_remember_identifier';
  static const String _rememberChoiceKey =
      'campushub_remember_identifier_enabled';
  Future<void>? _writes;
  int _generation = 0;

  // Keep the profile/token/remember writes together when asynchronous account
  // operations overlap. A failed write must not stall later logout/login.
  Future<T> _write<T>(Future<T> Function() operation) {
    final previous = _writes;
    final completed = Completer<void>();
    _writes = completed.future;
    return () async {
      try {
        if (previous != null) await previous;
        return await operation();
      } finally {
        if (identical(_writes, completed.future)) _writes = null;
        completed.complete();
      }
    }();
  }

  String _encodeUser(AuthUser user) {
    return jsonEncode({
      'id': user.id,
      'username': user.studentId,
      'email': user.email,
      'first_name': user.firstName,
      'last_name': user.lastName,
      'full_name': user.fullName,
      'role': user.role,
      'user_type': user.userType,
      'program_id': user.programId,
      'major_id': user.majorId,
      'program': user.program,
      'major': user.major,
      'student_id': user.profileStudentId,
      'institutional_id': user.institutionalId,
      'contact_number': user.contactNumber,
      'year_section': user.yearSection,
      'profile_photo_url': user.profilePhotoUrl,
      'cover_photo_url': user.coverPhotoUrl,
      'profile_completed': user.profileCompleted,
      'onboarding_stage': user.onboardingStage,
      'preferred_category_ids': user.preferredCategoryIds,
      'email_verified': user.emailVerified,
    });
  }

  /// Read only the opted-in identifier; this cannot authenticate an account.
  Future<({bool enabled, String identifier})> rememberedLogin() async {
    final pending = _writes;
    if (pending != null) await pending;
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_rememberChoiceKey) ?? true;
    return (
      enabled: enabled,
      identifier: enabled ? prefs.getString(_rememberIdentifierKey) ?? '' : '',
    );
  }

  /// Unchecking Remember me immediately forgets the stored login identifier.
  Future<void> forgetRememberedLogin() => _write(() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rememberChoiceKey, false);
    await prefs.remove(_rememberIdentifierKey);
  });

  /// Save the user after successful login.
  Future<void> saveUser(
    AuthUser user, {
    String? chatToken,
    bool remember = true,
    String? loginIdentifier,
  }) {
    _generation++;
    return _write(() async {
      final prefs = await SharedPreferences.getInstance();
      // An interrupted save must not leave an older login restorable.
      await prefs.setBool(_rememberKey, false);
      await prefs.remove(_chatTokenKey);
      await prefs.setString(_userKey, _encodeUser(user));
      if (chatToken != null && chatToken.isNotEmpty) {
        await prefs.setString(_chatTokenKey, chatToken);
      }
      await prefs.setBool(_rememberChoiceKey, remember);
      await prefs.remove(_rememberIdentifierKey);
      final identifier = (loginIdentifier ?? user.studentId).trim();
      if (remember && identifier.isNotEmpty) {
        await prefs.setString(_rememberIdentifierKey, identifier);
      }
      await prefs.setBool(_rememberKey, remember);
      _syncSession(user, prefs);
    });
  }

  Future<String?> loadChatToken() async {
    final pending = _writes;
    if (pending != null) await pending;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_chatTokenKey);
  }

  Future<bool> updateUser(
    AuthUser user, {
    String? chatToken,
    String? expectedToken,
  }) {
    final generation = _generation;
    return _write(() async {
      final prefs = await SharedPreferences.getInstance();
      if (generation != _generation ||
          _readUser(prefs)?.id != user.id ||
          (expectedToken != null &&
              prefs.getString(_chatTokenKey) != expectedToken)) {
        return false;
      }
      await prefs.setString(_userKey, _encodeUser(user));
      if (chatToken != null && chatToken.isNotEmpty) {
        await prefs.setString(_chatTokenKey, chatToken);
      }
      _syncSession(user, prefs);
      return true;
    });
  }

  /// Load the user (returns null if not logged in).
  Future<AuthUser?> loadUser() async {
    final pending = _writes;
    if (pending != null) await pending;
    final prefs = await SharedPreferences.getInstance();
    final user = _readUser(prefs);
    _publishUser(user, prefs);
    return user;
  }

  AuthUser? _readUser(SharedPreferences prefs) {
    final data = prefs.getString(_userKey);
    if (data == null) return null;
    try {
      final map = jsonDecode(data) as Map<String, dynamic>;
      return AuthUser.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  /// Clear the user session (logout).
  Future<void> clearUser() {
    _generation++;
    return _write(() async {
      final prefs = await SharedPreferences.getInstance();
      // Upgrade compatibility: an older opted-in session has no separate
      // remembered identifier. Preserve its username on explicit logout only.
      if (!prefs.containsKey(_rememberChoiceKey) &&
          prefs.getBool(_rememberKey) == true) {
        final identifier = _readUser(prefs)?.studentId.trim() ?? '';
        if (identifier.isNotEmpty) {
          await prefs.setBool(_rememberChoiceKey, true);
          await prefs.setString(_rememberIdentifierKey, identifier);
        }
      }
      await _clearStoredSession(prefs);
    });
  }

  Future<void> _clearStoredSession(SharedPreferences prefs) async {
    await prefs.setBool(_rememberKey, false);
    await prefs.remove(_userKey);
    await prefs.remove(_chatTokenKey);
    await prefs.remove(_rememberKey);
    _publishUser(null, prefs);
    await PushNotificationController.instance.clearSession();
  }

  /// Restore only a complete saved login that Django confirms still belongs to
  /// the cached account. Offline failures preserve storage but open Login.
  Future<AuthUser?> restoreUser() async {
    final pending = _writes;
    if (pending != null) await pending;
    final prefs = await SharedPreferences.getInstance();
    final generation = _generation;
    final cached = _readUser(prefs);
    final token = prefs.getString(_chatTokenKey);
    final remember = prefs.getBool(_rememberKey);
    final complete =
        remember == true &&
        cached != null &&
        cached.id > 0 &&
        token != null &&
        token.isNotEmpty;
    final validation = complete
        ? await AuthService.restoreSession(token)
        : (user: null, rejected: true, baseUrl: null);
    return _write(() async {
      // Logout or another login wins over an older startup request.
      if (generation != _generation ||
          _readUser(prefs)?.id != cached?.id ||
          prefs.getString(_chatTokenKey) != token ||
          prefs.getBool(_rememberKey) != remember) {
        return null;
      }
      final user = validation.user;
      if (validation.rejected || (user != null && user.id != cached?.id)) {
        _generation++;
        await _clearStoredSession(prefs);
        return null;
      }
      if (user == null) {
        _syncSession(null, prefs);
        return null;
      }
      await prefs.setString(_userKey, _encodeUser(user));
      if (validation.baseUrl != null) {
        ApiConfig.recordWorkingBaseUrl(validation.baseUrl!);
      }
      _syncSession(user, prefs);
      return user;
    });
  }

  Future<bool> isLoggedIn() async => await restoreUser() != null;

  void _publishUser(AuthUser? user, SharedPreferences prefs) {
    if (Get.isRegistered<CartController>()) {
      final signedIn = prefs.getString(_chatTokenKey)?.isNotEmpty == true;
      CartController.instance.selectAccount(signedIn ? user?.id : null, prefs);
    }
    final snapshot = user == null ? null : _encodeUser(user);
    if (_snapshot == snapshot) return;
    _snapshot = snapshot;
    _user = user;
    if (Get.isRegistered<FavoritesController>()) {
      FavoritesController.instance.selectAccount(user?.id);
    }
    update();
  }

  void _syncSession(AuthUser? user, SharedPreferences prefs) {
    _publishUser(user, prefs);
    final token = prefs.getString(_chatTokenKey);
    PushNotificationController.instance.setSession(
      user != null && token != null && token.isNotEmpty
          ? PushSession(userId: user.id, token: token)
          : null,
    );
  }
}
