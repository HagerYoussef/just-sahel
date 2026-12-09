import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Holds the app's language choice: the device language on first launch, then
/// whatever the person picked in Profile.
class LocaleController extends ChangeNotifier {
  static const String storageKey = 'app.language';

  Locale _locale = const Locale('en');

  Locale get locale => _locale;
  bool get isArabic => _locale.languageCode == 'ar';

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(storageKey);
    if (saved == 'en' || saved == 'ar') {
      _locale = Locale(saved!);
    } else {
      final device = PlatformDispatcher.instance.locale;
      _locale = Locale(device.languageCode == 'ar' ? 'ar' : 'en');
    }
    notifyListeners();
  }

  Future<void> setLanguage(String code) async {
    final next = Locale(code == 'ar' ? 'ar' : 'en');
    if (next.languageCode == _locale.languageCode) return;
    _locale = next;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, next.languageCode);
  }
}

/// One shared controller: the app root listens to it, Profile changes it.
final LocaleController localeController = LocaleController();
