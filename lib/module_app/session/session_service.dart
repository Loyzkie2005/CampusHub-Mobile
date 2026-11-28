import '../controllers/session_controller.dart';
import '../services/auth_service.dart';
export '../controllers/session_controller.dart';

/// Compatibility API for callers that predate GetX dependency injection.
abstract final class SessionService {
  static Future<void> saveUser(
    AuthUser user, {
    String? chatToken,
    bool remember = true,
  }) => SessionController.instance.saveUser(
    user,
    chatToken: chatToken,
    remember: remember,
  );
  static Future<String?> loadChatToken() =>
      SessionController.instance.loadChatToken();
  static Future<AuthUser?> loadUser() => SessionController.instance.loadUser();
  static Future<bool> updateUser(
    AuthUser user, {
    String? chatToken,
    String? expectedToken,
  }) => SessionController.instance.updateUser(
    user,
    chatToken: chatToken,
    expectedToken: expectedToken,
  );
  static Future<void> clearUser() => SessionController.instance.clearUser();
  static Future<AuthUser?> restoreUser() =>
      SessionController.instance.restoreUser();
  static Future<bool> isLoggedIn() => SessionController.instance.isLoggedIn();
}
