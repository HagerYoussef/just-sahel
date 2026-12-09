import 'package:flutter/material.dart';

import '../../l10n/locale_controller.dart';

class AppFonts {
  /// Arabic gets the website's Arabic faces; English keeps Aeonik and
  /// The Seasons.
  static String get sansFamily =>
      localeController.isArabic ? 'ArabicSans' : 'Aeonik';
  static String get displayFamily =>
      localeController.isArabic ? 'ArabicDisplay' : 'TheSeasons';

  static TextStyle cormorantGaramond({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    TextDecoration? decoration,
  }) {
    return TextStyle(
      fontFamily: displayFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      fontStyle: fontStyle,
      letterSpacing: localeController.isArabic ? 0 : letterSpacing,
      height: height,
      decoration: decoration,
    );
  }

  static TextStyle manrope({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    TextDecoration? decoration,
  }) {
    return TextStyle(
      fontFamily: sansFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      fontStyle: fontStyle,
      letterSpacing: localeController.isArabic ? 0 : letterSpacing,
      height: height,
      decoration: decoration,
    );
  }

  // Aliases for previously used fonts to maintain the new design consistency
  static TextStyle montserrat({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    TextDecoration? decoration,
  }) {
    return manrope(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      fontStyle: fontStyle,
      letterSpacing: localeController.isArabic ? 0 : letterSpacing,
      height: height,
      decoration: decoration,
    );
  }

  static TextStyle notoSerif({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    TextDecoration? decoration,
  }) {
    return cormorantGaramond(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      fontStyle: fontStyle,
      letterSpacing: localeController.isArabic ? 0 : letterSpacing,
      height: height,
      decoration: decoration,
    );
  }
}
