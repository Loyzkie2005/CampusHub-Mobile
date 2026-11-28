import 'package:flutter/material.dart';

import '../models/product_item.dart';
import '../models/product_notification_target.dart';
import '../services/seller_application_service.dart';
import '../controllers/push_notification_controller.dart';
import '../controllers/session_controller.dart';
import '../routes/app_routes.dart';
import 'product_details_screen.dart';
import 'package:get/get.dart' show GetBuilder;
import '../controllers/screen_controller.dart';

part '../controllers/screens/notification_product_page_controllers.dart';

/// Resolves a notification ID through the existing authenticated own-products API.
class NotificationProductPage extends StatefulWidget {
  const NotificationProductPage({
    super.key,
    required this.target,
    this.service = const SellerApplicationService(),
  });
  final ProductNotificationTarget target;
  final SellerApplicationService service;
  @override
  State<NotificationProductPage> createState() =>
      _NotificationProductPageState();
}

class _NotificationProductPageState extends State<NotificationProductPage> {
  late final NotificationProductPageController _screen =
      NotificationProductPageController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<NotificationProductPageController>(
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
      _screen._error = null;
      _screen._signIn = false;
    });
    try {
      final user = await SessionController.instance.loadUser();
      final token = await SessionController.instance.loadChatToken();
      if (user == null || token == null || token.isEmpty) {
        throw const SellerApplicationException(
          'Sign in to view this product.',
          statusCode: 401,
        );
      }
      if (user.id != widget.target.recipientId) {
        throw const SellerApplicationException(
          'This notification belongs to another account.',
        );
      }
      // The server returns only products owned by the verified bearer identity,
      // including rejected listings which cannot use the public catalog endpoint.
      final products = await widget.service.products();
      final currentUser = await SessionController.instance.loadUser();
      final currentToken = await SessionController.instance.loadChatToken();
      if (currentUser?.id != user.id || currentToken != token) {
        throw const SellerApplicationException(
          'Your session changed. Sign in to view this product.',
          statusCode: 401,
        );
      }
      final row = products
          .where((p) => '${p['id']}' == '${widget.target.productId}')
          .firstOrNull;
      if (row == null || row['is_archived'] == true) {
        throw const SellerApplicationException(
          'This product is no longer available.',
        );
      }
      if (!mounted) return;
      _screen.change(() {
        _screen._product = ProductItem.fromJson(row);
        _screen._status = '${row['approval_status'] ?? ''}';
        _screen._reason = '${row['rejection_reason'] ?? ''}';
      });
    } on SellerApplicationException catch (error) {
      if (mounted) {
        _screen.change(() {
          _screen._error = error.message;
          _screen._signIn = error.statusCode == 401;
        });
      }
    } catch (_) {
      if (mounted) {
        _screen.change(
          () => _screen._error =
              'Unable to load this product. Check your connection and retry.',
        );
      }
    }
  }

  Widget _buildView(BuildContext context) {
    final product = _screen._product;
    if (product != null) {
      return ProductDetailsScreen(
        id: product.id,
        userId: widget.target.recipientId,
        sellerId: product.sellerId,
        sellerRef: product.sellerRef,
        name: product.name,
        priceLabel: product.price,
        imageUrl: product.imageUrl,
        images: product.images,
        category: product.category,
        seller: product.seller,
        sellerPhotoUrl: product.sellerPhotoUrl,
        sellerContact: product.sellerContact,
        sellerProgram: product.program,
        pickupSpot: product.pickupSpot,
        stock: product.stock,
        description: product.description,
        expiryDate: product.expiryDate,
        inventoryStatus: product.inventoryStatus,
        inventoryStatusLabel: product.inventoryStatusLabel,
        isPurchasable: false,
        soldCount: product.soldCount,
        rating: product.rating,
        reviewsCount: product.reviewsCount,
        submittedAt: product.submittedAt,
        customization: product.customization,
        bundle: product.bundle,
        approvalStatus: _screen._status,
        rejectionReason: _screen._reason,
      );
    }
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Product Details'),
        backgroundColor: Colors.white,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _screen._error == null
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_screen._error!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _screen._signIn
                          ? () {
                              PushNotificationController.instance
                                  .deferProductNotification(widget.target);
                              Navigator.of(context).pushNamedAndRemoveUntil(
                                AppRoutes.login,
                                (_) => false,
                              );
                            }
                          : _load,
                      child: Text(_screen._signIn ? 'Sign in' : 'Retry'),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
