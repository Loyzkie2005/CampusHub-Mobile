import 'dart:ui' as ui;

import 'package:campushub/module_app/theme/app_typography.dart';
import 'package:flutter/material.dart';
import '../routes/app_routes.dart';
import '../services/food_preferences_service.dart';
import '../controllers/session_controller.dart';
import 'profile_setup_screen.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/food_preferences_screen_controllers.dart';

abstract final class _FoodStyle {
  static const navy = OnboardingColors.navy;
  static const ink = OnboardingColors.ink;
  static const mutedFill = OnboardingColors.mutedFill;
  static const border = OnboardingColors.border;
  static const radius = BorderRadius.all(Radius.circular(12));
  static const spacing = 16.0;
  static const motion = Duration(milliseconds: 160);

  static IconData iconForCategory(String name) {
    final normalized = name.trim().toLowerCase();
    if (normalized.contains('meal')) return Icons.restaurant_rounded;
    if (normalized.contains('snack')) return Icons.cookie_outlined;
    if (normalized.contains('dessert')) return Icons.icecream_outlined;
    if (normalized.contains('beverage') || normalized.contains('drink')) {
      return Icons.local_cafe_outlined;
    }
    return Icons.local_dining_outlined;
  }

  static ThemeData theme(BuildContext context) => AppTypography.theme(
    ThemeData(
      useMaterial3: true,
      fontFamily: AppTypography.family,
      scaffoldBackgroundColor: Colors.white,
      colorScheme: ColorScheme.fromSeed(
        seedColor: navy,
        primary: navy,
        surface: Colors.white,
      ),
    ),
  );
}

class FoodPreferencesScreen extends StatefulWidget {
  const FoodPreferencesScreen({
    super.key,
    this.editing = false,
    this.service = const FoodPreferencesService(),
  });
  final bool editing;
  final FoodPreferencesService service;
  @override
  State<FoodPreferencesScreen> createState() => _FoodPreferencesScreenState();
}

