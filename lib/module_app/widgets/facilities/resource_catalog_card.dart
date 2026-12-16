import 'package:flutter/material.dart';

import '../../models/facility_item.dart';
import '../../models/service_item.dart';
import '../../theme/app_typography.dart';
import '../product_image.dart';

/// Shared, read-only presentation for a facility or service. The caller owns
/// navigation; this card never approves, books, pays for or favorites a resource.
class ResourceCatalogCard extends StatelessWidget {
  const ResourceCatalogCard({
    super.key,
    required this.resource,
    required this.category,
    required this.price,
    required this.onDetails,
    this.information = '',
    this.statusLabel = '',
    this.statusOpen = true,
  });

  static const navy = Color(0xFF1A1851);
  // This card's requested star accent; the global mobile palette is unchanged.
  static const gold = Color(0xFFFCB315);
  static const border = Color(0xFFE2E8F0);
  static const secondary = Color(0xFF475569);
  static const ink = Color(0xFF17172A);
  static const paleNavy = Color(0xFFEEF0F8);

  final FacilityItem resource;
  final String category;
  final String information;
  final String price;
  final VoidCallback onDetails;

  /// Card-level availability, e.g. "Open for Booking" or "Unavailable".
  /// Empty hides the pill.
  final String statusLabel;
  final bool statusOpen;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: border),
    ),
    child: InkWell(
      onTap: onDetails,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 16 / 10,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ProductImage(
                  imageUrl: resource.resolvedImageUrl,
                  fallbackIcon: resource.icon,
                  fallbackColor: navy,
                  backgroundColor: Colors.white,
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  right: 8,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: ResourceReviewBadge(resource: resource),
                  ),
                ),
                if (resource.location.trim().isNotEmpty)
                  Positioned(
                    bottom: 8,
                    left: 8,
                    right: 8,
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: ResourceLocationLabel(location: resource.location),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (category.trim().isNotEmpty || statusLabel.isNotEmpty) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: Text(category, style: _text(12, ink))),
                      if (statusLabel.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: ResourceStatusPill(
                              label: statusLabel,
                              open: statusOpen,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  displayTitleCase(resource.name),
                  style: _text(16, navy, weight: FontWeight.w600),
                ),
                if (information.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    information.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _text(12, ink),
                  ),
                ],
              ],
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  price,
                  style: _text(
                    15,
                    navy,
                    weight: FontWeight.w600,
                  ).copyWith(fontFamilyFallback: const [AppTypography.family]),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: onDetails,
                  style: TextButton.styleFrom(
                    foregroundColor: navy,
                    backgroundColor: paleNavy,
                    minimumSize: const Size(double.infinity, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    'View Details',
                    textAlign: TextAlign.center,
                    style: _text(14, navy, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  static TextStyle _text(
    double size,
    Color color, {
    FontWeight weight = FontWeight.w400,
  }) => InterTypography.text(
    fontSize: size,
    color: color,
    fontWeight: weight,
    height: 1.3,
  );
}

const _openBackground = Color(0xFFE1F5EE);
const _openForeground = Color(0xFF085041);

/// Compact availability pill shared by facility and service cards.
class ResourceStatusPill extends StatelessWidget {
  const ResourceStatusPill({super.key, required this.label, this.open = true});
  final String label;
  final bool open;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Status: $label',
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        // Open = teal (same as the details badge); closed = pale navy.
        color: open ? _openBackground : ResourceCatalogCard.paleNavy,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: ResourceCatalogCard._text(
          12,
          open ? _openForeground : ResourceCatalogCard.ink,
          weight: FontWeight.w600,
        ),
      ),
    ),
  );
}

/// Display-only Title Case for names stored in ALL CAPS ("FUNCTION HALL" →
/// "Function Hall"). Mixed-case text is returned unchanged; nothing is saved.
String displayTitleCase(String value) {
  final hasLetters = value.toUpperCase() != value.toLowerCase();
  if (!hasLetters || value != value.toUpperCase()) return value;
  return value.toLowerCase().replaceAllMapped(
    RegExp(r"(^|[\s\-/(&])([a-z])"),
    (m) => '${m[1]}${m[2]!.toUpperCase()}',
  );
}

/// Card pill for a facility: only "Open for Booking" is bookable.
(String, bool) facilityCardStatus(FacilityItem facility) =>
    facility.status == 'Open for Booking'
    ? ('Open for Booking', true)
    : ('Unavailable', false);

/// Card pill for a service; leases take applications, others take requests.
(String, bool) serviceCardStatus(ServiceItem service) => !service.active
    ? ('Unavailable', false)
    : service.kind == 'lease'
    ? ('Open for Applications', true)
    : ('Open for Requests', true);

