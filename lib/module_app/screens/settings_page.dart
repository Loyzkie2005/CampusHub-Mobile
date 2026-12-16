import 'package:flutter/material.dart';

import '../controllers/session_controller.dart';
import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../services/seller_application_service.dart';
import '../widgets/profile/profile_widgets.dart';
import 'profile_details_pages.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    this.user,
    this.sellerApproved,
    this.sellerDeliveryEnabled,
    this.onSellerDeliveryChanged,
  });

  final AuthUser? user;
  final bool? sellerApproved;
  final bool? sellerDeliveryEnabled;
  final ValueChanged<bool>? onSellerDeliveryChanged;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late bool _sellerApproved = widget.sellerApproved ?? false;
  late bool _deliveryEnabled = widget.sellerDeliveryEnabled ?? false;
  bool _savingDelivery = false;
  bool _surrendering = false;

  @override
  void initState() {
    super.initState();
    if (widget.sellerApproved == null && widget.user != null) {
      _checkSellerStatus();
    }
  }

  Future<void> _checkSellerStatus() async {
    try {
      final status = await const SellerApplicationService().status();
      if (!mounted) return;
      if (status['is_approved_seller'] == true) {
        setState(() {
          _sellerApproved = true;
          if (status['seller_delivery_enabled'] is bool) {
            _deliveryEnabled = status['seller_delivery_enabled'] as bool;
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _setDelivery(bool enabled) async {
    if (_savingDelivery) return;
    setState(() => _savingDelivery = true);
    try {
      final saved = await const SellerApplicationService().setSellerDelivery(
        enabled,
      );
      if (!mounted) return;
      setState(() => _deliveryEnabled = saved);
      widget.onSellerDeliveryChanged?.call(saved);
    } catch (failure) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            failure is SellerApplicationException
                ? failure.message
                : 'Unable to confirm delivery settings. Refresh and retry.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _savingDelivery = false);
    }
  }

  Future<void> _confirmSurrender() async {
    if (_surrendering) return;
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => ProfileTheme(
        child: AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Stop Selling?',
            style: ProfileStyle.text(18, weight: 700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Surrendering seller access will archive your active product listings and close your Seller Workspace. You can apply again later if you choose to sell again.',
                style: ProfileStyle.text(13, color: ProfileStyle.secondary),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: reasonController,
                maxLines: 2,
                maxLength: 300,
                decoration: const InputDecoration(
                  labelText: 'Reason (optional)',
                  hintText: 'e.g., Busy with academics, graduating',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              child: const Text('Surrender Access'),
            ),
          ],
        ),
      ),
    );
    final reason = reasonController.text.trim();
    reasonController.dispose();
    if (confirmed != true || !mounted) return;
    setState(() => _surrendering = true);
    try {
      final result = await const SellerApplicationService()
          .surrenderSellerAccess(reason: reason);
      if (!mounted) return;
      setState(() => _sellerApproved = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result['message'] is String
                ? result['message'] as String
                : 'Seller access surrendered.',
          ),
        ),
      );
      Navigator.of(
        context,
      ).pushNamedAndRemoveUntil(AppRoutes.dashboard, (_) => false);
    } catch (failure) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            failure is SellerApplicationException
                ? failure.message
                : 'Unable to surrender seller access. Please retry.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _surrendering = false);
    }
  }

  void _open(BuildContext context, Widget page) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => page));

  Future<void> _openAccountSecurity(BuildContext context) async {
    final resolvedUser =
        widget.user ?? await SessionController.instance.loadUser();
    if (!context.mounted) return;
    if (resolvedUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to view Account & Security.')),
      );
      return;
    }
    _open(context, AccountSecurityPage(user: resolvedUser));
  }

  @override
  Widget build(BuildContext context) {
    final rows = [
      ProfileNavRow(
        icon: Icons.lock_outline_rounded,
        title: 'Account & Security',
        onTap: () => _openAccountSecurity(context),
      ),
      ProfileNavRow(
        icon: Icons.settings_outlined,
        title: 'App Settings',
        onTap: () => _open(context, const ProfileAppSettingsPage()),
      ),
      ProfileNavRow(
        icon: Icons.help_outline_rounded,
        title: 'Help & FAQ',
        onTap: () => _open(context, const ProfileFaqPage()),
      ),
      ProfileNavRow(
        icon: Icons.report_problem_outlined,
        title: 'Report a Problem',
        onTap: () => _open(context, const ProfileProblemPage()),
      ),
      ProfileNavRow(
        icon: Icons.info_outline_rounded,
        title: 'About CampusHub',
        onTap: () => _open(context, const ProfileAboutPage()),
      ),
    ];

    return ProfileDetailScaffold(
      title: 'Settings',
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Material(
            color: Colors.white,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: ProfileStyle.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      indent: 52,
                      color: ProfileStyle.border,
                    ),
                  rows[i],
                ],
              ],
            ),
          ),
          if (_sellerApproved) ...[
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                'Shop',
                style: ProfileStyle.text(
                  12,
                  weight: 600,
                  color: ProfileStyle.navy,
                ),
              ),
            ),
            Material(
              color: Colors.white,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: ProfileStyle.border),
              ),
              child: Column(
                children: [
                  SwitchListTile.adaptive(
                    key: const ValueKey('seller-enable-delivery'),
                    title: Text(
                      'Seller Delivery (Campus Meet-up)',
                      style: ProfileStyle.text(
                        14,
                        weight: 600,
                        color: ProfileStyle.navy,
                      ),
                    ),
                    subtitle: Text(
                      _savingDelivery
                          ? 'Saving…'
                          : 'Bring orders to buyers at an agreed campus spot. Buyers pay cash on hand-over.',
                      style: ProfileStyle.text(12, color: ProfileStyle.secondary),
                    ),
                    value: _deliveryEnabled,
                    onChanged: _savingDelivery ? null : _setDelivery,
                  ),
                  const Divider(
                    height: 1,
                    indent: 16,
                    color: ProfileStyle.border,
                  ),
                  ListTile(
                    key: const ValueKey('seller-surrender-access'),
                    minTileHeight: 60,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    leading: const Icon(
                      Icons.store_mall_directory_outlined,
                      size: 22,
                      color: Color(0xFFDC2626),
                    ),
                    title: Text(
                      _surrendering
                          ? 'Surrendering seller access…'
                          : 'Stop Selling',
                      style: ProfileStyle.text(
                        14,
                        weight: 600,
                        color: const Color(0xFFDC2626),
                      ),
                    ),
                    subtitle: Text(
                      'Surrender seller access and archive active listings',
                      style: ProfileStyle.text(12, color: ProfileStyle.secondary),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: Color(0xFFDC2626),
                      size: 20,
                    ),
                    enabled: !_surrendering,
                    onTap: _confirmSurrender,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
