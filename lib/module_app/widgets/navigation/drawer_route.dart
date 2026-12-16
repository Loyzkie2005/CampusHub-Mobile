import 'package:flutter/material.dart';

/// Instant route transition used only when switching drawer destinations.
Route<T> drawerRoute<T>(Widget page) => PageRouteBuilder<T>(
  pageBuilder: (_, _, _) => page,
  transitionDuration: Duration.zero,
  reverseTransitionDuration: Duration.zero,
);

/// Material 3 zoom transition used when opening a dedicated search page.
Route<T> searchZoomRoute<T>(Widget page) =>
    _ZoomSearchRoute<T>(builder: (_) => page);

class _ZoomSearchRoute<T> extends MaterialPageRoute<T> {
  _ZoomSearchRoute({required super.builder});

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => const ZoomPageTransitionsBuilder().buildTransitions(
    this,
    context,
    animation,
    secondaryAnimation,
    child,
  );
}
