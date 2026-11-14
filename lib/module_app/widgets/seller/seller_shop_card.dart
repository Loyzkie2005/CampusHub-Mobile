import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../../services/auth_service.dart';
import '../../services/seller_application_service.dart';
import '../../theme/app_typography.dart';
import '../home/home_preview_cards.dart';

/// Formats a numeric or pre-formatted peso amount for seller views.
String formatSellerMoney(dynamic amount) {
  if ('$amount'.startsWith('₱')) return '$amount';
  final number = double.tryParse('$amount');
  if (number == null) return 'Not recorded';
  final parts = number.toStringAsFixed(2).split('.');
  final whole = parts[0].replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
    (Match m) => '${m[1]},',
  );
  return '₱$whole.${parts[1]}';
}

/// Compact seller entry card shown at the top of Home for approved sellers.
class SellerShopCard extends StatefulWidget {
  const SellerShopCard({
    super.key,
    required this.user,
    required this.service,
    required this.refreshRevision,
    required this.onOpen,
  });

  final AuthUser user;
  final SellerApplicationService service;
  final int refreshRevision;
  final VoidCallback onOpen;

  @override
  State<SellerShopCard> createState() => _SellerShopCardState();
}

class _SellerShopCardState extends State<SellerShopCard>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static const _tileBackground = Color(0xFFFEF3D6);
  static const _tileIconColor = Color(0xFF6B4A00);
  static const _borderColor = Color(0xFFE2E8F0);

  int _request = 0;
  bool _loading = true;
  bool _error = false;
  int _pendingOrders = 0;
  String _revenue = '0.00';
  String _label = 'Last 30 days';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant SellerShopCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.user.id != oldWidget.user.id ||
        widget.refreshRevision != oldWidget.refreshRevision) {
      _load();
    }
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      // GET only; never retry mutations automatically.
      final data = await widget.service.workspace(period: '30');
      if (!mounted || request != _request) return;
      final overview = data['overview'];
      final analytics = data['analytics'];
      final pending = overview is Map ? overview['pending_orders'] : null;
      final label = analytics is Map ? analytics['label'] : null;
      final revenue = analytics is Map ? analytics['revenue'] : null;
      final parsedRevenue = revenue == null
          ? null
          : num.tryParse(
              '$revenue'.replaceAll('₱', '').replaceAll(',', '').trim(),
            );
      if (pending is! int ||
          pending < 0 ||
          label is! String ||
          label.trim().isEmpty ||
          parsedRevenue == null ||
          !parsedRevenue.isFinite ||
          parsedRevenue < 0) {
        throw const SellerApplicationException(
          'Unable to read seller summary.',
        );
      }
      setState(() {
        _loading = false;
        _error = false;
        _pendingOrders = pending;
        _revenue = '$revenue';
        _label = label.trim();
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _error = true;
        _pendingOrders = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final title = _pendingOrders > 0
        ? 'Your shop · $_pendingOrders order${_pendingOrders == 1 ? '' : 's'} to prepare'
        : 'Your shop · No orders waiting';
    final subtitle = _loading
        ? 'Loading your shop…'
        : _error
        ? 'Open your seller dashboard'
        : '${formatSellerMoney(_revenue)} sales · ${_label.toLowerCase()}';

    return Semantics(
      button: true,
      label: '$title. Open seller dashboard',
      excludeSemantics: true,
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: _borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onOpen,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: _tileBackground,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Iconsax.shop_copy,
                      size: 18,
                      color: _tileIconColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: InterTypography.sized(
                            13,
                            weight: 600,
                            color: HomeAppColors.navy,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: InterTypography.sized(
                            12,
                            weight: 400,
                            color: HomeAppColors.navy,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Open \u2192',
                    style: InterTypography.sized(
                      12,
                      weight: 500,
                      color: HomeAppColors.navy,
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
}
