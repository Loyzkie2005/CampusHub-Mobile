import '../theme/refresh_indicator_colors.dart';
import '../widgets/navigation/campushub_header.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../services/seller_application_service.dart';
import '../widgets/home/home_preview_cards.dart';
import '../widgets/navigation/seller_drawer.dart';
import '../widgets/navigation/drawer_route.dart';
import '../widgets/profile/profile_widgets.dart';
import 'products_screen.dart';
import 'messages_screen.dart';
import 'profile_page.dart';
import '../widgets/navigation/drawer_page_scaffold.dart';
import 'profile_details_pages.dart';
import 'settings_page.dart';
import 'help_support_page.dart';
import 'facilities/facility_booking_history_screen.dart';
import 'seller_workspace_content.dart';
import 'seller_bundle_form.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/seller_dashboard_page_controllers.dart';

class SellerDashboardPage extends StatefulWidget {
  const SellerDashboardPage({
    super.key,
    required this.user,
    this.service = const SellerApplicationService(),
    this.onBackToCampusHub,
    this.onMessages,
    this.onProfile,
    this.onNotifications,
    this.onSearch,
    this.homeSection = false,
    this.initialDestination = SellerDestination.overview,
    this.onOpenDestination,
    this.refreshRevision = 0,
    this.afterSalesTrend,
    this.afterInventoryAlerts,
    this.initialRecommendationSource = 'live',
    this.onRecommendationSourceChanged,
  });
  final AuthUser user;
  final SellerApplicationService service;
  final VoidCallback? onBackToCampusHub,
      onMessages,
      onNotifications,
      onProfile,
      onSearch;
  final bool homeSection;
  final SellerDestination initialDestination;
  final ValueChanged<SellerDestination>? onOpenDestination;
  final int refreshRevision;
  final Widget? afterSalesTrend;
  final Widget? afterInventoryAlerts;
  final String initialRecommendationSource;
  final ValueChanged<String>? onRecommendationSourceChanged;
  @override
  State<SellerDashboardPage> createState() => _SellerDashboardPageState();
}

