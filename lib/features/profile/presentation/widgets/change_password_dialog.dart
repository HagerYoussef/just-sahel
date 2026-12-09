import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../l10n/app_localizations.dart';

/// What the dialog collected, ready to send to the API.
class PasswordChange {
  const PasswordChange({required this.current, required this.next});

  final String current;
  final String next;
}

/// Collects the current and new password. It checks the rule the API enforces
/// before anything is sent: at least eight characters with an upper case
/// letter, a lower case letter, a number and one of [#?!@$%^&*-].
///
/// It returns null when the person cancels, so the caller only makes a request
/// for a filled-in form.
class ChangePasswordDialog extends StatefulWidget {
  const ChangePasswordDialog({super.key});

  static Future<PasswordChange?> show(BuildContext context) {
    return showDialog<PasswordChange>(
      context: context,
      builder: (_) => const ChangePasswordDialog(),
    );
  }

  @override
  State<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<ChangePasswordDialog> {
  static final RegExp _rule =
      RegExp(r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[#?!@$%^&*-]).{8,}$');

  final TextEditingController _current = TextEditingController();
  final TextEditingController _next = TextEditingController();
  final TextEditingController _repeat = TextEditingController();
  bool _show = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _repeat.dispose();
    super.dispose();
  }

  void _submit() {
    if (_current.text.isEmpty) {
      setState(() => _error = 'Enter the password you use now.');
      return;
    }
    if (!_rule.hasMatch(_next.text)) {
      setState(() => _error = 'The new password needs 8 characters, an upper case '
          'letter, a lower case letter, a number and a symbol from #?!@\$%^&*-.');
      return;
    }
    if (_next.text != _repeat.text) {
      setState(() => _error = 'The two new passwords do not match.');
      return;
    }
    Navigator.of(context).pop(PasswordChange(current: _current.text, next: _next.text));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        AppLocalizations.of(context).app('profile.changePasswordTitle'),
        style: AppFonts.cormorantGaramond(
          fontSize: 23,
          fontWeight: FontWeight.bold,
          color: AppColors.primary,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _current,
              obscureText: !_show,
              decoration: InputDecoration(
                  labelText: AppLocalizations.of(context).app('profile.currentPassword')),
            ),
            SizedBox(height: 12),
            TextField(
              controller: _next,
              obscureText: !_show,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: InputDecoration(
                labelText: AppLocalizations.of(context).app('profile.newPassword'),
                helperText: AppLocalizations.of(context).app('profile.passwordRule'),
                helperMaxLines: 2,
              ),
            ),
            SizedBox(height: 12),
            TextField(
              controller: _repeat,
              obscureText: !_show,
              decoration: InputDecoration(
                  labelText: AppLocalizations.of(context).app('profile.repeatPassword')),
            ),
            SizedBox(height: 4),
            TextButton.icon(
              onPressed: () => setState(() => _show = !_show),
              icon: Icon(
                _show ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                size: 16,
                color: AppColors.onSurfaceVariant,
              ),
              label: Text(
                _show
                    ? AppLocalizations.of(context).app('profile.hidePasswords')
                    : AppLocalizations.of(context).app('profile.showPasswords'),
                style: AppFonts.manrope(fontSize: 11, color: AppColors.onSurfaceVariant),
              ),
            ),
            if (_error != null) ...[
              SizedBox(height: 6),
              Text(
                _error!,
                style: AppFonts.manrope(fontSize: 11.5, height: 1.4, color: AppColors.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            AppLocalizations.of(context).app('profile.cancel').toUpperCase(),
            style: AppFonts.manrope(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: _submit,
          style: ElevatedButton.styleFrom(minimumSize: Size(112, 44)),
          child: Text(
            AppLocalizations.of(context).app('profile.saveShort').toUpperCase(),
            style: AppFonts.manrope(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
              color: AppColors.onPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
