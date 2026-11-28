import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../services/auth_service.dart';
import '../services/order_service.dart';
import '../controllers/theme_controller.dart';
import '../controllers/session_controller.dart';
import '../widgets/profile/profile_widgets.dart';
import '../widgets/navigation/drawer_page_scaffold.dart';
import 'components/account_recovery_dialog.dart';
import 'profile_setup_screen.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/profile_details_pages_controllers.dart';

class ProfileInformationPage extends StatelessWidget {
  const ProfileInformationPage({
    super.key,
    required this.title,
    required this.paragraphs,
  });
  final String title;
  final List<String> paragraphs;
  @override
  Widget build(BuildContext context) => ProfileDetailScaffold(
    title: title,
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        for (final text in paragraphs)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: SelectableText(text, style: ProfileStyle.text(14)),
          ),
      ],
    ),
  );
}

class PersonalInformationPage extends StatefulWidget {
  const PersonalInformationPage({super.key, required this.user});
  final AuthUser user;
  @override
  State<PersonalInformationPage> createState() =>
      _PersonalInformationPageState();
}

class _PersonalInformationPageState extends State<PersonalInformationPage> {
  late final PersonalInformationPageController _screen =
      PersonalInformationPageController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<PersonalInformationPageController>(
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

  Widget _buildView(BuildContext context) {
    final user = _screen._user;
    final fields = <String, String>{
      'Full Name': user.fullName,
      'Username': user.studentId,
      if (user.profileStudentId.isNotEmpty) 'Student ID': user.profileStudentId,
      if (user.institutionalId.isNotEmpty)
        'Institutional ID': user.institutionalId,
      'Account Type': profileAccountType(user),
      if (user.userType == 'student') 'Year / Section': user.yearSection,
      if (user.program.isNotEmpty || user.userType == 'student')
        'Program': user.program.isEmpty ? 'Unassigned' : user.program,
      if (user.program.isNotEmpty && user.major.isNotEmpty) 'Major': user.major,
      'Email Address': user.email,
      'Contact Number': user.contactNumber,
    };
    return ProfileDetailScaffold(
      title: 'Personal Information',
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          for (final field in fields.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    field.key,
                    style: ProfileStyle.text(12, color: ProfileStyle.secondary),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    field.value.isEmpty ? 'Not provided' : field.value,
                    style: ProfileStyle.text(14, weight: 600),
                  ),
                ],
              ),
            ),
          Text(
            'Name and email are managed through your account. Profile editing updates your institutional information and contact number.',
            style: ProfileStyle.text(12, color: ProfileStyle.secondary),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () async {
              final saved = await Navigator.of(context).push<AuthUser>(
                MaterialPageRoute(
                  builder: (_) => ProfileTheme(
                    child: ProfileSetupScreen(editingUser: user),
                  ),
                ),
              );
              if (saved != null && mounted) {
                _screen.change(() => _screen._user = saved);
              }
            },
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Edit Profile'),
          ),
        ],
      ),
    );
  }
}

class AccountSecurityPage extends StatefulWidget {
  const AccountSecurityPage({
    super.key,
    required this.user,
    this.embedded = false,
  });
  final AuthUser user;
  final bool embedded;
  @override
  State<AccountSecurityPage> createState() => _AccountSecurityPageState();
}

class _AccountSecurityPageState extends State<AccountSecurityPage> {
  late final AccountSecurityPageController _screen =
      AccountSecurityPageController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<AccountSecurityPageController>(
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

  Future<void> _recover() async {
    await showDialog<bool>(
      context: context,
      builder: (_) => ProfileTheme(
        child: AccountRecoveryDialog(initialEmail: _screen._user.email),
      ),
    );
    final saved = await SessionController.instance.loadUser();
    if (mounted && saved != null) _screen.change(() => _screen._user = saved);
  }

  Widget _buildView(BuildContext context) => ProfileDetailScaffold(
    title: 'Account & Security',
    embedded: widget.embedded,
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(_screen._user.email, style: ProfileStyle.text(14, weight: 600)),
        ProfileSection(
          title: 'SECURITY',
          children: [
            ProfileNavRow(
              icon: Icons.lock_outline_rounded,
              title: 'Reset Password',
              subtitle: 'Verify your email before creating a new password',
              onTap: () => _recover(),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          'If CampusHub says your login has expired, log out and sign in again.',
          style: ProfileStyle.text(13, color: ProfileStyle.secondary),
        ),
      ],
    ),
  );
}

class ProfileOrdersPage extends StatefulWidget {
  const ProfileOrdersPage({
    super.key,
    this.fromDrawer = false,
    this.user,
    this.onProfile,
    this.onSearch,
    this.onNotifications,
    this.drawer,
  });
  final bool fromDrawer;
  final AuthUser? user;
  final VoidCallback? onProfile, onSearch, onNotifications;
  final Widget? drawer;
  @override
  State<ProfileOrdersPage> createState() => _ProfileOrdersPageState();
}

class _ProfileOrdersPageState extends State<ProfileOrdersPage> {
  final _screen = ProfileOrdersPageController();

