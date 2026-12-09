import 'package:flutter/widgets.dart';
import 'package:project_2/l10n/app_localizations.dart';

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this)!;
}
