import 'package:flutter/material.dart';

import '../../theme/app_typography.dart';
import '../home/home_preview_cards.dart';

/// Centered empty-state body shared across Seller Dashboard cards.
class SellerEmptyStateContent extends StatelessWidget {
  const SellerEmptyStateContent({
    super.key,
    required this.icon,
    required this.title,
    required this.hint,
    this.teal = false,
  });

  final IconData icon;
  final String title;
  final String hint;
  final bool teal;

  @override
  Widget build(BuildContext context) {
    final accent = teal ? const Color(0xFF085041) : HomeAppColors.navy;
    final circleBg = teal ? const Color(0xFFE1F5EE) : const Color(0xFFEEF0F8);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: circleBg, shape: BoxShape.circle),
          child: Icon(icon, size: 20, color: accent),
        ),
        const SizedBox(height: 10),
        Text(
          title,
          textAlign: TextAlign.center,
          style: InterTypography.sized(14, weight: 600, color: accent),
        ),
        const SizedBox(height: 4),
        Text(
          hint,
          textAlign: TextAlign.center,
          style: InterTypography.sized(12, color: HomeAppColors.ink),
        ),
      ],
    );
  }
}

/// Standard white bordered card wrapper for Seller Dashboard empty states.
class SellerEmptyStateCard extends StatelessWidget {
  const SellerEmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.hint,
    this.teal = false,
  });

  final IconData icon;
  final String title;
  final String hint;
  final bool teal;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: HomeAppColors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: HomeAppColors.border),
    ),
    child: SellerEmptyStateContent(
      icon: icon,
      title: title,
      hint: hint,
      teal: teal,
    ),
  );
}
