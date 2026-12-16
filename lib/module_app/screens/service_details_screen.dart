import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/service_item.dart';
import '../widgets/product_image.dart';
import '../services/service_catalog.dart';
import '../widgets/facilities/booking_widgets.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/service_details_screen_controllers.dart';

class ServiceDetailsScreen extends StatefulWidget {
  const ServiceDetailsScreen({
    super.key,
    required this.service,
    this.catalog = const ServiceCatalog(),
  });
  final ServiceItem service;
  final ServiceCatalog catalog;
  @override
  State<ServiceDetailsScreen> createState() => _ServiceDetailsScreenState();
}

class _ServiceDetailsScreenState extends State<ServiceDetailsScreen> {
  late final ServiceDetailsScreenController _screen =
      ServiceDetailsScreenController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<ServiceDetailsScreenController>(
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
    _screen._details = widget.catalog.fetchService(widget.service.id);
  }

  void _requirements(ServiceItem service) {
    final guidance = switch (service.kind) {
      'laboratory' =>
        'Contact the office about the required sample quantity, sealing and handling before submitting a sample. The office verifies sample acceptance and laboratory resources.',
      'assessment' =>
        'Contact the office to confirm assessment eligibility, required documents and the available BPP NC II assessment schedule. Office hours do not confirm an assessment slot.',
      'lease' =>
        'Contact the office about available commercial spaces, the application requirements and lease conditions. The office reviews the application before any lease agreement.',
      _ =>
        'Contact the office to confirm the requirements and arrangements for this service.',
    };
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  service.actionLabel,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: bookingNavy,
                  ),
                ),
                const SizedBox(height: 12),
                Text(guidance, style: const TextStyle(color: bookingNavy)),
                const SizedBox(height: 16),
                _HowItWorks(service: service),
                if (service.facility.location.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      'Office / Location: ${service.facility.location}',
                    ),
                  ),
                const SizedBox(height: 12),
                const Text(
                  'Online submission is not available yet. No request has been submitted.',
                  style: TextStyle(color: _serviceInk),
                ),
                const SizedBox(height: 20),
                BookingButton(
                  label: 'Message Office',
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    messageFacilitiesAdmin(context, service.id);
                  },
                ),
                TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildView(BuildContext context) => FutureBuilder<ServiceItem>(
    future: _screen._details,
    builder: (context, snapshot) {
      final service = snapshot.data;
      final loaded =
          snapshot.connectionState == ConnectionState.done &&
          !snapshot.hasError &&
          service != null &&
          service.active;
      return Scaffold(
        backgroundColor: Colors.white,
        body: BookingScaffold(
          embedded: true,
          title: 'Service Details',
          bottom: loaded
              ? Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('service-chat-button'),
                        onPressed: () =>
                            messageFacilitiesAdmin(context, service.id),
                        icon: const Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 19,
                        ),
                        label: const Text('Chat'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: bookingNavy,
                          side: const BorderSide(
                            color: bookingNavy,
                            width: 1.2,
                          ),
                          minimumSize: const Size(0, 52),
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        key: const ValueKey('service-request-button'),
                        onPressed: () => _requirements(service),
                        style: FilledButton.styleFrom(
                          backgroundColor: bookingGold,
                          foregroundColor: bookingNavy,
                          elevation: 0,
                          minimumSize: const Size(0, 52),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: Text(
                          service.actionLabel,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                )
              : null,
          child: !loaded
              ? SafeArea(
                  child: Stack(
                    children: [
                      Positioned(
                        left: 12,
                        top: 8,
                        child: _ServiceGalleryButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                      Center(
                        child: snapshot.connectionState != ConnectionState.done
                            ? const CircularProgressIndicator(
                                color: bookingNavy,
                              )
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'This service could not be loaded or is no longer available.',
                                  ),
                                  TextButton(
                                    onPressed: () => _screen.change(() {
                                      _screen._details = widget.catalog
                                          .fetchService(widget.service.id);
                                    }),
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    _ServiceHeroGallery(
                      images: service.facility.allImageUrls,
                      fallbackIcon: service.facility.icon,
                      serviceId: service.id,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            service.name,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: bookingNavy,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: _ServiceChip(service.category),
                          ),
                          const SizedBox(height: 20),
                          ..._serviceBody(service),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      );
    },
  );
}

const _serviceControlSurface = Color(0xFFF5F6FA);
const _serviceMuted = Color(0xFF50596D);

/// Full-bleed photo carousel matching the facility details hero.
class _ServiceHeroGallery extends StatefulWidget {
  const _ServiceHeroGallery({
    required this.images,
    required this.fallbackIcon,
    required this.serviceId,
  });
  final List<String> images;
  final IconData fallbackIcon;
  final Object serviceId;

  @override
  State<_ServiceHeroGallery> createState() => _ServiceHeroGalleryState();
}

class _ServiceHeroGalleryState extends State<_ServiceHeroGallery> {
  final _controller = PageController();
  int _index = 0;
  bool _favorite = false;

  String get _favoriteKey => 'service_favorite_${widget.serviceId}';

  @override
  void initState() {
    super.initState();
    _loadFavorite();
  }

  Future<void> _loadFavorite() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _favorite = preferences.getBool(_favoriteKey) ?? false);
  }

  Future<void> _toggleFavorite() async {
    setState(() => _favorite = !_favorite);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_favoriteKey, _favorite);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final images = widget.images;
      final topInset = MediaQuery.paddingOf(context).top;
      final height = constraints.maxWidth.clamp(300.0, 420.0) + topInset;
      final dotCount = images.length.clamp(0, 5);
      final firstDot = images.isEmpty
          ? 0
          : (_index - 2).clamp(0, images.length - dotCount);
      return SizedBox(
        key: const ValueKey('service-hero-gallery'),
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _controller,
              itemCount: images.isEmpty ? 1 : images.length,
              onPageChanged: (value) => setState(() => _index = value),
              itemBuilder: (context, index) => Semantics(
                image: true,
                label: images.isEmpty
                    ? 'No service photo provided'
                    : 'Service photo ${index + 1} of ${images.length}',
                child: ProductImage(
                  imageUrl: images.isEmpty ? '' : images[index],
                  fallbackIcon: widget.fallbackIcon,
                  fallbackColor: _serviceMuted,
                  fallbackSize: 44,
                  backgroundColor: _serviceControlSurface,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            if (images.length > 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: 16,
                child: ExcludeSemantics(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (
                        var index = firstDot;
                        index < firstDot + dotCount;
                        index++
                      )
                        AnimatedContainer(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 160),
                          curve: Curves.easeOutCubic,
                          width: index == _index ? 18 : 6,
                          height: 6,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: index == _index
                                ? bookingGold
                                : Colors.white.withValues(alpha: .38),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            Positioned(
              left: 12,
              right: 12,
              top: topInset + 8,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _ServiceGalleryButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  _ServiceGalleryButton(
                    key: const ValueKey('service-bookmark-button'),
                    tooltip: _favorite
                        ? 'Remove saved service'
                        : 'Save service',
                    icon: _favorite
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    onPressed: _toggleFavorite,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _ServiceGalleryButton extends StatelessWidget {
  const _ServiceGalleryButton({
    super.key,
    required this.onPressed,
    this.tooltip = 'Back',
    this.icon = Icons.arrow_back,
  });
  final VoidCallback onPressed;
  final String tooltip;
  final IconData icon;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: ColoredBox(
      color: _serviceControlSurface,
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(icon),
        onPressed: onPressed,
        style: IconButton.styleFrom(
          foregroundColor: bookingNavy,
          minimumSize: const Size(48, 48),
          shape: const CircleBorder(),
        ),
      ),
    ),
  );
}

// Opening days in calendar order (Monday first).
const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];



// ---------------------------------------------------------------------------
// Service detail body: pricing table, how it works, checklist, schedule.
// ---------------------------------------------------------------------------
const _serviceInk = Color(0xFF17172A);
const _serviceLightNavy = Color(0xFFEEF0F8);
const _serviceBorder = Color(0xFFE2E8F0);
const _serviceTeal = Color(0xFF085041);
const _serviceTealBg = Color(0xFFE1F5EE);

List<Widget> _serviceBody(ServiceItem service) {
  final facility = service.facility;
  final info = service.information;
  final weekdays = info.where((row) => _weekdays.contains(row.key)).toList();
  final prices = info.where(_isPriceRow).toList();
  final turnaround = info
      .where((row) => row.key == 'Turnaround')
      .map((row) => row.value)
      .firstOrNull;
  const hidden = {'Pricing', 'Turnaround', 'Sample submission'};
  final details = info
      .where(
        (row) =>
            !_weekdays.contains(row.key) &&
            !hidden.contains(row.key) &&
            !prices.contains(row),
      )
      .toList();
  final inCharge = switch (service.kind) {
    'laboratory' => 'Food Analysis Hub Coordinator',
    'assessment' => 'Assessment Center Coordinator',
    _ => '',
  };
  return [
    if (facility.description.isNotEmpty)
      BookingSection('About This Service', child: Text(facility.description)),
    if (prices.isNotEmpty)
      BookingSection('Pricing', child: _PriceTable(rows: prices))
    else if (facility.priceLabel.isNotEmpty)
      BookingSection('Pricing', child: Text(facility.priceLabel)),
    BookingSection(
      'How It Works',
      child: _HowItWorks(service: service, turnaround: turnaround),
    ),
    BookingSection(
      'Requirements',
      child: _Checklist(
        items: _requirementLines(facility.requirements),
        empty: 'Contact the office to confirm the requirements.',
      ),
    ),
    if (weekdays.isNotEmpty)
      BookingSection('Office Hours', child: _Schedule(rows: weekdays)),
    if (facility.location.isNotEmpty || inCharge.isNotEmpty)
      BookingSection(
        'Location',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (facility.location.isNotEmpty)
              _InfoLine(icon: Icons.place_outlined, text: facility.location),
            if (inCharge.isNotEmpty)
              _InfoLine(
                icon: Icons.badge_outlined,
                text: 'In-Charge: $inCharge',
              ),
          ],
        ),
      ),
    if (details.isNotEmpty)
      BookingSection(
        'Details',
        child: Column(
          children: [
            for (final row in details)
              _KeyValueRow(label: row.key, value: row.value),
          ],
        ),
      ),
    if (facility.termsConditions.isNotEmpty)
      _TermsSection(lines: _splitLines(facility.termsConditions)),
  ];
}

bool _isPriceRow(MapEntry<String, String> row) =>
    row.key != 'Pricing' && row.value.trimLeft().startsWith('₱');

/// "₱1299.20 per sample" -> "₱1,299.20 per sample".
String _formatPeso(String value) =>
    value.replaceAllMapped(RegExp(r'₱\s*([\d,]+(?:\.\d+)?)'), (m) {
      final amount = double.tryParse(m.group(1)!.replaceAll(',', ''));
      if (amount == null) return m.group(0)!;
      final parts = amount.toStringAsFixed(2).split('.');
      final whole = parts[0].replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (_) => ',',
      );
      return '₱$whole.${parts[1]}';
    });

List<String> _splitLines(String text) => text
    .split(RegExp(r'\r?\n'))
    .map((line) => line.replaceFirst(RegExp(r'^\s*([-•*·]|\d+[.)])\s*'), '').trim())
    .where((line) => line.isNotEmpty)
    .toList();

/// Job Order first, since it is the first step.
List<String> _requirementLines(String text) {
  final lines = _splitLines(text);
  final jobOrder = lines
      .where((line) => line.toLowerCase().contains('job order'))
      .toList();
  return [...jobOrder, ...lines.where((line) => !jobOrder.contains(line))];
}

/// "08:00" -> "8:00 AM".
String _to12h(String value) {
  final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(value.trim());
  if (match == null) return value.trim();
  final hour = int.parse(match.group(1)!);
  final suffix = hour >= 12 ? 'PM' : 'AM';
  final h = hour % 12 == 0 ? 12 : hour % 12;
  return '$h:${match.group(2)} $suffix';
}

String _formatHours(String value) {
  final parts = value.split(RegExp(r'\s*[–-]\s*'));
  if (parts.length != 2) return value;
  return '${_to12h(parts[0])} – ${_to12h(parts[1])}';
}

class _ServiceChip extends StatelessWidget {
  const _ServiceChip(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: _serviceLightNavy,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: bookingNavy,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class _PriceTable extends StatelessWidget {
  const _PriceTable({required this.rows});
  final List<MapEntry<String, String>> rows;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: Border.all(color: _serviceBorder),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      children: [
        for (var i = 0; i < rows.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              border: i == 0
                  ? null
                  : const Border(top: BorderSide(color: _serviceBorder)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    rows[i].key,
                    style: const TextStyle(
                      color: _serviceInk,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: _PriceValue(_formatPeso(rows[i].value)),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Amount in bold navy, unit ("per sample") underneath.
class _PriceValue extends StatelessWidget {
  const _PriceValue(this.value);
  final String value;

  @override
  Widget build(BuildContext context) {
    final match = RegExp(r'^(₱[\d,]+(?:\.\d+)?)\s*(.*)$').firstMatch(value);
    final amount = match?.group(1) ?? value;
    final unit = (match?.group(2) ?? '').replaceFirst(RegExp(r'^per\s+'), '/ ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          amount,
          textAlign: TextAlign.right,
          style: const TextStyle(
            color: bookingNavy,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (unit.isNotEmpty)
          Text(
            unit,
            textAlign: TextAlign.right,
            style: const TextStyle(color: _serviceInk, fontSize: 12),
          ),
      ],
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks({required this.service, this.turnaround});
  final ServiceItem service;
  final String? turnaround;

  List<(String, String)> get _steps => switch (service.kind) {
    'laboratory' => [
      ('Fill Out the Job Order', 'Complete the Job Order Request form.'),
      ('Submit Your Sample', 'Bring a labeled, sealed sample to the office.'),
      ('Sample Check', 'The office checks the sample upon receiving.'),
      (
        'Analysis',
        turnaround ?? 'Turnaround depends on laboratory capacity.',
      ),
      ('Pay at the Cashier', 'Pay once the results are ready.'),
      (
        'Claim Your Certificate',
        'Present the Official Receipt to get the Certificate of Analysis.',
      ),
    ],
    'assessment' => [
      ('Confirm Eligibility', 'Ask the office for the next assessment schedule.'),
      ('Register', 'Fill out the Job Order / registration form.'),
      ('Pay at the Cashier', 'The fee is non-refundable once scheduled.'),
      (
        'Take the Assessment',
        'Come on your schedule. Materials are supplied by the center.',
      ),
      ('Get Your Result', 'Results follow TESDA assessment guidelines.'),
    ],
    'lease' => [
      ('Inquire', 'Ask the office about available spaces and rates.'),
      ('Apply', 'Submit the lease application and business permits.'),
      ('Review', 'The office reviews your application.'),
      ('Sign the Agreement', 'Sign the written lease or concession agreement.'),
      ('Pay Rent', 'Pay at the Cashier as stated in the agreement.'),
    ],
    _ => [
      ('Contact the Office', 'Confirm the requirements and schedule.'),
      ('Submit Requirements', 'Bring the documents the office asks for.'),
      ('Wait for Confirmation', 'The office confirms the arrangement.'),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final steps = _steps;
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == steps.length - 1 ? 0 : 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: bookingNavy,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        steps[i].$1,
                        style: const TextStyle(
                          color: bookingNavy,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        steps[i].$2,
                        style: const TextStyle(
                          color: _serviceInk,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Checklist extends StatelessWidget {
  const _Checklist({required this.items, required this.empty});
  final List<String> items;
  final String empty;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Text(empty, style: const TextStyle(color: _serviceInk));
    }
    return Column(
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 20,
                  height: 20,
                  margin: const EdgeInsets.only(top: 1),
                  decoration: const BoxDecoration(
                    color: _serviceTealBg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 14,
                    color: _serviceTeal,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item,
                    style: const TextStyle(color: _serviceInk, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Groups consecutive days with the same hours: "Mon – Fri · 8:00 AM – 5:00 PM".
class _Schedule extends StatelessWidget {
  const _Schedule({required this.rows});
  final List<MapEntry<String, String>> rows;

  static const _short = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  List<(String, String)> get _groups {
    final hours = {for (final row in rows) _weekdays.indexOf(row.key): row.value};
    final groups = <(String, String)>[];
    var start = 0;
    while (start < 7) {
      final value = hours[start];
      var end = start;
      while (end + 1 < 7 && hours[end + 1] == value) {
        end++;
      }
      final days = start == end
          ? _short[start]
          : '${_short[start]} – ${_short[end]}';
      groups.add((days, value == null ? 'Closed' : _formatHours(value)));
      start = end + 1;
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    decoration: BoxDecoration(
      color: _serviceLightNavy,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      children: [
        for (final group in _groups)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    group.$1,
                    style: const TextStyle(
                      color: bookingNavy,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  group.$2,
                  style: TextStyle(
                    color: _serviceInk,
                    fontWeight: group.$2 == 'Closed'
                        ? FontWeight.w400
                        : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: bookingNavy),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: const TextStyle(color: _serviceInk)),
        ),
      ],
    ),
  );
}

class _KeyValueRow extends StatelessWidget {
  const _KeyValueRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: const TextStyle(
              color: bookingNavy,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: Text(
            _formatPeso(value),
            textAlign: TextAlign.right,
            style: const TextStyle(color: _serviceInk),
          ),
        ),
      ],
    ),
  );
}

class _TermsSection extends StatefulWidget {
  const _TermsSection({required this.lines});
  final List<String> lines;

  @override
  State<_TermsSection> createState() => _TermsSectionState();
}

class _TermsSectionState extends State<_TermsSection> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Container(
      decoration: BoxDecoration(
        border: Border.all(color: _serviceBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  const Icon(
                    Icons.description_outlined,
                    size: 18,
                    color: bookingNavy,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Terms & Conditions',
                      style: TextStyle(
                        color: bookingNavy,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    _open ? 'Hide' : 'View',
                    style: const TextStyle(
                      color: bookingNavy,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Icon(
                    _open
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: bookingNavy,
                  ),
                ],
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final line in widget.lines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 7, right: 8),
                            child: CircleAvatar(
                              radius: 2.5,
                              backgroundColor: bookingNavy,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              line,
                              style: const TextStyle(
                                color: _serviceInk,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