class _SellerDashboardPageState extends State<SellerDashboardPage>
    with AutomaticKeepAliveClientMixin {
  late final SellerDashboardPageController _screen =
      SellerDashboardPageController(() => widget);

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return GetBuilder<SellerDashboardPageController>(
      init: _screen,
      global: false,
      autoRemove: false,
      builder: (_) => _buildView(context),
    );
  }

  @override
  void dispose() {
    _screen.onDelete();
    super.dispose();
  }

  // Home's lazy ListView must not reload seller data when scrolling past it.
  @override
  bool get wantKeepAlive => widget.homeSection;

  final _scaffold = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _screen._selected = widget.initialDestination;
    _load();
  }

  @override
  void didUpdateWidget(covariant SellerDashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.user != oldWidget.user) _screen._profileUser = null;
    final sourceChanged =
        widget.initialRecommendationSource !=
        oldWidget.initialRecommendationSource;
    if (widget.user.id != oldWidget.user.id ||
        (widget.homeSection &&
            (widget.refreshRevision != oldWidget.refreshRevision ||
                sourceChanged))) {
      _load();
    }
  }

  Future<void> _load() async {
    final request = ++_screen._request;
    ++_screen._recommendationRequest;
    ++_screen
        ._salesRequest; // A full refresh supersedes any pending sales-only request.
    _screen.change(() {
      _screen._loading = true;
      _screen._error = null;
      _screen._salesLoading = false;
      _screen._salesError = null;
      _screen._recommendationsLoading = false;
    });
    try {
      final status = await widget.service.status();
      if (!mounted || request != _screen._request) return;
      if (status['is_approved_seller'] != true) {
        _screen.change(() {
          _screen._approved = false;
          _screen._data = {};
        });
        throw const SellerApplicationException(
          'Approved active seller access is required.',
        );
      }
      _screen.change(() => _screen._approved = true);
      final data = await widget.service.workspace(
        period: _screen._period,
        ordersPage: _screen._ordersPage,
      );
      _readAnalytics(data['analytics'], _screen._period);
      final overview = data['overview'];
      bool validCount(Object? value) => value is int && value >= 0;
      if (data['products'] is! List ||
          data['inventory'] is! List ||
          data['orders'] is! List ||
          !validCount(data['order_count']) ||
          overview is! Map ||
          !validCount(overview['completed_orders']) ||
          !validCount(overview['pending_orders']) ||
          data['recommendations'] is! Map ||
          data['saved_suggestions'] is! List) {
        throw const SellerApplicationException(
          'The seller workspace returned an unreadable response. Retry.',
        );
      }
      if (mounted && request == _screen._request) {
        _screen.change(() {
          _screen._sectionLoading.clear();
          _screen._data = {
            ...data,
            'recommendation_sections': {'live': data['recommendations']},
          };
        });
        unawaited(_refreshRecommendations('admin'));
      }
    } catch (error) {
      if (error is SellerApplicationException &&
          [401, 403].contains(error.statusCode) &&
          request == _screen._request &&
          mounted) {
        _screen.change(() {
          _screen._approved = false;
          _screen._data = {};
        });
      }
      if (mounted && request == _screen._request) {
        _screen.change(
          () => _screen._error = error is SellerApplicationException
              ? error.message
              : 'Unable to load your seller workspace. Check your connection and retry.',
        );
      }
    } finally {
      if (mounted && request == _screen._request) {
        _screen.change(() => _screen._loading = false);
      }
    }
  }

  void _changePeriod(String value) {
    final periods =
        widget.homeSection || _screen._selected == SellerDestination.overview
        ? {'day', '7', '30', '90', 'month'}
        : {'day', '7', 'month'};
    if (!periods.contains(value) ||
        (value == _screen._period && _screen._salesError == null)) {
      return;
    }
    _refreshSales(value);
  }

  Map<String, dynamic> _readAnalytics(Object? value, String period) {
    final revenue = value is Map ? num.tryParse('${value['revenue']}') : null;
    if (value is! Map ||
        value['period'] != period ||
        value['label'] is! String ||
        (value['label'] as String).trim().isEmpty ||
        revenue == null ||
        !revenue.isFinite ||
        revenue < 0 ||
        value['completed_orders'] is! int ||
        (value['completed_orders'] as int) < 0) {
      throw const SellerApplicationException(
        'The seller workspace returned an unreadable response. Retry.',
      );
    }
    return Map<String, dynamic>.from(value);
  }

  Future<void> _refreshSales(String period) async {
    if (_screen._loading || !_screen._approved || _screen._data.isEmpty) return;
    final request = ++_screen._salesRequest;
    final fullRequest = _screen._request;
    final userId = widget.user.id;
    _screen.change(() {
      _screen._period = period;
      _screen._salesLoading = true;
      _screen._salesError = null;
    });
    bool current() =>
        mounted &&
        request == _screen._salesRequest &&
        fullRequest == _screen._request &&
        widget.user.id == userId;
    try {
      // This endpoint already authenticates and enforces active seller access.
      final response = await widget.service.workspace(
        period: period,
        ordersPage: _screen._ordersPage,
      );
      if (!current()) return;
      final analytics = _readAnalytics(response['analytics'], period);
      _screen.change(
        () => _screen._data = {..._screen._data, 'analytics': analytics},
      );
    } catch (error) {
      if (!mounted || widget.user.id != userId) return;
      if (error is SellerApplicationException &&
          [401, 403].contains(error.statusCode)) {
        // Even a late authorization denial must not leave seller data visible.
        ++_screen._request;
        ++_screen._salesRequest;
        _screen.change(() {
          _screen._approved = false;
          _screen._data = {};
          _screen._loading = false;
          _screen._salesLoading = false;
          _screen._salesError = null;
          _screen._error = error.message;
        });
      } else if (current()) {
        _screen.change(
          () => _screen._salesError = error is SellerApplicationException
              ? error.message
              : 'Unable to refresh sales. Check your connection and retry.',
        );
      }
    } finally {
      if (current()) _screen.change(() => _screen._salesLoading = false);
    }
  }

  void _backHome() {
    if (widget.onBackToCampusHub != null) {
      widget.onBackToCampusHub!();
      return;
    }
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.dashboard, (_) => false);
  }

  void _openProfile({bool accountSecurity = false}) {
    if (_scaffold.currentState?.isDrawerOpen == true) Navigator.pop(context);
    if (!accountSecurity && widget.onProfile != null) {
      widget.onProfile!();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ProfileScaffold(
          child: ProfilePage(
            initialSection: accountSecurity ? 'account-security' : null,
            onUserChanged: (user) {
              if (mounted && user.id == widget.user.id) {
                _screen.change(() => _screen._profileUser = user);
              }
            },
          ),
        ),
      ),
    );
  }

  Widget _peerDrawer(SellerDestination selected) {
    final resolvedUser = _screen._profileUser ?? widget.user;
    final service = widget.service;
    final onBack = widget.onBackToCampusHub;
    final onProfile = widget.onProfile;
    final onMessages = widget.onMessages;
    final onNotifications = widget.onNotifications;
    final onSearch = widget.onSearch;
    final initialRecommendationSource = widget.initialRecommendationSource;
    final onRecommendationSourceChanged = widget.onRecommendationSourceChanged;
    return Builder(
      builder: (drawerContext) => CampusHubDrawer(
        user: resolvedUser,
        sellerApproved: true,
        selected: selected,
        onSelected: (destination) {
          final navigator = Navigator.of(drawerContext);
          navigator.pop();
          if (destination == selected) return;
          if (destination == SellerDestination.home) {
            if (onBack != null) {
              onBack();
            } else {
              navigator.pushNamedAndRemoveUntil(
                AppRoutes.dashboard,
                (_) => false,
              );
            }
            return;
          }
          if (destination == SellerDestination.profile) {
            if (onProfile != null) {
              navigator.popUntil((route) => route.isFirst);
              onProfile();
            } else {
              navigator.push(
                MaterialPageRoute<void>(
                  builder: (_) => const ProfileScaffold(child: ProfilePage()),
                ),
              );
            }
            return;
          }
          if (destination == SellerDestination.settings) {
            navigator.push(
              drawerRoute<void>(
                SettingsPage(user: resolvedUser, sellerApproved: true),
              ),
            );
            return;
          }
          if (destination == SellerDestination.help) {
            navigator.push(drawerRoute<void>(const HelpSupportPage()));
            return;
          }
          if (destination == SellerDestination.purchases) {
            navigator.pushReplacement(
              drawerRoute<void>(
                _buildPurchasesPage(
                  resolvedUser,
                  onBack,
                  onProfile,
                  onNotifications,
                ),
              ),
            );
            return;
          }
          if (destination == SellerDestination.bookings) {
            navigator.pushReplacement(
              drawerRoute<void>(
                _buildBookingsPage(
                  resolvedUser,
                  onBack,
                  onProfile,
                  onNotifications,
                ),
              ),
            );
            return;
          }
          navigator.pushReplacement(
            drawerRoute<void>(
              SellerDashboardPage(
                user: resolvedUser,
                service: service,
                initialDestination: destination,
                onBackToCampusHub: onBack,
                onProfile: onProfile,
                onMessages: onMessages,
                onNotifications: onNotifications,
                onSearch: onSearch,
                initialRecommendationSource: initialRecommendationSource,
                onRecommendationSourceChanged: onRecommendationSourceChanged,
              ),
            ),
          );
        },
        onProfile: () {
          final navigator = Navigator.of(drawerContext);
          navigator.pop();
          if (onProfile != null) {
            navigator.popUntil((route) => route.isFirst);
            onProfile();
          } else {
            navigator.push(
              MaterialPageRoute<void>(
                builder: (_) => const ProfileScaffold(child: ProfilePage()),
              ),
            );
          }
        },
      ),
    );
  }

  Widget _buildPurchasesPage(
    AuthUser resolvedUser,
    VoidCallback? onBack,
    VoidCallback? onProfile,
    VoidCallback? onNotifications,
  ) => Builder(
    builder: (pageContext) => ProfileOrdersPage(
      fromDrawer: true,
      user: resolvedUser,
      drawer: _peerDrawer(SellerDestination.purchases),
      onProfile: onProfile,
      onNotifications: onNotifications,
      onBrowseProducts: () {
        if (onBack != null) {
          onBack();
        } else {
          Navigator.of(pageContext).pop();
        }
      },
    ),
  );

  Widget _buildBookingsPage(
    AuthUser resolvedUser,
    VoidCallback? onBack,
    VoidCallback? onProfile,
    VoidCallback? onNotifications,
  ) => Builder(
    builder: (pageContext) => FacilityBookingHistoryScreen(
      fromDrawer: true,
      user: resolvedUser,
      drawer: _peerDrawer(SellerDestination.bookings),
      onProfile: onProfile,
      onNotifications: onNotifications,
      onBookFacility: () {
        if (onBack != null) {
          onBack();
        } else {
          Navigator.of(pageContext).pop();
        }
      },
    ),
  );

  Future<void> _select(SellerDestination destination) async {
    if (widget.homeSection && widget.onOpenDestination != null) {
      widget.onOpenDestination!(destination);
      return;
    }
    if (_scaffold.currentState?.isDrawerOpen == true) Navigator.pop(context);
    if (!_screen._approved) return;
    if (destination == _screen._selected) return;
    if (destination == SellerDestination.profile) {
      _openProfile();
      return;
    }
    if (destination == SellerDestination.settings) {
      final seller = _screen._data['seller'];
      Navigator.of(context).push(
        drawerRoute<void>(
          SettingsPage(
            user: _screen._profileUser ?? widget.user,
            sellerApproved: _screen._approved,
            sellerDeliveryEnabled:
                seller is Map && seller['seller_delivery_enabled'] == true,
            onSellerDeliveryChanged: (_) => _load(),
          ),
        ),
      );
      return;
    }
    if (destination == SellerDestination.help) {
      Navigator.of(context).push(drawerRoute<void>(const HelpSupportPage()));
      return;
    }
    if (destination == SellerDestination.purchases ||
        destination == SellerDestination.bookings) {
      final resolvedUser = _screen._profileUser ?? widget.user;
      Navigator.of(context).pushReplacement(
        drawerRoute<void>(
          destination == SellerDestination.purchases
              ? _buildPurchasesPage(
                  resolvedUser,
                  widget.onBackToCampusHub,
                  widget.onProfile,
                  widget.onNotifications,
                )
              : _buildBookingsPage(
                  resolvedUser,
                  widget.onBackToCampusHub,
                  widget.onProfile,
                  widget.onNotifications,
                ),
        ),
      );
      return;
    }
    if (destination == SellerDestination.home) {
      if (widget.onBackToCampusHub != null) {
        _backHome();
      }
      return;
    }
    _screen.change(() {
      _screen._selected = destination;
      _screen._productSearchOpen = false;
    });
    if (destination == SellerDestination.overview && _screen._ordersPage != 1) {
      _screen._ordersPage = 1;
      await _load();
    }
  }

  Future<void> _createBundle(Map<String, dynamic> pair) async {
    final actor = widget.user.id;
    final workspaceRequest = _screen._request;
    final recommendationRequest = _screen._recommendationRequest;
    if (!{'live', 'admin'}.contains(pair['source'])) return;
    Map<String, dynamic> verified;
    try {
      verified = await widget.service.recommendationAction(
        pair,
        pair['source'] == 'admin' && pair['status'] == 'pending'
            ? 'accept'
            : 'validate',
      );
    } catch (error) {
      if (mounted) {
        if (error is SellerApplicationException &&
            [401, 403].contains(error.statusCode)) {
          ++_screen._request;
          ++_screen._recommendationRequest;
          ++_screen._salesRequest;
          _screen.change(() {
            _screen._approved = false;
            _screen._data = {};
            _screen._loading = false;
            _screen._error = error.message;
            _screen._sectionLoading.clear();
          });
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                error is SellerApplicationException
                    ? error.message
                    : 'Unable to verify these products. Retry.',
              ),
            ),
          );
        }
      }
      return;
    }
    if (!mounted ||
        actor != widget.user.id ||
        workspaceRequest != _screen._request ||
        recommendationRequest != _screen._recommendationRequest) {
      return;
    }
    final products = (verified['products'] as List? ?? [])
        .whereType<Map>()
        .map((p) => Map<String, dynamic>.from(p))
        .toList();
    final ids = products.map((p) => '${p['id']}').toSet();
    if (pair['source'] == 'admin') {
      _updateAdminDecision(pair, '${verified['status'] ?? 'accepted'}');
    }
    if (ids.length != 2 || products.length != 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Refresh this suggestion before creating a bundle.'),
        ),
      );
      return;
    }
    final submitted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SellerBundleForm(
          pairId: '${verified['id']}',
          source: '${verified['source'] ?? 'live'}',
          revision: verified['revision'] as String?,
          suggestedPrice:
              (pair['pricing'] is Map
                      ? (pair['pricing'] as Map)['suggested']
                      : null)
                  ?.toString(),
          products: products,
          service: widget.service,
        ),
      ),
    );
    if (submitted == true && mounted) {
      if (widget.homeSection) {
        widget.onOpenDestination?.call(SellerDestination.products);
      }
      _screen.change(() => _screen._selected = SellerDestination.products);
      await _load();
    }
  }

  Future<void> _refreshRecommendations(String source) async {
    if (!{'admin', 'live'}.contains(source)) return;
    final generation = (_screen._sectionRequests[source] ?? 0) + 1;
    _screen._sectionRequests[source] = generation;
    final workspaceRequest = _screen._request;
    _screen.change(() {
      _screen._sectionLoading.add(source);
    });
    try {
      final result = await widget.service.recommendations(source);
      if (result['rows'] is! List ||
          result['source'] != source ||
          result['error'] is! bool) {
        throw const SellerApplicationException(
          'Unreadable recommendations. Retry.',
        );
      }
      if (mounted &&
          generation == _screen._sectionRequests[source] &&
          workspaceRequest == _screen._request) {
        _screen.change(
          () => _screen._data = {
            ..._screen._data,
            'recommendation_sections': {
              ...?_screen._data['recommendation_sections'] as Map?,
              source: result,
            },
          },
        );
      }
    } catch (error) {
      if (mounted &&
          generation == _screen._sectionRequests[source] &&
          workspaceRequest == _screen._request) {
        if (error is SellerApplicationException &&
            [401, 403].contains(error.statusCode)) {
          ++_screen._request;
          ++_screen._recommendationRequest;
          ++_screen._salesRequest;
          _screen.change(() {
            _screen._approved = false;
            _screen._data = {};
            _screen._loading = false;
            _screen._error = error.message;
            _screen._sectionLoading.clear();
          });
        } else {
          _screen.change(
            () => _screen._data = {
              ..._screen._data,
              'recommendation_sections': {
                ...?_screen._data['recommendation_sections'] as Map?,
                source: {'source': source, 'rows': [], 'error': true},
              },
            },
          );
        }
      }
    } finally {
      if (mounted &&
          generation == _screen._sectionRequests[source] &&
          workspaceRequest == _screen._request) {
        _screen.change(() => _screen._sectionLoading.remove(source));
      }
    }
  }

  Future<void> _dismissRecommendation(Map<String, dynamic> row) async {
    final workspaceRequest = _screen._request;
    final recommendationRequest = _screen._recommendationRequest;
    try {
      await widget.service.recommendationAction(row, 'dismiss');
    } on SellerApplicationException catch (error) {
      if ([401, 403].contains(error.statusCode) && mounted) await _load();
      rethrow;
    }
    if (!mounted ||
        workspaceRequest != _screen._request ||
        recommendationRequest != _screen._recommendationRequest) {
      return;
    }
    final source = '${row['source'] ?? 'live'}';
    final sections = Map<String, dynamic>.from(
      _screen._data['recommendation_sections'] as Map? ?? {},
    );
    final recommendations = Map<String, dynamic>.from(
      sections[source] as Map? ?? _screen._data['recommendations'] as Map,
    );
    recommendations['rows'] = (recommendations['rows'] as List)
        .where((item) => item['id'] != row['id'])
        .toList();
    sections[source] = recommendations;
    _screen.change(
      () => _screen._data = {
        ..._screen._data,
        'recommendation_sections': sections,
      },
    );
    if (source == 'live') unawaited(_refreshRecommendations('admin'));
  }

  void _updateAdminDecision(
    Map<String, dynamic> pair,
    String status, {
    String? declineReason,
  }) {
    _screen._sectionRequests['admin'] =
        (_screen._sectionRequests['admin'] ?? 0) + 1;
    _screen._sectionLoading.remove('admin');
    final sections = Map<String, dynamic>.from(
      _screen._data['recommendation_sections'] as Map? ?? {},
    );
    final admin = Map<String, dynamic>.from(sections['admin'] as Map? ?? {});
    admin['rows'] = [
      for (final row in admin['rows'] as List? ?? [])
        if (row['id'] == pair['id'])
          {
            ...row as Map,
            'status': status,
            'can_create': status == 'accepted',
            if (status == 'declined') 'decline_reason': declineReason,
          }
        else
          row,
    ];
    sections['admin'] = admin;
    _screen.change(
      () => _screen._data = {
        ..._screen._data,
        'recommendation_sections': sections,
      },
    );
  }

  Future<void> _acceptRecommendation(Map<String, dynamic> pair) =>
      _createBundle(pair);

  Future<void> _declineRecommendation(
    Map<String, dynamic> pair,
    String? reason,
  ) async {
    final request = _screen._request;
    try {
      final result = await widget.service.recommendationAction(
        pair,
        'decline',
        reason: reason,
      );
      if (mounted && request == _screen._request) {
        _updateAdminDecision(
          pair,
          '${result['status']}',
          declineReason: reason,
        );
      }
    } on SellerApplicationException catch (error) {
      if ([401, 403].contains(error.statusCode) && mounted) await _load();
      rethrow;
    }
  }

  Widget _buildView(BuildContext context) {
    super.build(context);
    if (widget.homeSection) {
      return ProfileTheme(
        child: Padding(
          key: const ValueKey('home-seller-sections'),
          padding: EdgeInsets.zero,
          child: _screen._loading
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                )
              : _screen._error != null || !_screen._approved
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_screen._error ?? 'Unable to load seller overview.'),
                    TextButton(onPressed: _load, child: const Text('Retry')),
                  ],
                )
              : SellerWorkspaceContent(
                  destination: SellerDestination.overview,
                  data: _screen._data,
                  sellerFirstName: widget.user.firstName,
                  onNavigate: _select,
                  onCreateBundle: _createBundle,
                  onDismissRecommendation: _dismissRecommendation,
                  onDeclineRecommendation: _declineRecommendation,
                  onAcceptRecommendation: _acceptRecommendation,
                  recommendationLoadingSources: _screen._sectionLoading,
                  onRecommendationSource: _refreshRecommendations,
                  recommendationsLoading: _screen._recommendationsLoading,
                  onAddProduct: () {},
                  onReload: _load,
                  service: widget.service,
                  onOrderProgress: widget.service.orderProgress,
                  onPeriod: _changePeriod,
                  salesRefreshing: _screen._salesLoading,
                  salesError: _screen._salesError,
                  onSalesRetry: () => _refreshSales(_screen._period),
                  onOrdersPage: (_) {},
                  homeHighlightsOnly: true,
                  afterSalesTrend:
                      widget.afterSalesTrend ?? widget.afterInventoryAlerts,
                ),
        ),
      );
    }
    if (_screen._approved && _screen._selected == SellerDestination.messages) {
      return ProfileTheme(
        child: MessagesPage(
          fromDrawer: true,
          user: _screen._profileUser ?? widget.user,
          drawer: SellerDrawer(
            user: widget.user,
            selected: _screen._selected,
            pendingOrders:
                (_screen._data['overview']?['pending_orders'] as int?) ?? 0,
            onSelected: _select,
            onBackToCampusHub: _backHome,
            onProfile: _openProfile,
          ),
          onNotifications: widget.onNotifications,
          onProfile: _openProfile,
        ),
      );
    }
    return ProfileTheme(
      child: Scaffold(
        key: _scaffold,
        backgroundColor: Colors.white,
        floatingActionButton:
            _screen._approved &&
                _screen._selected == SellerDestination.products &&
                !_screen._loading &&
                _screen._error == null
            ? FloatingActionButton.extended(
                key: const ValueKey('seller-add-product'),
                tooltip: 'Add Product',
                elevation: 2,
                focusElevation: 3,
                hoverElevation: 3,
                highlightElevation: 4,
                backgroundColor: HomeAppColors.navy,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
                // Bundles are created only from Bundle Suggestions (Apriori or admin), never manually here.
                onPressed: () async {
                  await ProductsScreen.showAddProductPage(
                    context,
                    onViewProducts: () => _select(SellerDestination.products),
                    onBackHome: _backHome,
                  );
                  if (mounted) await _load();
                },
                icon: const Icon(Icons.add),
                label: const Text(
                  'Add Product',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              )
            : null,
        drawer: _screen._approved
            ? SellerDrawer(
                user: widget.user,
                selected: _screen._selected,
                pendingOrders:
                    (_screen._data['overview']?['pending_orders'] as int?) ?? 0,
                onSelected: _select,
                onBackToCampusHub: _backHome,
                onProfile: _openProfile,
              )
            : null,
        appBar: DrawerPageScaffold.appBar(
          context,
          user: _screen._profileUser ?? widget.user,
          title: _screen._selected == SellerDestination.overview
              ? 'Seller Dashboard'
              : _screen._selected.label,
          showLeading: true,
          onMenu: _screen._approved
              ? () => _scaffold.currentState?.openDrawer()
              : null,
          onProfile: _openProfile,
          onNotifications: widget.onNotifications,
          avatarKey: const ValueKey('seller-header-profile-avatar'),
          leading: _screen._approved
              ? null
              : HeaderBackButton(onPressed: _backHome),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: RefreshIndicator(
                color: RefreshIndicatorColors.foreground,
                backgroundColor: RefreshIndicatorColors.background,
                onRefresh: _load,
                child:
                    _screen._loading ||
                        _screen._error != null ||
                        !_screen._approved
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(24),
                        children: [
                          if (_screen._loading)
                            const Center(
                              child: CircularProgressIndicator(
                                color: HomeAppColors.navy,
                              ),
                            )
                          else ...[
                            Text(
                              _screen._error ??
                                  'Approved active seller access is required.',
                            ),
                            TextButton(
                              onPressed: _load,
                              child: const Text('Retry'),
                            ),
                            TextButton(
                              onPressed: _backHome,
                              child: const Text('Back to CampusHub'),
                            ),
                          ],
                        ],
                      )
                    : SellerWorkspaceContent(
                        destination: _screen._selected,
                        productSearchOpen: _screen._productSearchOpen,
                        data: _screen._data,
                        sellerFirstName: widget.user.firstName,
                        onNavigate: _select,
                        onCreateBundle: _createBundle,
                        onDismissRecommendation: _dismissRecommendation,
                        onDeclineRecommendation: _declineRecommendation,
                        onAcceptRecommendation: _acceptRecommendation,
                        recommendationLoadingSources: _screen._sectionLoading,
                        onRecommendationSource: _refreshRecommendations,
                        recommendationsLoading: _screen._recommendationsLoading,
                        onAddProduct: () async {
                          await ProductsScreen.showAddProductPage(
                            context,
                            onViewProducts: () =>
                                _select(SellerDestination.products),
                            onBackHome: _backHome,
                          );
                          if (mounted) await _load();
                        },
                        onReload: _load,
                        service: widget.service,
                        onOrderProgress: widget.service.orderProgress,
                        onPeriod: _changePeriod,
                        salesRefreshing: _screen._salesLoading,
                        salesError: _screen._salesError,
                        onSalesRetry: () => _refreshSales(_screen._period),
                        onOrdersPage: (value) {
                          _screen._ordersPage = value;
                          _load();
                        },
                        afterSalesTrend:
                            widget.afterSalesTrend ??
                            widget.afterInventoryAlerts,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
