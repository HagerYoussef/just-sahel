import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import 'login_screen.dart';
import '../../data/auth_repository.dart';
import '../../../../core/navigation/app_page_route.dart';
import '../../../../core/widgets/fade_in_up.dart';
import '../../../../core/network/api_failure.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  final _confirm = TextEditingController();
  final _phone = TextEditingController();
  final _age = TextEditingController();
  final _auth = AuthRepository();
  String? _gender;
  bool _agreed = false;
  bool _loading = false;
  String? _registeredEmail;
  late final TapGestureRecognizer _termsTap = TapGestureRecognizer()
    ..onTap = () => launchUrl(
          Uri.parse('https://justsahel.com/terms'),
          mode: LaunchMode.externalApplication,
        );
  late final TapGestureRecognizer _privacyTap = TapGestureRecognizer()
    ..onTap = () => launchUrl(
          Uri.parse('https://justsahel.com/privacy'),
          mode: LaunchMode.externalApplication,
        );

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    for (final controller in [_firstName, _lastName, _email, _password, _confirm, _phone, _age]) {
      controller.dispose();
    }
    _auth.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (_loading) return;
    if (_registeredEmail != null) {
      await _showVerification(_registeredEmail!);
      return;
    }
    final age = int.tryParse(_age.text.trim());
    final email = _email.text.trim();
    // The API requires an uppercase letter, a lowercase letter, a number and a
    // special character, so say which rule failed instead of a blanket
    // "check your details".
    if (_password.text.length < 8 ||
        !RegExp(r'[A-Z]').hasMatch(_password.text) ||
        !RegExp(r'[a-z]').hasMatch(_password.text) ||
        !RegExp(r'[0-9]').hasMatch(_password.text) ||
        !RegExp(r'[#?!@\$%^&*-]').hasMatch(_password.text)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          AppLocalizations.of(context).app('auth.passwordRule'),
        ),
      ));
      return;
    }
    if (_firstName.text.trim().length < 2 || _firstName.text.trim().length > 30 ||
        _lastName.text.trim().length < 2 || _lastName.text.trim().length > 30 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email) ||
        _password.text.length < 8 || _password.text != _confirm.text ||
        _phone.text.trim().isEmpty || age == null || age < 18 || age > 65 ||
        _gender == null || !_agreed) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(AppLocalizations.of(context).app('auth.checkDetails')),
      ));
      return;
    }
    setState(() => _loading = true);
    try {
      await _auth.register({
        'firstName': _firstName.text.trim(),
        'lastName': _lastName.text.trim(),
        'email': email,
        'password': _password.text,
        'confirmPassword': _confirm.text,
        'phoneNumber': _phone.text.trim(),
        'age': age,
        'gender': _gender,
      });
      if (!mounted) return;
      setState(() => _registeredEmail = email);
      await _showVerification(email);
    } on ApiException catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('auth.registerFailed')))));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showVerification(String email) async {
    final otp = TextEditingController();
    try {
      while (mounted) {
        final action = await showDialog<String>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(AppLocalizations.of(context).app('auth.verifyTitle')),
            content: TextField(controller: otp, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: AppLocalizations.of(context).app('auth.code'))),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(AppLocalizations.of(context).app('auth.later'))),
              TextButton(onPressed: () => Navigator.pop(dialogContext, 'resend'), child: Text(AppLocalizations.of(context).app('auth.resendCode'))),
              TextButton(onPressed: () => Navigator.pop(dialogContext, 'verify'), child: Text(AppLocalizations.of(context).app('auth.verify'))),
            ],
          ),
        );
        if (action == null || !mounted) return;
        try {
          if (action == 'resend') {
            await _auth.resendOtp(email);
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).app('auth.codeRequested'))));
            continue;
          }
          if (otp.text.trim().isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).app('auth.enterCode'))));
            continue;
          }
          final signedIn = await _auth.verifyEmail(email, otp.text.trim());
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(signedIn ? 'Email verified.' : AppLocalizations.of(context).app('auth.verified')),
          ));
          Navigator.pop(context, signedIn);
          return;
        } on ApiException catch (error) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
        } catch (error) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('auth.requestFailed')))));
        }
      }
    } finally {
      otp.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        child: Column(
          children: [
            FadeInUp(delay: 0, child: _buildHeroSection(context)),
            FadeInUp(delay: 140, child: _buildRegisterCanvas(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroSection(BuildContext context) {
    return Stack(
      children: [
        Container(
          height: 300,
          width: double.infinity,
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: CachedNetworkImageProvider(
                'https://lh3.googleusercontent.com/aida-public/AB6AXuAd-X_rkXfc1WX46c8iL61Znk6g1oNavDBIdybBREbKo4qYBj9kchO8jdJLUEqUMyAeCCet6-D4UYS8-7L09kOqh_s5ICbolstDVAIAizgJs5g8GvtD5I4gSG_Ag2-jNQm96sEBgz0iiFtVt6oyTUZPZIiKGE8pgDYpK2xX-AJYGvJVwogtHtqPlw4YCC0hUJbocWuNO5X33xgCL7Wsm4oYHVyajyzbdEaBs3TKFBtES6QAYvN7hKL_jTK04qK1E-aEsa7zhchCMIk',
              ),
              fit: BoxFit.cover,
            ),
          ),
        ),
        Container(
          height: 300,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFF150A04).withOpacity(0.4),
                const Color(0xFF150A04).withOpacity(0.1),
                AppColors.background,
              ],
              stops: const [0.0, 0.4, 0.95],
            ),
          ),
        ),
        Positioned(
          top: 60,
          left: 0,
          right: 0,
          child: Column(
            children: [
              Text(
                'JustSahel',
                style: AppFonts.notoSerif(
                  fontSize: 32,
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -1,
                  color: AppColors.onSurface,
                ),
              ),
              Text(
                AppLocalizations.of(context).app('auth.joinEyebrow').toUpperCase(),
                style: AppFonts.manrope(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                  color: AppColors.onSurface.withOpacity(0.6),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRegisterCanvas(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          Text(
            AppLocalizations.of(context).app('auth.createAccount').toUpperCase(),
            style: AppFonts.manrope(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
              color: const Color(0xFF711E20),
            ),
          ),
          const SizedBox(height: 8),
          RichText(
            text: TextSpan(
              style: AppFonts.cormorantGaramond(
                fontSize: 40,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF2C1113),
              ),
              children: [
                TextSpan(text: '${AppLocalizations.of(context).t('auth.register.title', fallback: 'Begin your')} '),
                TextSpan(
                  text: AppLocalizations.of(context).t('auth.register.titleEm', fallback: 'journey.'),
                  style: AppFonts.cormorantGaramond(
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w300,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(context).app('auth.applyBody'),
            style: AppFonts.manrope(
              fontSize: 14,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 32),
          Row(
            children: [
              Expanded(child: _buildField(AppLocalizations.of(context).t('auth.register.firstName', fallback: 'First Name').toUpperCase(), AppLocalizations.of(context).t('auth.register.firstNamePlaceholder', fallback: 'Omar'), icon: Icons.person_outline, controller: _firstName)),
              const SizedBox(width: 16),
              Expanded(child: _buildField(AppLocalizations.of(context).t('auth.register.lastName', fallback: 'Last Name').toUpperCase(), AppLocalizations.of(context).t('auth.register.lastNamePlaceholder', fallback: 'Zaki'), controller: _lastName)),
            ],
          ),
          const SizedBox(height: 20),
          _buildField(AppLocalizations.of(context).t('auth.login.email', fallback: 'Email Address').toUpperCase(), 'you@example.com', icon: Icons.mail_outline, controller: _email),
          const SizedBox(height: 20),
          _buildField(
            AppLocalizations.of(context).t('auth.login.password', fallback: 'Password').toUpperCase(),
            AppLocalizations.of(context).t('auth.register.passwordPlaceholder', fallback: 'At least 8 characters'),
            icon: Icons.lock_outline,
            obscure: _obscurePassword,
            controller: _password,
            suffix: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                size: 20,
                color: Colors.grey,
              ),
              tooltip: _obscurePassword
                  ? AppLocalizations.of(context).t('auth.login.showPassword', fallback: 'Show password')
                  : AppLocalizations.of(context).t('auth.login.hidePassword', fallback: 'Hide password'),
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
          const SizedBox(height: 20),
          _buildField(
            AppLocalizations.of(context).t('auth.register.confirmPassword', fallback: 'Confirm password').toUpperCase(),
            '••••••••',
            icon: Icons.lock_outline,
            obscure: _obscureConfirm,
            controller: _confirm,
            suffix: IconButton(
              icon: Icon(
                _obscureConfirm ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                size: 20,
                color: Colors.grey,
              ),
              tooltip: _obscureConfirm
                  ? AppLocalizations.of(context).t('auth.login.showPassword', fallback: 'Show password')
                  : AppLocalizations.of(context).t('auth.login.hidePassword', fallback: 'Hide password'),
              onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
            ),
          ),
          const SizedBox(height: 20),
          _buildField(AppLocalizations.of(context).t('auth.register.phone', fallback: 'Phone number').toUpperCase(), '01XXXXXXXXX', controller: _phone),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: _buildField(AppLocalizations.of(context).t('auth.register.age', fallback: 'Age').toUpperCase(), '25', controller: _age)),
              const SizedBox(width: 16),
              Expanded(child: _buildDropdownField(AppLocalizations.of(context).t('auth.register.gender', fallback: 'Gender').toUpperCase(), AppLocalizations.of(context).t('auth.register.selectGender', fallback: 'Select'))),
            ],
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F9FC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.withOpacity(0.1)),
            ),
            child: Row(
              children: [
                Checkbox(
                  value: _agreed,
                  onChanged: (value) => setState(() => _agreed = value ?? false),
                  activeColor: const Color(0xFF711E20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: AppFonts.manrope(fontSize: 11, color: const Color(0xFF2C1113)),
                      children: [
                        const TextSpan(text: 'I agree to the '),
                        TextSpan(
                          text: AppLocalizations.of(context).t('auth.register.termsService', fallback: 'Terms of Service'),
                          style: AppFonts.manrope(
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF711E20),
                            decoration: TextDecoration.underline,
                          ),
                          recognizer: _termsTap,
                        ),
                        const TextSpan(text: ' and '),
                        TextSpan(
                          text: AppLocalizations.of(context).t('auth.register.privacyPolicy', fallback: 'Privacy Policy'),
                          style: AppFonts.manrope(
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF711E20),
                            decoration: TextDecoration.underline,
                          ),
                          recognizer: _privacyTap,
                        ),
                        const TextSpan(text: '.'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _loading ? null : _register,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF711E20),
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(100),
                ),
                elevation: 0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _registeredEmail == null ? 'JOIN JUSTSAHEL' : 'VERIFY EMAIL',
                    style: AppFonts.manrope(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward, size: 16, color: Colors.white),
                ],
              ),
            ),
          ),
          const SizedBox(height: 32),
          Center(
            child: GestureDetector(
              onTap: () => Navigator.pushReplacement(
                context,
                AppPageRoute(builder: (context) => const LoginScreen()),
              ),
              child: RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text:
                          '${AppLocalizations.of(context).t('auth.register.haveAccount', fallback: 'Already have an account?')} ',
                      style: AppFonts.manrope(
                        fontSize: 13,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    TextSpan(
                      text: 'Sign In',
                      style: AppFonts.manrope(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF711E20),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildField(String label, String hint, {IconData? icon, bool obscure = false, Widget? suffix, TextEditingController? controller}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppFonts.manrope(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
            color: const Color(0xFF2C1113),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.withOpacity(0.2)),
          ),
          child: TextField(
            controller: controller,
            obscureText: obscure,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: AppFonts.manrope(fontSize: 13, color: Colors.grey[400]),
              prefixIcon: icon != null ? Icon(icon, size: 20, color: Colors.grey[400]) : null,
              suffixIcon: suffix,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownField(String label, String hint) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppFonts.manrope(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
            color: const Color(0xFF2C1113),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.withOpacity(0.2)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              hint: Text(hint, style: AppFonts.manrope(fontSize: 13, color: Colors.grey[400])),
              icon: const Icon(Icons.keyboard_arrow_down, size: 20, color: Colors.black),
              value: _gender,
              items: [
                DropdownMenuItem(value: 'male', child: Text(AppLocalizations.of(context).t('auth.register.male', fallback: 'Male'))),
                DropdownMenuItem(value: 'female', child: Text(AppLocalizations.of(context).t('auth.register.female', fallback: 'Female'))),
              ],
              onChanged: (val) => setState(() => _gender = val),
            ),
          ),
        ),
      ],
    );
  }
}
