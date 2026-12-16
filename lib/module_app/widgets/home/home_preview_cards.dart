import '../marketplace/product_card.dart';
import 'package:flutter/material.dart';
import '../../theme/app_typography.dart';

import '../../models/facility_item.dart';
import '../../models/product_item.dart';
import '../../models/service_item.dart';
import '../../services/product_service.dart';
import '../../services/service_catalog.dart';
import '../../controllers/session_controller.dart';
import '../facilities/resource_catalog_card.dart';
import '../../screens/facility_details_screen.dart';
import '../../screens/product_details_screen.dart';
import '../../screens/service_details_screen.dart';

/// Centralized institutional color palette for CampusHub mobile dashboard.
abstract class HomeAppColors {
  // Primary Brand Colors
  static const Color navy = Color(0xFF1A1851);
  static const Color gold = Color(0xFFFCB315);
  static const Color white = Color(0xFFFFFFFF);

  // Supporting Colors
  static const Color appBackground = white;
  static const Color surfaceTint = white;
  static const Color primaryText = navy;
  static const Color secondaryText = Color(0xFF475569);
  static const Color mutedText = Color(0xFF64748B);
  static const Color border = Color(0xFFE2E8F0);
  static const Color cardBorder = border;
  static const Color ink = Color(0xFF17172A);
  static const Color bundleLight = Color(0xFFF7F8FC);
  static const Color bundleDivider = Color(0xFFEEF0F8);
  static const Color bundleGold = Color(0xFFFCB315);
  static const Color bundleGoldBrown = Color(0xFF6B4A00);
  static const Color bundlePaleGold = Color(0xFFFEF3D6);

  // Status Colors
  static const Color success = Color(0xFF16A34A);
  static const Color successBg = Color(0xFFECFDF3);
  static const Color warning = Color(0xFFD97706);
  static const Color warningBg = Color(0xFFFFF7E6);
  static const Color error = Color(0xFFDC2626);

  // Sales comparisons keep arithmetic direction separate from performance.
  static const Color trendPositive = Color(0xFF0F6E56);
  static const Color trendPositiveBg = Color(0xFFE1F5EE);
  static const Color trendNegative = Color(0xFF993C1D);
  static const Color trendNegativeBg = Color(0xFFFAECE7);
  static const Color trendNeutral = Color(0xFF1A1851);
  static const Color trendNeutralBg = Color(0xFFEEF0F8);
  static const Color todoAttentionText = Color(0xFF4A3300);
}

/// Institutional Section Header for Home Dashboard
class HomeSectionHeader extends StatelessWidget {
  const HomeSectionHeader({
    super.key,
    required this.title,
    required this.onSeeAll,
  });

  final String title;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final heading = Text(
        title,
        style: InterTypography.text(
          fontSize: 19,
          fontWeight: FontWeight.w600,
          color: HomeAppColors.navy,
          letterSpacing: -0.3,
        ),
      );
      final action = TextButton(
        onPressed: onSeeAll,
        style: TextButton.styleFrom(
          foregroundColor: HomeAppColors.navy,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'See All',
              style: InterTypography.text(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: HomeAppColors.navy,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 11,
              color: HomeAppColors.navy,
            ),
          ],
        ),
      );
      if (constraints.maxWidth < 420 &&
          MediaQuery.textScalerOf(context).scale(19) > 28) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading,
            Align(alignment: Alignment.centerRight, child: action),
          ],
        );
      }
      return Row(
        children: [
          Expanded(child: heading),
          const SizedBox(width: 8),
          action,
        ],
      );
    },
  );
}

/// Shared product destination and existing interaction tracking for Home/Search.
Future<void> openMarketplaceProduct(
  BuildContext context,
  ProductItem product,
) async {
  final user = await SessionController.instance.loadUser();
  if (product.id != null && user != null) {
    await ProductService.trackInteraction(
      userId: user.id,
      productId: product.id!,
      interactionType: 'view',
    );
  }

  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ProductDetailsScreen(
        id: product.id,
        userId: user?.id,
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
        isPurchasable: product.isPurchasable,
        soldCount: product.soldCount,
        rating: product.rating,
        reviewsCount: product.reviewsCount,
        submittedAt: product.submittedAt,
        customization: product.customization,
        bundle: product.bundle,
      ),
    ),
  );
}

/// Home delegates every product detail to the Marketplace card.
class MarketplacePreviewCard extends StatelessWidget {
  const MarketplacePreviewCard({
    super.key,
    required this.product,
    this.width = 158.0,
    this.viewerRef,
  });

  final ProductItem product;
  final double width;
  final String? viewerRef;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Align(
      alignment: Alignment.topCenter,
      child: ProductCard(
        product: product,
        viewerRef: viewerRef,
        onOpen: () => openMarketplaceProduct(context, product),
      ),
    ),
  );
}

/// "Your product" label shown on the viewer's own product cards instead of
/// the seller name and the add-to-cart button.
class OwnProductChip extends StatelessWidget {
  const OwnProductChip({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: HomeAppColors.bundleDivider,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      'Your product',
      maxLines: 1,
      style: InterTypography.text(
        color: HomeAppColors.navy,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// Home and listing share the same facility presentation and detail destination.
class FacilityPreviewCard extends StatelessWidget {
  const FacilityPreviewCard({
    super.key,
    required this.facility,
    this.width = 320,
    this.onDetails,
  });
  final FacilityItem facility;
  final double width;
  final VoidCallback? onDetails;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: ResourceCatalogCard(
      resource: facility,
      category: facility.facilityTypeLabel,
      statusLabel: facilityCardStatus(facility).$1,
      statusOpen: facilityCardStatus(facility).$2,
      information: facilityCardInformation(facility),
      price: facility.cardPriceLabel,
      onDetails:
          onDetails ??
          () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => FacilityDetailsScreen(facility: facility),
            ),
          ),
    ),
  );
}

/// A service remains a service: this opens its existing guidance/details flow.
class ServicePreviewCard extends StatelessWidget {
  const ServicePreviewCard({
    super.key,
    required this.service,
    required this.catalog,
    this.width = 320,
    this.onDetails,
  });
  final ServiceItem service;
  final ServiceCatalog catalog;
  final double width;
  final VoidCallback? onDetails;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: ResourceCatalogCard(
      resource: service.facility,
      category: service.category,
      statusLabel: serviceCardStatus(service).$1,
      statusOpen: serviceCardStatus(service).$2,
      information: service.facility.description,
      price: serviceCardPrice(service),
      onDetails:
          onDetails ??
          () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              settings: const RouteSettings(name: '/services/details'),
              builder: (_) =>
                  ServiceDetailsScreen(service: service, catalog: catalog),
            ),
          ),
    ),
  );
}