class _FoodPreferencesScreenState extends State<FoodPreferencesScreen> {
  late final FoodPreferencesScreenController _screen =
      FoodPreferencesScreenController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<FoodPreferencesScreenController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );
  @override
  void dispose() {
    _screen.onDelete();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _screen.change(() {
      _screen._loading = true;
      _screen._error = null;
    });
    try {
      final data = await widget.service.load();
      if (!mounted) return;
      if (!widget.editing && data.user.onboardingStage != 'preferences') {
        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil(AppRoutes.forUser(data.user), (_) => false);
        return;
      }
      _screen.change(() {
        _screen._data = data;
        _screen._selected.clear();
        _screen._selected.addAll(data.user.preferredCategoryIds);
      });
    } on FoodPreferenceException catch (error) {
      if (mounted) _screen.change(() => _screen._error = error.message);
    } finally {
      if (mounted) _screen.change(() => _screen._loading = false);
    }
  }

  Future<void> _save({bool skip = false}) async {
    if (_screen._saving) return;
    _screen.change(() {
      _screen._saving = true;
      _screen._error = null;
    });
    try {
      final data = skip
          ? await widget.service.skip()
          : await widget.service.save(_screen._selected.toList());
      if (!mounted) return;
      if (widget.editing) {
        Navigator.of(context).pop(data.user);
      } else {
        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil(AppRoutes.forUser(data.user), (_) => false);
      }
    } on FoodPreferenceException catch (error) {
      if (mounted) _screen.change(() => _screen._error = error.message);
    } finally {
      if (mounted) _screen.change(() => _screen._saving = false);
    }
  }

  Future<void> _back() async {
    if (_screen._saving) return;
    if (widget.editing) {
      Navigator.of(context).pop();
      return;
    }
    final user =
        _screen._data?.user ?? await SessionController.instance.loadUser();
    if (!mounted) return;
    if (user == null) {
      Navigator.of(
        context,
      ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProfileSetupScreen(editingUser: user),
      ),
    );
  }

  Widget _buildView(BuildContext context) {
    final canSubmit =
        !_screen._loading &&
        !_screen._saving &&
        _screen._data != null &&
        (widget.editing || _screen._selected.isNotEmpty);

    return Theme(
      data: _FoodStyle.theme(context),
      child: Builder(
        builder: (context) => PopScope(
          canPop: widget.editing && !_screen._saving,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) _back();
          },
          child: Scaffold(
            backgroundColor: Colors.white,
            appBar: OnboardingStepAppBar(
              step: 4,
              title: widget.editing ? 'Personalize' : 'Set Up Profile',
              showProgress: !widget.editing,
              onBack: _screen._saving ? null : _back,
            ),
            bottomNavigationBar: OnboardingBottomBar(
              buttonKey: const ValueKey('food-preferences-submit'),
              label: widget.editing ? 'Save Preferences' : 'Finish',
              busy: _screen._saving,
              includeKeyboardInset: false,
              topAction: widget.editing
                  ? null
                  : TextButton(
                      onPressed: _screen._saving
                          ? null
                          : () => _save(skip: true),
                      style: TextButton.styleFrom(
                        foregroundColor: _FoodStyle.navy,
                        minimumSize: const Size(double.infinity, 44),
                        textStyle: const TextStyle(
                          fontFamily: AppTypography.family,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: const Text('Skip for Now'),
                    ),
              onPressed: canSubmit ? () => _save() : null,
            ),
            body: SafeArea(
              top: false,
              child: Column(
                children: [
                  if (!widget.editing)
                    const OnboardingStepProgressBar(step: 4),
                  Expanded(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
                          children: [
                      const Text(
                        'What Food and Drinks Do You Like?',
                        style: TextStyle(
                          fontFamily: AppTypography.family,
                          color: _FoodStyle.navy,
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Select your favorites to personalize your CampusHub experience.',
                        style: TextStyle(
                          fontFamily: AppTypography.family,
                          color: _FoodStyle.ink,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (_screen._loading)
                        const Center(
                          child: CircularProgressIndicator(
                            color: _FoodStyle.navy,
                          ),
                        ),
                      if (_screen._data != null)
                        LayoutBuilder(
                          builder: (context, constraints) => Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              for (final category in _screen._data!.categories)
                                SizedBox(
                                  width: (constraints.maxWidth - 12) / 2,
                                  child: _card(category),
                                ),
                            ],
                          ),
                        ),
                      if (_screen._error != null) ...[
                        const SizedBox(height: _FoodStyle.spacing),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _screen._error!,
                            style: const TextStyle(
                              fontFamily: AppTypography.family,
                              color: OnboardingColors.error,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        if (_screen._data == null)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: _screen._loading ? null : _load,
                              child: const Text('Retry'),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  ),
),
);
}

  Widget _card(FoodCategory category) {
    final selected = _screen._selected.contains(category.id);
    return Semantics(
      button: true,
      selected: selected,
      label: category.name,
      enabled: !_screen._saving,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : _FoodStyle.motion,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: _FoodStyle.radius,
          border: Border.all(
            color: selected ? _FoodStyle.navy : _FoodStyle.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: _FoodStyle.radius,
          child: InkWell(
            borderRadius: _FoodStyle.radius,
            onTap: _screen._saving
                ? null
                : () => _screen.change(() {
                    if (!_screen._selected.add(category.id)) {
                      _screen._selected.remove(category.id);
                    }
                    _screen._error = null;
                  }),
            child: Stack(
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 88),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(
                              color: _FoodStyle.mutedFill,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              _FoodStyle.iconForCategory(category.name),
                              size: 20,
                              color: _FoodStyle.navy,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            category.name,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: AppTypography.family,
                              color: _FoodStyle.navy,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (selected)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: const BoxDecoration(
                        color: _FoodStyle.navy,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.check,
                        color: Colors.white,
                        size: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CampusWelcomeScreen extends StatefulWidget {
  const CampusWelcomeScreen({
    super.key,
    this.service = const FoodPreferencesService(),
  });
  final FoodPreferencesService service;
  @override
  State<CampusWelcomeScreen> createState() => _CampusWelcomeScreenState();
}

class _CampusWelcomeScreenState extends State<CampusWelcomeScreen>
    with SingleTickerProviderStateMixin {
  late final CampusWelcomeScreenController _screen =
      CampusWelcomeScreenController(() => widget);
  late final AnimationController _checkController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  Widget build(BuildContext context) =>
      GetBuilder<CampusWelcomeScreenController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );
  @override
  void dispose() {
    _checkController.dispose();
    _screen.onDelete();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _checkController.value = 1;
      } else {
        _checkController.forward(from: 0);
      }
    });
  }

  String _extractFirstName(String first, String full) {
    final trimmedFirst = first.trim();
    if (trimmedFirst.isNotEmpty) return trimmedFirst;
    final parts = full.trim().split(RegExp(r'\s+'));
    return parts.isNotEmpty ? parts.first : '';
  }

  Future<void> _load() async {
    _screen.change(() {
      _screen._loading = true;
      _screen._error = null;
    });
    final cached = await SessionController.instance.loadUser();
    if (mounted && cached != null) {
      _screen._firstName = _extractFirstName(cached.firstName, cached.fullName);
    }
    try {
      final state = await widget.service.load();
      if (!mounted) return;
      if (state.user.onboardingStage != 'welcome') {
        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil(AppRoutes.forUser(state.user), (_) => false);
        return;
      }
      _screen.change(() {
        _screen._firstName = _extractFirstName(
          state.user.firstName,
          state.user.fullName,
        );
      });
    } on FoodPreferenceException catch (error) {
      if (mounted) _screen.change(() => _screen._error = error.message);
    } finally {
      if (mounted) _screen.change(() => _screen._loading = false);
    }
  }

  Future<void> _finish() async {
    if (_screen._busy) return;
    _screen.change(() {
      _screen._busy = true;
      _screen._error = null;
    });
    try {
      final data = await widget.service.finish();
      if (mounted) {
        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil(AppRoutes.forUser(data.user), (_) => false);
      }
    } on FoodPreferenceException catch (error) {
      if (mounted) _screen.change(() => _screen._error = error.message);
    } finally {
      if (mounted) _screen.change(() => _screen._busy = false);
    }
  }

  Widget _buildView(BuildContext context) {
    final firstName = _screen._firstName;
    final heading = firstName.isEmpty
        ? "You're All Set!"
        : "You're All Set, $firstName!";
    final canStart =
        !_screen._busy && !_screen._loading && _screen._error == null;

    return Theme(
      data: _FoodStyle.theme(context),
      child: PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: Colors.white,
          bottomNavigationBar: OnboardingBottomBar(
            buttonKey: const ValueKey('welcome-start-exploring'),
            label: 'Start Exploring',
            busy: _screen._busy,
            includeKeyboardInset: false,
            onPressed: canStart ? _finish : null,
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        label: 'Setup complete',
                        image: true,
                        child: SizedBox.square(
                          dimension: 96,
                          child: AnimatedBuilder(
                            animation: _checkController,
                            builder: (_, _) => CustomPaint(
                              painter: _SuccessSequencePainter(
                                t: _checkController.value,
                              ),
                            ),
                          ),
                        ),
                      ),
                      AnimatedBuilder(
                        animation: _checkController,
                        builder: (_, child) {
                          final v = Curves.easeOut.transform(
                            ((_checkController.value - 0.69) / 0.2).clamp(0.0, 1.0),
                          );
                          return Opacity(
                            opacity: v,
                            child: Transform.translate(
                              offset: Offset(0, 8 * (1 - v)),
                              child: child,
                            ),
                          );
                        },
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(height: 24),
                            Text(
                              heading,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: AppTypography.family,
                                color: _FoodStyle.navy,
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Explore campus products and book facilities.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: AppTypography.family,
                                color: _FoodStyle.ink,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_screen._error != null) ...[
                        const SizedBox(height: 16),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _screen._error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: AppTypography.family,
                              color: OnboardingColors.error,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _screen._loading ? null : _load,
                          child: const Text('Retry'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Gold loading ring -> navy circle fills -> white check draws (same colors as add-to-cart).
/// t: 0–0.50 spin, 0.50–0.69 fill, 0.69–0.94 check.
class _SuccessSequencePainter extends CustomPainter {
  const _SuccessSequencePainter({required this.t});

  final double t;

  static const _gold = Color(0xFFFCB315);
  static const _navy = Color(0xFF1A1851);
  static const _track = Color(0xFFEEF0F8);

  double _phase(double start, double end) =>
      ((t - start) / (end - start)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    const stroke = 6.0;
    final ringRadius = radius - stroke / 2;
    final fill = Curves.easeOutBack.transform(_phase(0.50, 0.69));

    if (fill < 1) {
      // Light track + spinning gold arc.
      canvas.drawCircle(
        center,
        ringRadius,
        Paint()
          ..color = _track
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
      final spin = t * 3.2 * 3.14159265 * 2;
      final sweep = 3.14159265 * (0.55 + 0.9 * _phase(0, 0.5));
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: ringRadius),
        -3.14159265 / 2 + spin,
        sweep,
        false,
        Paint()
          ..color = _gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }

    if (fill > 0) {
      final scale = 0.85 + 0.15 * fill;
      canvas.drawCircle(
        center,
        radius * scale.clamp(0.0, 1.05),
        Paint()..color = _navy.withValues(alpha: fill.clamp(0.0, 1.0)),
      );
    }

    final check = Curves.easeOutCubic.transform(_phase(0.69, 0.94));
    if (check <= 0) return;
    final path = ui.Path()
      ..moveTo(size.width * 0.30, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.66)
      ..lineTo(size.width * 0.71, size.height * 0.37);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * check),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SuccessSequencePainter oldDelegate) =>
      oldDelegate.t != t;
}
