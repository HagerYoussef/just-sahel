import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_strings.dart';

/// Bilingual copy for the app.
///
/// The strings are the website's own locale files (`assets/i18n/en.json` and
/// `assets/i18n/ar.json`, copied unchanged from `FE/src/i18n/locales`), so
/// every key and every translation matches the web app.
class AppLocalizations {
  AppLocalizations(this.locale, this._strings, this._english);

  final Locale locale;
  final Map<String, dynamic> _strings;
  final Map<String, dynamic> _english;

  static const List<Locale> supportedLocales = [Locale('en'), Locale('ar')];

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static Map<String, dynamic>? _englishCache;
  static Map<String, dynamic>? _arabicCache;

  bool get isArabic => locale.languageCode == 'ar';

  /// The brand name is the same in both languages.
  String get appTitle => 'Just Sahel';

  static AppLocalizations of(BuildContext context) {
    final value = Localizations.of<AppLocalizations>(context, AppLocalizations);
    if (value != null) return value;
    final english = _englishCache ?? const <String, dynamic>{};
    return AppLocalizations(const Locale('en'), english, english);
  }

  /// Looks up a dotted key such as `propertyDetail.attributes.bedrooms`.
  ///
  /// [fallback] is the English copy the screen showed before localization; it
  /// is used when the locale files are not loaded (widget tests) or when the
  /// website has no key for the string.
  String t(String key, {String? fallback, Map<String, String>? params}) {
    final value =
        _lookup(_strings, key) ?? _lookup(_english, key) ?? fallback ?? key;
    return _interpolate(value, params);
  }

  /// Looks up copy that belongs to the app itself (not on the website),
  /// returning it in the active language.
  String app(String key, {Map<String, String>? params}) {
    final entry = appStrings[key];
    if (entry == null) return key;
    final value = entry[isArabic ? 'ar' : 'en'] ?? entry['en'] ?? key;
    return _interpolate(value, params);
  }

  /// Like [app], but returns [fallback] when the app has no key for it.
  String appOr(String key, String fallback) {
    return appStrings.containsKey(key) ? app(key) : fallback;
  }

  /// Plural lookup, following the locale files' `_one` / `_other` (and, for
  /// Arabic, `_zero` / `_two` / `_few` / `_many`) suffixes.
  String plural(String key, int count, {String? fallback}) {
    final suffixes = isArabic ? _arabicPluralSuffixes(count) : <String>[];
    if (!isArabic) suffixes.add(count == 1 ? '_one' : '_other');
    for (final suffix in suffixes) {
      final value = _lookup(_strings, '$key$suffix');
      if (value != null) return _interpolate(value, {'count': '$count'});
    }
    final english = _lookup(_english, '${key}_${count == 1 ? 'one' : 'other'}');
    if (english != null) return _interpolate(english, {'count': '$count'});
    return _interpolate(fallback ?? key, {'count': '$count'});
  }

  static List<String> _arabicPluralSuffixes(int count) {
    if (count == 0) return ['_zero', '_other'];
    if (count == 1) return ['_one', '_other'];
    if (count == 2) return ['_two', '_other'];
    final hundreds = count % 100;
    if (hundreds >= 3 && hundreds <= 10) return ['_few', '_other'];
    if (hundreds >= 11 && hundreds <= 99) return ['_many', '_other'];
    return ['_other'];
  }

  static String _interpolate(String value, Map<String, String>? params) {
    if (params == null || params.isEmpty) return value;
    var result = value;
    params.forEach((name, replacement) {
      result = result.replaceAll('{{$name}}', replacement);
    });
    return result;
  }

  static String? _lookup(Map<String, dynamic> data, String key) {
    dynamic node = data;
    for (final part in key.split('.')) {
      if (node is! Map) return null;
      node = node[part];
    }
    return node is String ? node : null;
  }
}

const List<LocalizationsDelegate<dynamic>> appLocalizationsDelegates = [
  AppLocalizations.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'en' || locale.languageCode == 'ar';

  @override
  Future<AppLocalizations> load(Locale locale) async {
    if (AppLocalizations._englishCache == null) {
      AppLocalizations._englishCache = await _loadAsset('assets/i18n/en.json');
    }
    if (AppLocalizations._arabicCache == null) {
      AppLocalizations._arabicCache = await _loadAsset('assets/i18n/ar.json');
    }
    final english = AppLocalizations._englishCache!;
    final arabic = AppLocalizations._arabicCache!;
    return AppLocalizations(
      locale,
      locale.languageCode == 'ar' ? arabic : english,
      english,
    );
  }

  static Future<Map<String, dynamic>> _loadAsset(String path) async {
    final raw = await rootBundle.loadString(path);
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
