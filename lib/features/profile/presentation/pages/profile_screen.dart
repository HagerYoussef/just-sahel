import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/user_identity.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../features/home/presentation/pages/booking_history_screen.dart';
import '../../../../features/owner_dashboard/presentation/pages/owner_dashboard_screen.dart';
import 'user_dashboard_screen.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/presentation/pages/login_screen.dart';
import '../../../../core/navigation/app_page_route.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../l10n/locale_controller.dart';
import '../../../sale/presentation/pages/new_sale_listing_screen.dart';
import '../../../../core/network/api_failure.dart';
import '../../../../core/ui/app_error_view.dart';
import '../../../../core/ui/app_empty_state.dart';
import '../../../../core/ui/app_skeleton.dart';
import '../widgets/change_password_dialog.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _auth = AuthRepository();
  late Future<Map<String, dynamic>?> _user;
  bool _editing = false;
  bool _uploadingAvatar = false;
  bool _deletingAccount = false;

  @override
  void initState() {
    super.initState();
    _user = _auth.currentUser();
  }

  @override
  void dispose() {
    _auth.dispose();
    super.dispose();
  }

  void _reload() => setState(() => _user = _auth.currentUser());

  Future<void> _editName(Map<String, dynamic> user) async {
    if (_editing) return;
    _editing = true;
    final first = TextEditingController(text: user['firstName'] is String ? user['firstName'] as String : '');
    final last = TextEditingController(text: user['lastName'] is String ? user['lastName'] as String : '');
    try {
      final save = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(AppLocalizations.of(context).app('profile.editProfile')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: first, decoration: InputDecoration(labelText: AppLocalizations.of(context).app('profile.firstNameLabel'))),
              TextField(controller: last, decoration: InputDecoration(labelText: AppLocalizations.of(context).app('profile.lastNameLabel'))),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(AppLocalizations.of(context).app('profile.cancel'))),
            TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(AppLocalizations.of(context).app('profile.saveShort'))),
          ],
        ),
      );
      if (save != true || !mounted) return;
      final firstName = first.text.trim();
      final lastName = last.text.trim();
      if (firstName.length < 2 || firstName.length > 30 ||
          lastName.length < 2 || lastName.length > 30) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).app('profile.nameRule'))),
        );
        return;
      }
      await _auth.updateName(firstName, lastName);
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).app('profile.updated'))));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('profile.updateFailed')))),
        );
      }
    } finally {
      first.dispose();
      last.dispose();
      _editing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF2C1113)),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          AppLocalizations.of(context).t('nav.profile', fallback: 'Profile'),
          style: AppFonts.cormorantGaramond(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF2C1113),
          ),
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _user,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const AppSkeletonRows(
              count: 4,
              height: 76,
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            );
          }
          if (snapshot.hasError) {
            return Center(
              child: AppErrorView(
                message: describeError(snapshot.error!, fallback: AppLocalizations.of(context).app('profile.loadFailed')),
                onRetry: _reload,
              ),
            );
          }
          final user = snapshot.data;
          if (user == null) {
            return Center(
              child: AppEmptyState(
                icon: Icons.person_outline,
                title: AppLocalizations.of(context).app('profile.notSignedIn'),
                message: AppLocalizations.of(context).app('profile.notSignedInBody'),
                actionLabel: AppLocalizations.of(context).t('profile.signIn', fallback: 'Sign in'),
                onAction: () async {
                  await Navigator.push(context, AppPageRoute(builder: (_) => const LoginScreen()));
                  if (mounted) _reload();
                },
              ),
            );
          }
          return SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              _buildProfileHeader(user),
              const SizedBox(height: 40),
              _buildDashboardSection(context),
              const SizedBox(height: 16),
              _buildOwnerDashboardSection(context),
              const SizedBox(height: 32),
              _buildBookingHistorySection(context),
              const SizedBox(height: 16),
              _buildSellHomeSection(context),
              const SizedBox(height: 32),
              _buildSettingsSection(context),
              const SizedBox(height: 48),
            ],
          ),
        ),
          );
        },
      ),
    );
  }

  Widget _buildProfileHeader(Map<String, dynamic> user) {
    final name = userDisplayName(user);
    final initials = userInitials(user);
    final picture = user['profilePicture'];
    final imageUrl = picture is String && picture.isNotEmpty
        ? Uri.parse('https://justsahel.com/api/').resolve(picture.replaceFirst(RegExp(r'^/+'), '')).toString()
        : null;
    return Row(
      children: [
        GestureDetector(
          onTap: _uploadingAvatar ? null : _pickAvatar,
          child: Stack(
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFF1D6A7), width: 2),
                ),
                child: ClipOval(
                  child: _uploadingAvatar
                      ? const ColoredBox(
                          color: Color(0xFFF7DED0),
                          child: Center(
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        )
                      : imageUrl == null
                          ? Text(
                              initials,
                              style: AppFonts.manrope(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF711E20),
                              ),
                            )
                          : CachedNetworkImage(
                              imageUrl: imageUrl,
                              fit: BoxFit.cover,
                              width: 80,
                              height: 80,
                              errorWidget: (_, __, ___) => Text(
                                initials,
                                style: AppFonts.manrope(
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF711E20),
                                ),
                              ),
                            ),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: const Color(0xFF711E20),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.6),
                  ),
                  child: const Icon(Icons.photo_camera_outlined, size: 13, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name.isEmpty ? AppLocalizations.of(context).app('profile.member') : name,
                style: AppFonts.cormorantGaramond(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF2C1113),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                user['email'] is String ? user['email'] as String : '',
                style: AppFonts.manrope(
                  fontSize: 13,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF711E20).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  (user['role'] is String ? user['role'] as String : 'member').toUpperCase(),
                  style: AppFonts.manrope(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                    color: const Color(0xFF711E20),
                  ),
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => _editName(user),
          icon: const Icon(Icons.edit_outlined, color: Color(0xFF711E20)),
        ),
      ],
    );
  }

  Widget _buildDashboardSection(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          AppPageRoute(
            builder: (context) => const UserDashboardScreen(),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFFDFBF7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFF1D6A7).withOpacity(0.5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF711E20).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.dashboard_outlined, color: Color(0xFF711E20), size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).app('profile.myDashboard'),
                    style: AppFonts.manrope(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF2C1113),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppLocalizations.of(context).app('profile.myDashboardSub'),
                    style: AppFonts.manrope(
                      fontSize: 12,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, size: 16, color: Color(0xFF711E20)),
          ],
        ),
      ),
    );
  }

  Widget _buildOwnerDashboardSection(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          AppPageRoute(
            builder: (context) => const OwnerDashboardScreen(),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFFDFBF7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFF1D6A7).withOpacity(0.5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF711E20).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.home_work_outlined, color: Color(0xFF711E20), size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).app('profile.ownerDashboard'),
                    style: AppFonts.manrope(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF2C1113),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppLocalizations.of(context).app('profile.ownerDashboardSub'),
                    style: AppFonts.manrope(
                      fontSize: 12,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, size: 16, color: Color(0xFF711E20)),
          ],
        ),
      ),
    );
  }

  Widget _buildSellHomeSection(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          AppPageRoute(
            builder: (context) => const NewSaleListingScreen(),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFFDFBF7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFF1D6A7).withOpacity(0.5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF711E20).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.sell_outlined, color: Color(0xFF711E20), size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).app('profile.sellHome'),
                    style: AppFonts.manrope(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF2C1113),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppLocalizations.of(context).app('profile.sellHomeSub'),
                    style: AppFonts.manrope(
                      fontSize: 12,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, size: 16, color: Color(0xFF711E20)),
          ],
        ),
      ),
    );
  }

  Widget _buildBookingHistorySection(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          AppPageRoute(
            builder: (context) => const BookingHistoryScreen(),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFFDFBF7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFF1D6A7).withOpacity(0.5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF711E20).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.history, color: Color(0xFF711E20), size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).app('profile.bookingHistory'),
                    style: AppFonts.manrope(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF2C1113),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppLocalizations.of(context).app('profile.bookingHistorySub'),
                    style: AppFonts.manrope(
                      fontSize: 12,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, size: 16, color: Color(0xFF711E20)),
          ],
        ),
      ),
    );
  }

  /// Picks a photo and sends it to the API. The web accepts PNG, JPEG and
  /// WebP up to 10 MB, so the same limits are checked here before the upload.
  Future<void> _pickAvatar() async {
    if (_uploadingAvatar) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 90,
      );
      if (picked == null || !mounted) return;
      final name = picked.name.toLowerCase();
      final allowed = name.endsWith('.jpg') ||
          name.endsWith('.jpeg') ||
          name.endsWith('.png') ||
          name.endsWith('.webp');
      if (!allowed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).app('profile.photoType'))),
        );
        return;
      }
      final bytes = await picked.length();
      if (bytes > 10 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).app('profile.photoTooBig'))),
        );
        return;
      }
      setState(() => _uploadingAvatar = true);
      await _auth.uploadAvatar(picked.path);
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).app('profile.photoUpdated'))),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('profile.photoFailed')))),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _changePassword() async {
    final change = await ChangePasswordDialog.show(context);
    if (change == null || !mounted) return;
    try {
      await _auth.changePassword(currentPassword: change.current, newPassword: change.next);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).app('profile.passwordChanged'))),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('profile.passwordFailed')))),
      );
    }
  }

  Widget _buildSettingsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppLocalizations.of(context).app('profile.accountSettings'),
          style: AppFonts.manrope(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 2,
            color: AppColors.onSurfaceVariant.withOpacity(0.6),
          ),
        ),
        const SizedBox(height: 16),
        _buildSettingsTile(
          icon: Icons.lock_outline,
          title: AppLocalizations.of(context)
              .t('profile.passwordTitle', fallback: 'Change password'),
          subtitle: AppLocalizations.of(context).app('profile.changePasswordSub'),
          onTap: _changePassword,
        ),
        const Divider(height: 1, color: Color(0xFFF0EBE6)),
        _buildSettingsTile(
          icon: Icons.language,
          title: AppLocalizations.of(context)
              .t('profile.language', fallback: 'Change Language'),
          subtitle: localeController.isArabic ? 'العربية' : 'English',
          onTap: () => _pickLanguage(context),
        ),
        const Divider(height: 1, color: Color(0xFFF0EBE6)),
        _buildSettingsTile(
          icon: Icons.support_agent,
          title: AppLocalizations.of(context).app('profile.contactUs'),
          subtitle: AppLocalizations.of(context).app('profile.contactUsSub'),
          onTap: _openContactUs,
        ),
        const Divider(height: 1, color: Color(0xFFF0EBE6)),
        _buildSettingsTile(
          icon: Icons.description_outlined,
          title: AppLocalizations.of(context).app('profile.terms'),
          subtitle: 'justsahel.com/terms',
          onTap: () => _launchExternal(
            Uri.parse('https://justsahel.com/terms'),
            'profile.privacyOpenError',
          ),
        ),
        const Divider(height: 1, color: Color(0xFFF0EBE6)),
        _buildSettingsTile(
          icon: Icons.privacy_tip_outlined,
          title: AppLocalizations.of(context).app('profile.privacy'),
          subtitle: AppLocalizations.of(context).app('profile.privacySub'),
          onTap: _openPrivacyPolicy,
        ),
        const SizedBox(height: 32),
        Center(
          child: TextButton.icon(
            onPressed: () async {
              try {
                await _auth.logout();
                if (mounted) _reload();
              } catch (error) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('profile.signOutFailed')))),
                );
              }
            },
            icon: const Icon(Icons.logout, color: Color(0xFF711E20)),
            label: Text(
              AppLocalizations.of(context)
                  .t('profile.logout', fallback: 'Sign out'),
              style: AppFonts.manrope(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF711E20),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton.icon(
            onPressed: _deletingAccount ? null : _deleteAccount,
            icon: _deletingAccount
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.delete_forever_outlined,
                    color: Color(0xFF8A6A63)),
            label: Text(
              AppLocalizations.of(context)
                  .t('profile.deleteAccount', fallback: 'Delete account'),
              style: AppFonts.manrope(
                fontSize: 13,
                color: const Color(0xFF8A6A63),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _launchExternal(Uri uri, String errorKey) async {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).app(errorKey)),
        ),
      );
    }
  }

  Future<void> _openPrivacyPolicy() => _launchExternal(
        Uri.parse('https://justsahel.com/privacy'),
        'profile.privacyOpenError',
      );

  Future<void> _openContactUs() async {
    final l10n = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFFFDFBF7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.app('profile.contactUs').toUpperCase(),
                  style: AppFonts.manrope(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2,
                    color: AppColors.onSurfaceVariant.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.mail_outline, color: Color(0xFF711E20)),
                  title: Text(l10n.app('profile.contactEmail')),
                  subtitle: const Text('hello@justsahel.com'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _launchExternal(
                      Uri.parse('mailto:hello@justsahel.com'),
                      'profile.contactOpenError',
                    );
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.phone_outlined, color: Color(0xFF711E20)),
                  title: Text(l10n.app('profile.contactPhone')),
                  subtitle: const Text('+20 100 240 0000'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _launchExternal(
                      Uri.parse('tel:+201002400000'),
                      'profile.contactOpenError',
                    );
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.chat_outlined, color: Color(0xFF711E20)),
                  title: Text(l10n.app('profile.contactWhatsapp')),
                  subtitle: const Text('WhatsApp'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _launchExternal(
                      Uri.parse('https://wa.me/201002400000'),
                      'profile.contactOpenError',
                    );
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.open_in_new, color: Color(0xFF711E20)),
                  title: Text(l10n.app('profile.contactWeb')),
                  subtitle: const Text('justsahel.com/contact'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _launchExternal(
                      Uri.parse('https://justsahel.com/contact'),
                      'profile.contactOpenError',
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _deleteAccount() async {
    final l10n = AppLocalizations.of(context);
    final typed = TextEditingController();
    var canDelete = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFFFDFBF7),
          title: Text(
            l10n.t('profile.deleteTitle', fallback: 'Delete account'),
            style: AppFonts.cormorantGaramond(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF711E20),
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.t(
                  'profile.deleteHint',
                  fallback:
                      'This permanently deletes your account and cannot be undone. Type DELETE to confirm.',
                ),
                style: AppFonts.manrope(
                  fontSize: 14,
                  color: const Color(0xFF4A4A4A),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: typed,
                textCapitalization: TextCapitalization.characters,
                onChanged: (value) => setDialogState(
                  () => canDelete = value.trim().toUpperCase() == 'DELETE',
                ),
                decoration: InputDecoration(
                  hintText: l10n.t(
                    'profile.deleteConfirmLabel',
                    fallback: 'Type DELETE to confirm',
                  ),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(AppLocalizations.of(context).app('profile.cancel')),
            ),
            TextButton(
              onPressed:
                  canDelete ? () => Navigator.of(dialogContext).pop(true) : null,
              child: Text(
                l10n.t('profile.deleteConfirm', fallback: 'Delete account'),
                style: AppFonts.manrope(
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFB3261E),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    typed.dispose();
    if (confirmed != true || !mounted) return;
    setState(() => _deletingAccount = true);
    try {
      await _auth.deleteAccount();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.t(
              'profile.deleteSuccess',
              fallback: 'Your account has been deleted',
            ),
          ),
        ),
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiException
                ? error.message
                : l10n.t('profile.deleteError',
                    fallback: 'Could not delete account'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _deletingAccount = false);
    }
  }

  Future<void> _pickLanguage(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFFFDFBF7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.t('common.localized.groupLabel',
                      fallback: 'Content language'),
                  style: AppFonts.manrope(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2,
                    color: AppColors.onSurfaceVariant.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 8),
                _buildLanguageOption('en', 'English'),
                _buildLanguageOption('ar', 'العربية'),
              ],
            ),
          ),
        );
      },
    );
    if (selected != null) {
      await localeController.setLanguage(selected);
    }
  }

  Widget _buildLanguageOption(String code, String label) {
    final selected = localeController.locale.languageCode == code;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        label,
        style: AppFonts.manrope(
          fontSize: 16,
          fontWeight: selected ? FontWeight.bold : FontWeight.w500,
          color: const Color(0xFF2C1113),
        ),
      ),
      trailing: selected
          ? const Icon(Icons.check_circle, color: Color(0xFF711E20))
          : null,
      onTap: () => Navigator.of(context).pop(code),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFF0EBE6)),
              ),
              child: Icon(icon, color: const Color(0xFF2C1113), size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppFonts.manrope(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF2C1113),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppFonts.manrope(
                      fontSize: 12,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, size: 14, color: Color(0xFFDCC0BE)),
          ],
        ),
      ),
    );
  }
}
