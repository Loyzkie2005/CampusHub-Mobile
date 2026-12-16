import 'package:get/get.dart';
import 'controller_registry.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController extends GetxController {
  ThemeController();

  static ThemeController get instance =>
      permanentController(ThemeController.new);
  // v2: every screen is designed in light mode, so everyone starts in light
  // (the old default was dark, which faded text on white pages).
  static const _preferenceKey = 'campushub_light_theme_v2';

  bool _isLightMode = true;

  bool get isLightMode => _isLightMode;
  ThemeMode get themeMode => _isLightMode ? ThemeMode.light : ThemeMode.dark;

  Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    _isLightMode = preferences.getBool(_preferenceKey) ?? true;
  }

  Future<void> setLightMode(bool value) async {
    if (_isLightMode == value) return;
    _isLightMode = value;
    update();

    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_preferenceKey, value);
  }
}
