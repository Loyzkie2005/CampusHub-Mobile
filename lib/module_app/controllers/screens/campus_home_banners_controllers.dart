part of '../../widgets/home/campus_home_banners.dart';

/// Presentation state for [CampusHomeBanners]. Django remains authoritative.
class CampusHomeBannersController extends CampusScreenController {
  CampusHomeBannersController(this._readWidget);
  final CampusHomeBanners Function() _readWidget;
  CampusHomeBanners get widget => _readWidget();
  int _page = _CampusHomeBannersState._initialPage;
  bool _paused = false, _focused = false, _hovered = false;
  bool _dragging = false, _resumed = true;
}
