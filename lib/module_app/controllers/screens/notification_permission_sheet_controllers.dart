part of '../../widgets/notification_permission_sheet.dart';

/// Presentation state for [NotificationPermissionSheet]. Django remains authoritative.
class NotificationPermissionSheetController extends CampusScreenController {
  NotificationPermissionSheetController(this._readWidget);
  final NotificationPermissionSheet Function() _readWidget;
  NotificationPermissionSheet get widget => _readWidget();
  bool _busy = false;
  bool _settingsFailed = false;
}
