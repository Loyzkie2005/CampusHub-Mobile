import '../theme/refresh_indicator_colors.dart';
import 'package:flutter/material.dart';
import '../models/service_item.dart';
import '../routes/app_routes.dart';
import '../services/service_catalog.dart';
import '../widgets/facilities/booking_widgets.dart';
import 'service_details_screen.dart';
import '../widgets/facilities/resource_catalog_card.dart';
import '../widgets/home/home_preview_cards.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/services_screen_controllers.dart';

class ServicesPage extends StatefulWidget {
  const ServicesPage({
    super.key,
    this.catalog = const ServiceCatalog(),
    this.headerSlivers = const [],
    this.scrollController,
    this.refreshKey,
  });
  final ServiceCatalog catalog;
  final List<Widget> headerSlivers;
  final ScrollController? scrollController;
  final GlobalKey<RefreshIndicatorState>? refreshKey;
  @override
  State<ServicesPage> createState() => _ServicesPageState();
}

class _ServicesPageState extends State<ServicesPage> {
  late final ServicesPageController _screen = ServicesPageController(
    () => widget,
  );

  @override
  Widget build(BuildContext context) => GetBuilder<ServicesPageController>(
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
      final rows = await widget.catalog.fetchServices();
      if (mounted) _screen.change(() => _screen._services = rows);
    } catch (_) {
      if (mounted) {
        _screen.change(
          () => _screen._error =
              'Unable to load services. Check your connection and retry.',
        );
      }
    } finally {
      if (mounted) _screen.change(() => _screen._loading = false);
    }
  }

  Widget _buildView(BuildContext context) {
    return RefreshIndicator(
      key: widget.refreshKey,
      color: RefreshIndicatorColors.foreground,
      backgroundColor: RefreshIndicatorColors.background,
      notificationPredicate: (n) =>
          n.metrics.axis == Axis.vertical && n.depth == 0,
      onRefresh: _load,
      child: CustomScrollView(
        key: const PageStorageKey('mobile-services-list'),
        controller: widget.scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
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
                  // The dashboard shell supplies the navy header + search above this.
                  const Text(
                    'Available Services',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: bookingNavy,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_screen._loading)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                        child: CircularProgressIndicator(color: bookingNavy),
                      ),
                    )
                  else if (_screen._error != null) ...[
                    Text(
                      _screen._error!,
                      style: const TextStyle(color: bookingNavy),
                    ),
                    TextButton(onPressed: _load, child: const Text('Retry')),
                  ] else if (_screen._services.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Text(
                        'No services are currently available.',
                        style: TextStyle(color: bookingMuted),
                      ),
                    )
                  else
                    ResourceCardGrid(
                      children: [
                        for (final row in _screen._services)
                          ServicePreviewCard(
                            service: row,
                            catalog: widget.catalog,
                            onDetails: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                settings: RouteSettings(
                                  name: AppRoutes.serviceDetails,
                                  arguments: row.id,
                                ),
                                builder: (_) => ServiceDetailsScreen(
                                  service: row,
                                  catalog: widget.catalog,
                                ),
                              ),
                            ),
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
