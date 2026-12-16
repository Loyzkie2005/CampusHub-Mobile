part of '../../screens/food_preferences_screen.dart';

/// Presentation state for [FoodPreferencesScreen]. Django remains authoritative.
class FoodPreferencesScreenController extends CampusScreenController {
  FoodPreferencesScreenController(this._readWidget);
  final FoodPreferencesScreen Function() _readWidget;
  FoodPreferencesScreen get widget => _readWidget();
  FoodPreferenceState? _data;
  final Set<String> _selected = {};
  bool _loading = true, _saving = false;
  String? _error;
}

/// Presentation state for [CampusWelcomeScreen]. Django remains authoritative.
class CampusWelcomeScreenController extends CampusScreenController {
  CampusWelcomeScreenController(this._readWidget);
  final CampusWelcomeScreen Function() _readWidget;
  CampusWelcomeScreen get widget => _readWidget();
  bool _busy = false;
  bool _loading = true;
  String? _error;
  String _firstName = '';
}
