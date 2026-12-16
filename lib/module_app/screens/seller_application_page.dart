import 'package:campushub/module_app/theme/app_typography.dart';
import 'package:flutter/material.dart';

import '../widgets/home/home_preview_cards.dart';

/// Explains seller access before the user starts the application form.
class SellerApplicationPage extends StatelessWidget {
  const SellerApplicationPage({super.key, required this.onStart});

  final VoidCallback onStart;

  static const _requirements = [
    ('Complete your profile', 'Ensure your account information is accurate.'),
    (
      'Prepare your selling information',
      'Identify the products you intend to sell.',
    ),
    (
      'Agree to the seller terms',
      'Review the marketplace rules and seller policies.',
    ),
  ];

  static const _sectionStyle = TextStyle(
    fontFamily: AppTypography.family,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    fontVariations: [FontVariation('wght', 600)],
    color: HomeAppColors.navy,
    letterSpacing: 0,
    height: 1.4,
  );

  @override
  Widget build(BuildContext context) => SellerApplicationTheme(
    child: Scaffold(
      backgroundColor: HomeAppColors.white,
      appBar: AppBar(
        backgroundColor: HomeAppColors.white,
        foregroundColor: HomeAppColors.navy,
        surfaceTintColor: HomeAppColors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text('Seller Application'),
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          key: const ValueKey('seller-intro-scroll'),
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Become a CampusHub Seller',
                    style: AppTypography.screenHeader.copyWith(
                      color: HomeAppColors.navy,
                      fontSize: 22,
                      fontVariations: const [FontVariation('wght', 600)],
                      letterSpacing: 0,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const _Description(
                    'Apply to list and manage your products in the campus marketplace.',
                  ),
                  const SizedBox(height: 24),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0xFFE8EAF0),
                  ),
                  const SizedBox(height: 20),
                  const Text('Before you apply', style: _sectionStyle),
                  const SizedBox(height: 16),
                  for (var i = 0; i < _requirements.length; i++) ...[
                    Row(
                      key: ValueKey('seller-intro-requirement-$i'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${i + 1}.',
                          style: _sectionStyle.copyWith(fontSize: 14),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _requirements[i].$1,
                                style: AppTypography.fieldLabel.copyWith(
                                  color: HomeAppColors.navy,
                                  fontVariations: const [
                                    FontVariation('wght', 500),
                                  ],
                                  letterSpacing: 0,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 4),
                              _Description(_requirements[i].$2),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (i < _requirements.length - 1)
                      const SizedBox(height: 16),
                  ],
                  const SizedBox(height: 24),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0xFFE8EAF0),
                  ),
                  const SizedBox(height: 20),
                  const Text('Application Review', style: _sectionStyle),
                  const SizedBox(height: 8),
                  const _Description(
                    'The Marketplace Administrator will review your application '
                    'before granting seller access.',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: ColoredBox(
        color: HomeAppColors.white,
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('start-seller-application'),
                  onPressed: onStart,
                  style: FilledButton.styleFrom(
                    backgroundColor: HomeAppColors.navy,
                    foregroundColor: HomeAppColors.white,
                    minimumSize: const Size.fromHeight(48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: AppTypography.button,
                  ),
                  child: const Text(
                    'Start Application',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Description extends StatelessWidget {
  const _Description(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AppTypography.input.copyWith(
      color: const Color(0xFF515568),
      fontSize: 14,
      fontVariations: const [FontVariation('wght', 400)],
      letterSpacing: 0,
      height: 1.5,
    ),
  );
}

/// Scoped seller-flow typography and brand colors; other screens keep their theme.
class SellerApplicationTheme extends StatelessWidget {
  const SellerApplicationTheme({super.key, required this.child});
  final Widget child;
  TextTheme _textTheme(TextTheme base) {
    TextStyle? face(TextStyle? style) => style?.copyWith(
      fontFamily: AppTypography.family,
      color: const Color(0xFF17172A),
    );
    return base.copyWith(
      bodyLarge: face(base.bodyLarge),
      bodyMedium: face(base.bodyMedium),
      bodySmall: face(base.bodySmall),
      labelLarge: face(base.labelLarge),
      labelMedium: face(base.labelMedium),
      labelSmall: face(base.labelSmall),
      titleLarge: face(base.titleLarge),
      titleMedium: face(base.titleMedium),
      titleSmall: face(base.titleSmall),
      headlineLarge: face(base.headlineLarge),
      headlineMedium: face(base.headlineMedium),
      headlineSmall: face(base.headlineSmall),
      displayLarge: face(base.displayLarge),
      displayMedium: face(base.displayMedium),
      displaySmall: face(base.displaySmall),
    );
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    return Theme(
      data: base.copyWith(
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: HomeAppColors.navy,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        textTheme: _textTheme(base.textTheme),
        appBarTheme: base.appBarTheme.copyWith(
          titleTextStyle: _textTheme(base.textTheme).titleLarge?.copyWith(
            color: HomeAppColors.navy,
            fontWeight: FontWeight.w700,
          ),
        ),
        primaryTextTheme: base.primaryTextTheme.apply(
          fontFamily: AppTypography.family,
        ),
        textSelectionTheme: const TextSelectionThemeData(
          cursorColor: HomeAppColors.navy,
          selectionHandleColor: HomeAppColors.navy,
          selectionColor: Color(0x331A1851),
        ),
        colorScheme: base.colorScheme.copyWith(
          primary: HomeAppColors.navy,
          onPrimary: HomeAppColors.white,
          secondary: HomeAppColors.gold,
          onSecondary: HomeAppColors.navy,
          surface: HomeAppColors.white,
          onSurface: const Color(0xFF17172A),
          error: const Color(0xFFDC2626),
          onError: HomeAppColors.white,
        ),
      ),
      child: child,
    );
  }
}
