import '../routes/app_routes.dart';
import 'screen_controller.dart';
import 'session_controller.dart';

/// Waits for both the splash and the server-backed session restoration.
class StartupController extends CampusScreenController {
  StartupController({required this.onNavigate});

  final void Function(String route) onNavigate;
  String? _destination;
  bool _splashDone = false;

  Future<void> resolveDestination() async {
    final user = await SessionController.instance.restoreUser();
    if (isClosed) return;
    _destination = user == null ? AppRoutes.login : AppRoutes.forUser(user);
    if (_splashDone) onNavigate(_destination!);
  }

  void splashFinished() {
    if (isClosed) return;
    _splashDone = true;
    if (_destination != null) onNavigate(_destination!);
  }
}
