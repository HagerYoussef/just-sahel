import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_fonts.dart';
import 'package:project_2/features/auth/presentation/pages/register_screen.dart';
import 'package:project_2/l10n/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/auth_repository.dart';
import '../../../../core/navigation/app_page_route.dart';
import '../../../../core/widgets/fade_in_up.dart';
import '../../../../core/network/api_failure.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscurePassword = true;
  final _auth = AuthRepository();
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _auth.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_loading) return;
    final email = _email.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email) ||
        _password.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).app('auth.enterCredentials'))),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      await _auth.login(email, _password.text);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('auth.signInFailed')))),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resetPassword() async {
    final emailController = TextEditingController(text: _email.text.trim());
    final otpController = TextEditingController();
    final newPasswordController = TextEditingController();
    try {
      final email = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(AppLocalizations.of(context).app('auth.resetTitle')),
          content: TextField(
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(labelText: AppLocalizations.of(context).app('auth.email')),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(dialogContext, emailController.text.trim()), child: Text(AppLocalizations.of(context).app('auth.sendCode'))),
          ],
        ),
      );
      if (!mounted || email == null) return;
      if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).app('auth.invalidEmail'))));
        return;
      }
      await _auth.forgotPassword(email);
      if (!mounted) return;
      while (mounted) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(AppLocalizations.of(context).app('auth.chooseNewPassword')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: otpController, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: AppLocalizations.of(context).app('auth.code'))),
                TextField(controller: newPasswordController, obscureText: true, decoration: InputDecoration(labelText: AppLocalizations.of(context).app('auth.newPassword'))),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
              TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Reset password')),
            ],
          ),
        );
        if (!mounted || confirmed != true) return;
        if (otpController.text.trim().isEmpty || newPasswordController.text.length < 8) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).app('auth.codeAndPassword'))));
          continue;
        }
        try {
          await _auth.resetPassword(email, otpController.text.trim(), newPasswordController.text);
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).app('auth.resetDone'))));
          return;
        } on ApiException catch (error) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
        } catch (error) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('auth.resetFailed')))));
        }
      }
    } on ApiException catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('auth.codeFailed')))));
    } finally {
      emailController.dispose();
      otpController.dispose();
      newPasswordController.dispose();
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
            FadeInUp(delay: 140, child: _buildLoginCanvas(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroSection(BuildContext context) {
    return Stack(
      children: [
        Container(
          height: 397,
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
          height: 397,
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
          top: 80,
          left: 0,
          right: 0,
          child: Column(
            children: [
              Text(
                AppLocalizations.of(context).appTitle,
                style: AppFonts.notoSerif(
                  fontSize: 40,
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -2,
                  color: AppColors.onSurface, // The HTML uses on-primary-fixed but I'll stick to a visible color
                ),
              ),
              Text(
                AppLocalizations.of(context).t('hero.eyebrow', fallback: 'The Curated Sanctuary').toUpperCase(),
                style: AppFonts.manrope(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2.5,
                  color: AppColors.onSurface.withOpacity(0.6),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLoginCanvas(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          Text(
            AppLocalizations.of(context).t('auth.login.eyebrow', fallback: 'Sign In').toUpperCase(),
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
                TextSpan(text: '${AppLocalizations.of(context).t('auth.login.title', fallback: 'Welcome')} '),
                TextSpan(
                  text: AppLocalizations.of(context).t('auth.login.titleEm', fallback: 'back.'),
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
            AppLocalizations.of(context).t('auth.login.description', fallback: 'Access your private collections and upcoming stays.'),
            style: AppFonts.manrope(
              fontSize: 14,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 48),
          // Email Field
          _buildField(
            AppLocalizations.of(context).t('auth.login.email', fallback: 'Email Address').toUpperCase(),
            'you@example.com',
            icon: Icons.mail_outline,
            controller: _email,
          ),
          const SizedBox(height: 20),
          // Password Field
          _buildField(
            AppLocalizations.of(context).t('auth.login.password', fallback: 'Password').toUpperCase(),
            '••••••••',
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
            trailingLabel: AppLocalizations.of(context).t('auth.login.forgot', fallback: 'Forgot password?'),
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _loading ? null : _login,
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
                    AppLocalizations.of(context)
                        .t('auth.login.submit', fallback: 'Sign In')
                        .toUpperCase(),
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
          GestureDetector(
            onTap: () async {
              final signedIn = await Navigator.push<bool>(
                context,
                AppPageRoute(
                  builder: (context) => const RegisterScreen(),
                ),
              );
              if (context.mounted && signedIn == true) Navigator.pop(context, true);
            },
            child: Center(
              child: RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text:
                          '${AppLocalizations.of(context).t('auth.login.newHere', fallback: 'New to JustSahel?')} ',
                      style: AppFonts.manrope(
                        fontSize: 13,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    TextSpan(
                      text: AppLocalizations.of(context).app('login.applyMembership'),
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

  Widget _buildField(String label, String hint, {IconData? icon, bool obscure = false, Widget? suffix, String? trailingLabel, TextEditingController? controller}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
            if (trailingLabel != null)
              GestureDetector(
                onTap: _resetPassword,
                child: Text(
                  trailingLabel,
                  style: AppFonts.manrope(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
          ],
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
}