  @override
  void dispose() {
    _screen.onDelete();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GetBuilder<ProfileOrdersPageController>(
    init: _screen,
    global: false,
    autoRemove: false,
    builder: (_) => _buildView(context),
  );

  Widget _buildView(BuildContext context) {
    final fromDrawer = widget.fromDrawer && widget.user != null;
    final content = ProfileDetailScaffold(
      embedded: fromDrawer,
      title: fromDrawer ? 'My Purchases' : 'My Orders',
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _screen._orders,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('Unable to load saved orders.'));
          }
          final orders = snapshot.data ?? [];
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Saved order history on this device',
                style: ProfileStyle.text(12, color: ProfileStyle.secondary),
              ),
              const SizedBox(height: 16),
              if (orders.isEmpty) const Text('No orders yet.'),
              for (final order in orders)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Material(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: ProfileStyle.border),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${order['product_name'] ?? 'Product'}',
                            style: ProfileStyle.text(14, weight: 600),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${_orderOption(order)} · Qty ${order['quantity'] ?? 1}',
                            style: ProfileStyle.text(
                              12,
                              color: ProfileStyle.secondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '₱${(double.tryParse('${order['total_price']}') ?? 0).toStringAsFixed(2)}',
                                style: ProfileStyle.text(14, weight: 700),
                              ),
                              if (order['fulfillment_method'] != null &&
                                  '${order['fulfillment_method']}'.isNotEmpty)
                                Text(
                                  '${order['fulfillment_method']}' ==
                                          'seller_delivery'
                                      ? 'Seller Delivery'
                                      : 'Customer Pickup',
                                  style: ProfileStyle.text(
                                    12,
                                    color: ProfileStyle.secondary,
                                    weight: 500,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
    if (!fromDrawer) return content;
    return DrawerPageScaffold(
      title: 'My Purchases',
      user: widget.user!,
      onProfile: widget.onProfile,
      onSearch: widget.onSearch,
      onNotifications: widget.onNotifications,
      drawer: widget.drawer,
      body: content,
    );
  }
}

String _orderOption(Map<String, dynamic> order) {
  final option = (order['option'] as String?)?.trim().replaceAll(
    RegExp(r'\+\x50(?=\d)'),
    '+\u20b1',
  );
  if (option != null && option.isNotEmpty) return option;
  final customization = order['customization'];
  if (customization is Map) {
    final summary = (customization['summary'] as String?)?.trim().replaceAll(
      RegExp(r'\+\x50(?=\d)'),
      '+\u20b1',
    );
    if (summary != null && summary.isNotEmpty) return summary;
    final selections = customization['selections'];
    if (selections is List && selections.isNotEmpty) {
      return selections
          .whereType<Map>()
          .map((item) => '${item['option'] ?? ''}')
          .where((value) => value.isNotEmpty)
          .join(', ');
    }
  }
  return 'Order';
}

class ProfileAppSettingsPage extends StatelessWidget {
  const ProfileAppSettingsPage({super.key});
  @override
  Widget build(BuildContext context) => ProfileDetailScaffold(
    title: 'App Settings',
    child: GetBuilder<ThemeController>(
      init: ThemeController.instance,
      global: false,
      autoRemove: false,
      builder: (controller) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Light theme',
              style: ProfileStyle.text(14, weight: 600),
            ),
            subtitle: Text(
              'Use the existing app theme preference',
              style: ProfileStyle.text(12, color: ProfileStyle.secondary),
            ),
            value: ThemeController.instance.isLightMode,
            onChanged: ThemeController.instance.setLightMode,
          ),
        ],
      ),
    ),
  );
}

class ProfileFaqPage extends StatelessWidget {
  const ProfileFaqPage({super.key, this.title = 'Frequently Asked Questions'});

  final String title;

  static const _ink = Color(0xFF17172A);
  static const _navy = Color(0xFF1A1851);
  static const _paleGold = Color(0xFFFEF3D6);
  static const _goldInk = Color(0xFF4A3300);

