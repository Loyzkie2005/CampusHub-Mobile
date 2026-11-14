import 'package:flutter/material.dart';

import '../../theme/app_typography.dart';
import '../home/home_preview_cards.dart' show HomeAppColors;

/// Presentation of the existing Django facility status, independent of slots.
class FacilityStatusBadge extends StatelessWidget {
  const FacilityStatusBadge({
    super.key,
    required this.status,
    this.fontFamily = AppTypography.family,
  });

  final String status;
  final String fontFamily;

  @override
  Widget build(BuildContext context) {
    final (foreground, background) = switch (status) {
      'Open for Booking' => (HomeAppColors.navy, const Color(0xFFEEF0F8)),
      'Temporarily Unavailable' => (
        const Color(0xFF4A3300),
        const Color(0xFFFEF3D6),
      ),
      'Under Maintenance' => (const Color(0xFF17172A), Colors.white),
      _ => (const Color(0xFF17172A), const Color(0xFFF7F8FC)),
    };
    return Semantics(
      label: 'Facility status: $status',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(8),
          border: status == 'Under Maintenance'
              ? Border.all(color: const Color(0xFFE2E8F0))
              : null,
        ),
        child: Text(
          status,
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            fontVariations: fontFamily == 'Montserrat'
                ? const [FontVariation('wght', 600)]
                : null,
            height: 1.3,
          ).copyWith(color: foreground),
        ),
      ),
    );
  }
}
