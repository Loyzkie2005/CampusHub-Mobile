import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

/// Illustrative food fallback only; never presented as a seller-uploaded photo.
IconData demoFoodIcon(String name) {
  final value = name.toLowerCase();
  if (value.contains('coffee') || value.contains('tea')) {
    return Icons.local_cafe_outlined;
  }
  if (value.contains('drink') || value.contains('juice')) {
    return Icons.local_drink_outlined;
  }
  if (value.contains('noodle') || value.contains('pancit')) {
    return Icons.ramen_dining_outlined;
  }
  if (value.contains('egg')) return Icons.egg_outlined;
  if (value.contains('bread') || value.contains('cookie')) {
    return Icons.bakery_dining_outlined;
  }
  if (value.contains('burger')) return Icons.fastfood_outlined;
  return Icons.restaurant_outlined;
}

const _directory = 'assets/demo/synthetic';

/// Explicit CSV seller/product identities; these are never PostgreSQL IDs.
const syntheticDemoImageAssets = <String, String>{
  'S01:P01': '$_directory/noodles.png',
  'S01:P02': '$_directory/egg.png',
  'S01:P03': '$_directory/dumpling.png',
  'S01:P04': '$_directory/jelly-drink.png',
  'S01:P05': '$_directory/burger.png',
  'S01:P06': '$_directory/lemon.png',
  'S02:P01': '$_directory/noodles.png',
  'S02:P02': '$_directory/egg.png',
  'S02:P03': '$_directory/dumpling.png',
  'S02:P04': '$_directory/jelly-drink.png',
  'S02:P05': '$_directory/burger.png',
  'S02:P06': '$_directory/lemon.png',
  'S03:P01': '$_directory/noodles.png',
  'S03:P02': '$_directory/egg.png',
  'S03:P03': '$_directory/dumpling.png',
  'S03:P04': '$_directory/jelly-drink.png',
  'S03:P05': '$_directory/burger.png',
  'S03:P06': '$_directory/lemon.png',
  'S04:P01': '$_directory/noodles.png',
  'S04:P02': '$_directory/egg.png',
  'S04:P03': '$_directory/dumpling.png',
  'S04:P04': '$_directory/jelly-drink.png',
  'S04:P05': '$_directory/burger.png',
  'S04:P06': '$_directory/lemon.png',
  'S05:P01': '$_directory/noodles.png',
  'S05:P02': '$_directory/egg.png',
  'S05:P03': '$_directory/dumpling.png',
  'S05:P04': '$_directory/jelly-drink.png',
  'S05:P05': '$_directory/burger.png',
  'S05:P06': '$_directory/lemon.png',
};

bool _licenseRegistered = false;

/// Same real photos the web Bundle Analysis uses (Wikimedia Commons, see
/// assets/demo/synthetic/PHOTO_CREDITS.txt). Product IDs are the same for every
/// sample seller (P01 = Pancit Canton ... P06 = Cucumber Lemonade).
const syntheticDemoPhotos = <String, String>{
  'P01': '$_directory/photo-pancit-canton.jpg',
  'P02': '$_directory/photo-boiled-egg.jpg',
  'P03': '$_directory/photo-siomai-rice.jpg',
  'P04': '$_directory/photo-gulaman-glass.jpg',
  'P05': '$_directory/photo-burger.jpg',
  'P06': '$_directory/photo-cucumber-lemonade.jpg',
  // The other 24 sample products: OpenMoji illustrations (CC BY-SA 4.0).
  'P07': '$_directory/om-P07.png',
  'P08': '$_directory/om-P08.png',
  'P09': '$_directory/om-P09.png',
  'P10': '$_directory/om-P10.png',
  'P11': '$_directory/om-P11.png',
  'P12': '$_directory/om-P12.png',
  'P13': '$_directory/om-P13.png',
  'P14': '$_directory/om-P14.png',
  'P15': '$_directory/om-P15.png',
  'P16': '$_directory/om-P16.png',
  'P17': '$_directory/om-P17.png',
  'P18': '$_directory/om-P18.png',
  'P19': '$_directory/om-P19.png',
  'P20': '$_directory/om-P20.png',
  'P21': '$_directory/om-P21.png',
  'P22': '$_directory/om-P22.png',
  'P23': '$_directory/om-P23.png',
  'P24': '$_directory/om-P24.png',
  'P25': '$_directory/om-P25.png',
  'P26': '$_directory/om-P26.png',
  'P27': '$_directory/om-P27.png',
  'P28': '$_directory/om-P28.png',
  'P29': '$_directory/om-P29.png',
  'P30': '$_directory/om-P30.png',
};

bool _photoLicenseRegistered = false;

String? syntheticDemoImage(Map row, Map product) {
  if (row['source'] != 'synthetic') return null;
  final identity = '${product['source_id'] ?? product['id'] ?? ''}';
  final productId = identity.contains(':') ? identity.split(':').last : identity;
  final photo = syntheticDemoPhotos[productId];
  if (photo != null && photo.contains('/om-')) {
    _registerOpenMojiLicense();
    return photo;
  }
  if (photo != null) {
    if (!_photoLicenseRegistered) {
      _photoLicenseRegistered = true;
      LicenseRegistry.addLicense(() async* {
        yield LicenseEntryWithLineBreaks(
          ['Sample dataset product photos'],
          await rootBundle.loadString('$_directory/PHOTO_CREDITS.txt'),
        );
      });
    }
    return photo;
  }
  final asset = syntheticDemoImageAssets[product['source_id'] ?? product['id']];
  if (asset != null) _registerOpenMojiLicense();
  return asset;
}

void _registerOpenMojiLicense() {
  if (!_licenseRegistered) {
    _licenseRegistered = true;
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks(
        ['OpenMoji sample dataset illustrations'],
        'Artwork by OpenMoji contributors, https://openmoji.org. '
        'From version 17.0.0 (some rendered from SVG to PNG). Illustrative sample artwork.\n\n'
        '${await rootBundle.loadString('$_directory/LICENSE.txt')}',
      );
    });
  }
}
