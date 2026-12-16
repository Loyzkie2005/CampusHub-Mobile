import '../theme/refresh_indicator_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;

import '../models/facility_item.dart';
import '../services/facility_service.dart';
import '../widgets/facilities/resource_catalog_card.dart';
import '../widgets/home/home_preview_cards.dart';
import 'facility_details_screen.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/facility_screen_controllers.dart';

class FacilitiesPage extends StatefulWidget {
  const FacilitiesPage({
    super.key,
    this.loadFacilities = FacilityService.fetchFacilities,
    this.headerSlivers = const [],
    this.scrollController,
    this.refreshKey,
  });

  final Future<FacilityServiceResult> Function() loadFacilities;
  final List<Widget> headerSlivers;
  final ScrollController? scrollController;
  final GlobalKey<RefreshIndicatorState>? refreshKey;

  @override
  State<FacilitiesPage> createState() => _FacilitiesPageState();
}

class _FacilitiesPageState extends State<FacilitiesPage> {
  late final FacilitiesPageController _screen = FacilitiesPageController(
    () => widget,
  );

  @override
  Widget build(BuildContext context) => GetBuilder<FacilitiesPageController>(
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
    _fetchFacilities();
  }

  Future<void> _fetchFacilities() async {
    _screen.change(() {
      _screen._isLoading = true;
      _screen._errorMessage = null;
    });

    final result = await widget.loadFacilities();
    if (!mounted) return;

    if (result.success) {
      _screen.change(() {
        _screen._facilities = result.facilities
            .map(FacilityItem.fromJson)
            .toList();
        _screen._isLoading = false;
      });
      return;
    }

    _screen.change(() {
      _screen._errorMessage =
          result.message ?? 'Cannot reach CampusHub server.';
      _screen._isLoading = false;
    });
  }

  void _openFacilityDetails(FacilityItem facility) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FacilityDetailsScreen(
          facility: facility,
          loadFacilities: widget.loadFacilities,
        ),
      ),
    );
  }

  Widget _buildView(BuildContext context) {
    return RefreshIndicator(
      key: widget.refreshKey,
      color: RefreshIndicatorColors.foreground,
      backgroundColor: RefreshIndicatorColors.background,
      notificationPredicate: (n) =>
          n.metrics.axis == Axis.vertical && n.depth == 0,
      onRefresh: _fetchFacilities,
      child: CustomScrollView(
        key: const PageStorageKey('mobile-facilities-list'),
        controller: widget.scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        scrollCacheExtent: const ScrollCacheExtent.pixels(700),
        slivers: [
          ...widget.headerSlivers,
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              16,
              18,
              16,
              116 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Facilities',
                    style: TextStyle(
                      color: Color(0xFF1A1851),
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_screen._isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_screen._errorMessage != null)
                    _FacilityEmptyState(
                      icon: Icons.cloud_off_outlined,
                      title: 'Unable to load facilities',
                      message: _screen._errorMessage!,
                      actionLabel: 'Retry',
                      onAction: _fetchFacilities,
                    )
                  else if (_screen._facilities.isEmpty)
                    _FacilityEmptyState(
                      icon: Icons.assignment_outlined,
                      title: 'No facilities yet',
                      message: 'Newly added facilities will appear here.',
                      actionLabel: 'Refresh',
                      onAction: _fetchFacilities,
                    )
                  else
                    ResourceCardGrid(
                      children: [
                        for (final facility in _screen._facilities)
                          FacilityPreviewCard(
                            facility: facility,
                            onDetails: () => _openFacilityDetails(facility),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FacilityEmptyState extends StatelessWidget {
  const _FacilityEmptyState({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE9EEF7)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 36, color: ResourceCatalogCard.navy),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              color: ResourceCatalogCard.navy,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF6B7280),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: onAction,
            style: OutlinedButton.styleFrom(
              foregroundColor: ResourceCatalogCard.navy,
              side: const BorderSide(color: Color(0xFFE5E9F1)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              actionLabel,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