/// The saved location is readable over any photo. Long labels use a two-line
/// preview; the tooltip and accessible label retain the full recorded value.
class ResourceLocationLabel extends StatelessWidget {
  const ResourceLocationLabel({super.key, required this.location});
  final String location;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: location.trim(),
    child: Semantics(
      label: 'Location: ${location.trim()}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: ResourceCatalogCard.navy.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.location_on_outlined,
              size: 14,
              color: Colors.white,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                displayTitleCase(location.trim()),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ResourceCatalogCard._text(11, Colors.white),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Use both a valid aggregate rating AND an actual review count. Never use a
/// booking count as evidence of reviews. Missing API aggregates stay empty.
class ResourceReviewBadge extends StatelessWidget {
  const ResourceReviewBadge({super.key, required this.resource});
  final FacilityItem resource;

  @override
  Widget build(BuildContext context) {
    final rating = double.tryParse(resource.rating);
    final count = int.tryParse(resource.reviews);
    final rated =
        rating != null &&
        rating.isFinite &&
        rating >= 1 &&
        rating <= 5 &&
        count != null &&
        count > 0;
    if (!rated) return const SizedBox.shrink();
    final label = '${rating.toStringAsFixed(1)} ($count)';
    return Semantics(
      label:
          '${rating.toStringAsFixed(1)} out of 5 stars from $count ${count == 1 ? 'review' : 'reviews'}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
        decoration: BoxDecoration(
          color: ResourceCatalogCard.navy,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(Icons.star_rounded, size: 13, color: ResourceCatalogCard.gold),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                style: ResourceCatalogCard._text(
                  11,
                  Colors.white,
                  weight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Keep cards wide: a full row on phones and two columns only when
/// each card can be at least 360dp wide. Intrinsic rows align the bottom actions.
class ResourceCardGrid extends StatelessWidget {
  const ResourceCardGrid({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 732 ? 2 : 1;
      return Column(
        children: [
          for (var i = 0; i < children.length; i += columns) ...[
            if (i > 0) const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = 0; j < columns; j++) ...[
                    if (j > 0) const SizedBox(width: 12),
                    Expanded(
                      child: i + j < children.length
                          ? children[i + j]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

String facilityCardInformation(FacilityItem facility) {
  if (facility.capacityLabel.trim().isNotEmpty) return facility.capacityLabel;
  final capacity = int.tryParse(facility.capacity);
  return capacity != null && capacity > 0 ? '$capacity pax' : '';
}

/// The public service catalog already supplies active prices with billing units.
/// Only compare analysis fees sharing one unit; do not compare per-sample and
/// per-analysis fees or infer discounts/eligibility from an account type.
String serviceCardPrice(ServiceItem service) =>
    _normalizePesos(_serviceCardPrice(service));

/// "₱1700.00" → "₱1,700"; "₱604.8" → "₱604.80". Matches facility card format.
String _peso(double amount) {
  final parts = amount.toStringAsFixed(2).split('.');
  final whole = parts[0].replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
    (match) => '${match[1]},',
  );
  return '₱$whole${parts[1] == '00' ? '' : '.${parts[1]}'}';
}

String _normalizePesos(String label) =>
    label.replaceAllMapped(RegExp(r'₱\s*(\d[\d,]*(?:\.\d+)?)'), (match) {
      final amount = double.tryParse(match[1]!.replaceAll(',', ''));
      return amount == null || !amount.isFinite ? match[0]! : _peso(amount);
    });

/// Lease spaces publish `₱rate · method` per configured space.
const _leaseUnits = {
  'Per Month': 'month',
  'Fixed Monthly Rental': 'month',
  'Per Machine / Month': 'machine / month',
  'Per sqm / Month': 'm² / month',
};

String _serviceCardPrice(ServiceItem service) {
  if (service.kind == 'lease') {
    final lease = RegExp(r'^₱\s*([\d,]+(?:\.\d+)?) · (.+)$');
    final rates = <(double, String)>[];
    for (final entry in service.information) {
      if (!entry.key.endsWith(' pricing')) continue;
      final match = lease.firstMatch(entry.value.trim());
      final unit = match == null ? null : _leaseUnits[match[2]];
      final amount = match == null
          ? null
          : double.tryParse(match[1]!.replaceAll(',', ''));
      if (unit != null && amount != null && amount.isFinite && amount > 0) {
        rates.add((amount, unit));
      }
    }
    if (rates.isNotEmpty && rates.map((r) => r.$2).toSet().length == 1) {
      rates.sort((a, b) => a.$1.compareTo(b.$1));
      final varies = rates.map((r) => r.$1).toSet().length > 1;
      return '${varies ? 'From ' : ''}${_peso(rates.first.$1)} / ${rates.first.$2}';
    }
  }
  final pattern = RegExp(r'^₱\s*([\d,]+(?:\.\d+)?) per (sample|analysis)$');
  final fees = <(double, String)>[];
  for (final entry in service.information) {
    final match = pattern.firstMatch(entry.value.trim());
    if (match == null) continue;
    final amount = double.tryParse(match[1]!.replaceAll(',', ''));
    if (amount != null && amount.isFinite && amount >= 0) {
      fees.add((amount, match[2]!));
    }
  }
  if (service.kind == 'laboratory' &&
      fees.isNotEmpty &&
      fees.map((fee) => fee.$2).toSet().length == 1) {
    fees.sort((a, b) => a.$1.compareTo(b.$1));
    final varies = fees.map((fee) => fee.$1).toSet().length > 1;
    return '${varies ? 'From ' : ''}${_peso(fees.first.$1)} / ${fees.first.$2}';
  }
  for (final entry in service.information) {
    if (entry.key == 'Pricing' && entry.value.trim().isNotEmpty) {
      return entry.value;
    }
  }
  return service.facility.catalogPriceLabel.isNotEmpty
      ? service.facility.catalogPriceLabel
      : 'Contact office for pricing';
}
