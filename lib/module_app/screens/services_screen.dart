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
  const ServicesPage({super.key, this.catalog = const ServiceCatalog()});
  final ServiceCatalog catalog;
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
      color: RefreshIndicatorColors.foreground,
      backgroundColor: RefreshIndicatorColors.background,
      onRefresh: _load,
      child: ListView(
        key: const PageStorageKey('mobile-services-list'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          18,
          16,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          const Text(
            'Services',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: bookingNavy,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Available Services',
            style: TextStyle(fontWeight: FontWeight.w700, color: bookingNavy),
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
            Text(_screen._error!, style: const TextStyle(color: bookingNavy)),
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
    );
  }
}
