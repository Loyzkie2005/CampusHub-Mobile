import 'package:campushub/module_app/theme/app_typography.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'module_app/routes/app_router.dart';
import 'module_app/routes/app_routes.dart';
import 'module_app/controllers/cart_controller.dart';
import 'module_app/controllers/push_notification_controller.dart';
import 'module_app/controllers/theme_controller.dart';
import 'module_app/controllers/app_bindings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  CampusHubBindings().dependencies();
  await CartController.instance.load();
  await ThemeController.instance.load();
  runApp(const CampusHubApp());
  // Request first-launch notification permission after the first visible frame,
  // before login; optional push errors must not block the startup screen.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(PushNotificationController.instance.start());
  });
}

class CampusHubApp extends StatefulWidget {
  const CampusHubApp({super.key});

  @override
  State<CampusHubApp> createState() => _CampusHubAppState();
}

class _CampusHubAppState extends State<CampusHubApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final _NotificationRouteObserver _notificationObserver;

  @override
  void initState() {
    super.initState();
    _notificationObserver = _NotificationRouteObserver(
      _scheduleNotificationOpen,
    );
    PushNotificationController.instance.pendingProductNotification.addListener(
      _scheduleNotificationOpen,
    );
    PushNotificationController.instance.stateChanges.addListener(
      _scheduleNotificationOpen,
    );
  }

  void _scheduleNotificationOpen() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _navigatorKey.currentState == null ||
          const [
            AppRoutes.startup,
            AppRoutes.login,
            AppRoutes.signup,
            AppRoutes.profileSetup,
            AppRoutes.foodPreferences,
            AppRoutes.welcome,
          ].contains(_notificationObserver.currentName)) {
        return;
      }
      final target = PushNotificationController.instance
          .takePendingProductNotification();
      if (target == null) return;
      final navigator = _navigatorKey.currentState!;
      if (_notificationObserver.currentName == AppRoutes.notificationProduct) {
        unawaited(
          navigator.pushReplacementNamed<void, void>(
            AppRoutes.notificationProduct,
            arguments: target,
          ),
        );
      } else {
        unawaited(
          navigator.pushNamed<void>(
            AppRoutes.notificationProduct,
            arguments: target,
          ),
        );
      }
    });
    // A native notification callback can arrive while Flutter is otherwise idle.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    PushNotificationController.instance.pendingProductNotification
        .removeListener(_scheduleNotificationOpen);
    PushNotificationController.instance.stateChanges.removeListener(
      _scheduleNotificationOpen,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<ThemeController>(
      init: ThemeController.instance,
      global: false,
      autoRemove: false,
      builder: (themeController) {
        final isLightMode = ThemeController.instance.isLightMode;

        return GetMaterialApp(
          initialBinding: CampusHubBindings(),
          navigatorKey: _navigatorKey,
          navigatorObservers: [_notificationObserver],
          title: 'CampusHub',
          debugShowCheckedModeBanner: false,
          theme: AppTypography.theme(
            ThemeData(
              brightness: Brightness.light,
              colorSchemeSeed: const Color(0xFF1A1851),
              fontFamily: AppTypography.family,
            ),
          ),
          darkTheme: AppTypography.theme(
            ThemeData(
              brightness: Brightness.dark,
              colorSchemeSeed: const Color(0xFFFCB315),
              fontFamily: AppTypography.family,
            ),
          ),
          themeMode: ThemeController.instance.themeMode,
          builder: (context, child) {
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: isLightMode
                    ? Brightness.dark
                    : Brightness.light,
                statusBarBrightness: isLightMode
                    ? Brightness.light
                    : Brightness.dark,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarIconBrightness: isLightMode
                    ? Brightness.dark
                    : Brightness.light,
                systemNavigationBarDividerColor: Colors.transparent,
                systemNavigationBarContrastEnforced: false,
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          initialRoute: AppRoutes.startup,
          onGenerateRoute: AppRouter.onGenerateRoute,
        );
      },
    );
  }
}

/// Wait for existing startup/login/profile routing before consuming a push tap.
class _NotificationRouteObserver extends NavigatorObserver {
  _NotificationRouteObserver(this.onChanged);
  final VoidCallback onChanged;
  String? currentName = AppRoutes.startup;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is! PageRoute) return;
    currentName = route.settings.name;
    onChanged();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute is! PageRoute) return;
    currentName = newRoute.settings.name;
    onChanged();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute is! PageRoute) return;
    currentName = previousRoute.settings.name;
    onChanged();
  }
}
