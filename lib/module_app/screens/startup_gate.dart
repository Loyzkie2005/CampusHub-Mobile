import 'package:flutter/material.dart';

import '../controllers/startup_controller.dart';
import 'splash_screen.dart';

class StartupGate extends StatefulWidget {
  const StartupGate({super.key});

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> {
  late final _startup = StartupController(onNavigate: _navigate);

  @override
  void initState() {
    super.initState();
    _startup.resolveDestination();
  }

  void _navigate(String route) {
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(route);
  }

  @override
  void dispose() {
    _startup.onDelete();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CampusHubIntroScreen(onFinished: _startup.splashFinished);
  }
}
