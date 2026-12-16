part of '../../screens/profile_page.dart';

/// Presentation state for [ProfilePage]. Django remains authoritative.
class ProfilePageController extends CampusScreenController {
  ProfilePageController(this._readWidget);
  final ProfilePage Function() _readWidget;
  ProfilePage get widget => _readWidget();
  AuthUser? _user;
  bool _loading = true;
  Map<String, dynamic>? _sellerState;
  String? _sellerError;
  ProfilePhotoKind? _changingPhoto;
  int _profileVersion = 0;
  bool _handledSellerFlow = false;
}
