part of '../../widgets/add_to_cart_feedback.dart';

/// Presentation state for [_AddToCartOverlay]. Django remains authoritative.
class _AddToCartOverlayController extends CampusScreenController {
  _AddToCartOverlayController(this._readWidget);
  final _AddToCartOverlay Function() _readWidget;
  _AddToCartOverlay get widget => _readWidget();
  late bool _success = widget.success;
  bool _started = false;
}
