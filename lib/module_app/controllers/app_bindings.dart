import 'package:get/get.dart';

import 'cart_controller.dart';
import 'chat_controller.dart';
import 'favorites_controller.dart';
import 'push_notification_controller.dart';
import 'session_controller.dart';
import 'theme_controller.dart';

/// Shared controllers live for the application; screen controllers are local.
class CampusHubBindings extends Bindings {
  @override
  void dependencies() {
    CartController.instance;
    ChatController.instance;
    FavoritesController.instance;
    PushNotificationController.instance;
    SessionController.instance;
    ThemeController.instance;
  }
}
