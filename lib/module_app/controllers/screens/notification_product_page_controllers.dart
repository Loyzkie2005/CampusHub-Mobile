part of '../../screens/notification_product_page.dart';

/// Presentation state for [NotificationProductPage]. Django remains authoritative.
class NotificationProductPageController extends CampusScreenController {
  NotificationProductPageController(this._readWidget);
  final NotificationProductPage Function() _readWidget;
  NotificationProductPage get widget => _readWidget();
  ProductItem? _product;
  String? _error;
  String _status = '', _reason = '';
  bool _signIn = false;
}