  static const _faq = <String, String>{
    'How do I apply to sell?':
        'Open the menu and tap Apply to Sell, then complete the application. Seller tools appear after the CampusHub admin approves it.',
    'How do I pay for orders?':
        'All marketplace orders are paid in cash. You pay the seller when you pick up the item or at the campus meet-up spot. There is no online payment.',
    'Pickup or campus meet-up — what\'s the difference?':
        'Pickup means you go to the seller\'s pickup spot. Campus meet-up means you choose a spot on campus and the seller confirms the time.',
    'Why is my product not in the marketplace yet?':
        'New products are reviewed by the CampusHub admin first. You\'ll get a notification once it\'s approved and visible to buyers.',
    'Where are facility bookings?':
        'Open Facilities in the bottom navigation to browse facilities and booking options.',
    'How do I request a service?':
        'Open Services and select a service to read its requirements and contact-office guidance.',
    'Why was I logged out?':
        'For security, your session expires after a while. Sign in again when the app asks you to.',
  };

  @override
  Widget build(BuildContext context) => ProfileDetailScaffold(
    title: title,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final entry in _faq.entries)
          ExpansionTile(
            iconColor: _navy,
            collapsedIconColor: _navy,
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text(entry.key, style: ProfileStyle.text(14, weight: 600)),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.value,
                style: ProfileStyle.text(13, color: _ink),
              ),
            ],
          ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _paleGold,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(LucideIcons.lifeBuoy, size: 18, color: _goldInk),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Still need help?',
                      style: ProfileStyle.text(14, weight: 600, color: _goldInk),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Contact the USTP Oroquieta campus office responsible for your concern.',
                      style: ProfileStyle.text(12.5, color: _goldInk),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class ProfileProblemPage extends StatefulWidget {
  const ProfileProblemPage({super.key});
  @override
  State<ProfileProblemPage> createState() => _ProfileProblemPageState();
}

class _ProfileProblemPageState extends State<ProfileProblemPage> {
  final _screen = ProfileProblemPageController();
  final _description = TextEditingController();
  final _form = GlobalKey<FormState>();
  @override
  void dispose() {
    _screen.onDelete();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      GetBuilder<ProfileProblemPageController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );

  Widget _buildView(BuildContext context) => ProfileDetailScaffold(
    title: 'Report a Problem',
    child: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Prepare a report to share with your campus support office. No report is sent from this screen.',
            style: ProfileStyle.text(13, color: ProfileStyle.secondary),
          ),
          const SizedBox(height: 24),
          DropdownButtonFormField<String>(
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Problem Category',
              hintText: 'Select a category',
            ),
            items: ['Account', 'Marketplace', 'Facilities', 'Services', 'Other']
                .map(
                  (label) => DropdownMenuItem(value: label, child: Text(label)),
                )
                .toList(),
            onChanged: (value) =>
                _screen.change(() => _screen._category = value),
            validator: (value) => value == null ? 'Select a category.' : null,
          ),
          const SizedBox(height: 20),
          TextFormField(
            controller: _description,
            minLines: 5,
            maxLines: 10,
            maxLength: 2000,
            decoration: const InputDecoration(
              labelText: 'Description',
              hintText: 'Describe what happened. Do not include your password.',
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Describe the problem.'
                : null,
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () async {
              if (!_form.currentState!.validate()) return;
              await Clipboard.setData(
                ClipboardData(
                  text:
                      'CampusHub problem report\nCategory: ${_screen._category}\n${_description.text.trim()}',
                ),
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Report copied. Share it through your official campus support channel.',
                    ),
                  ),
                );
              }
            },
            icon: const Icon(Icons.copy_outlined, size: 18),
            label: const Text('Copy Report'),
          ),
        ],
      ),
    ),
  );
}

class ProfileAboutPage extends StatelessWidget {
  const ProfileAboutPage({super.key});
  @override
  Widget build(BuildContext context) => ProfileDetailScaffold(
    title: 'About CampusHub',
    child: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: Image.asset(
            'assets/img/logo.png',
            width: 80,
            height: 80,
            semanticLabel: 'CampusHub logo',
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'CampusHub',
          textAlign: TextAlign.center,
          style: ProfileStyle.text(22, weight: 700),
        ),
        const SizedBox(height: 16),
        Text(
          'A Campus Marketplace & Facilities Booking System with Real-Time Availability Monitoring and Analytics Dashboard',
          textAlign: TextAlign.center,
          style: ProfileStyle.text(14),
        ),
        const SizedBox(height: 20),
        Text(
          'University of Science and Technology of Southern Philippines – Oroquieta Campus',
          textAlign: TextAlign.center,
          style: ProfileStyle.text(13, color: ProfileStyle.secondary),
        ),
      ],
    ),
  );
}
