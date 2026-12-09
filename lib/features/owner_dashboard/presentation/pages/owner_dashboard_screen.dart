import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/user_identity.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../core/theme/app_fonts.dart';
import 'add_property_screen.dart';
import '../../../../core/navigation/app_page_route.dart';
import '../../../../core/widgets/fade_in_up.dart';
import '../../../auth/data/auth_repository.dart';
import '../../data/owner_repository.dart';
import 'wallet_screen.dart';
import '../../../sale/data/sale_listings_repository.dart';
import '../../../sale/presentation/pages/sale_listing_detail_screen.dart';
import '../../../../core/ui/app_empty_state.dart';
import '../../../../core/ui/app_error_view.dart';
import '../../../../core/ui/app_skeleton.dart';
import '../../../../core/ui/press_scale.dart';
import '../../../sale/presentation/pages/new_sale_listing_screen.dart';
import '../../../../core/network/api_failure.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({
    Key? key,
    this.repository,
    this.saleRepository,
    this.initialTab = 2,
  }) : super(key: key);

  /// Lets a test supply canned data instead of calling the API.
  final OwnerRepository? repository;

  /// Lets a test supply the seller's sale listings instead of calling the API.
  final SaleListingsRepository? saleRepository;

  /// 0: Listings, 1: Calendar, 2: Bookings, 3: For sale.
  final int initialTab;

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  late int _selectedTabIndex = widget.initialTab;
  String _selectedBookingFilter = 'ALL';

  final List<String> _bookingFilters = ['ALL', 'PENDING', 'APPROVED', 'REJECTED', 'CANCELLED'];

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  late final OwnerRepository _repository;
  late final SaleListingsRepository _saleRepository;
  final TextEditingController _listingSearch = TextEditingController();

  Future<List<SaleListing>>? _saleListings;
  Future<Map<String, dynamic>>? _saleStats;

  List<Map<String, dynamic>> _bookings = const [];
  List<Map<String, dynamic>> _properties = const [];
  List<Map<String, dynamic>> _withdrawals = const [];
  Map<String, dynamic> _user = const {};

  /// The signed-in owner's real name, taken from `/users/me`.
  String get _ownerName {
    final name = userDisplayName(_user);
    return name;
  }

  String get _ownerInitials => userInitials(_user);
  bool _loading = true;
  String? _error;
  String _listingQuery = '';
  String? _busyBookingId;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? OwnerRepository();
    _saleRepository = widget.saleRepository ?? SaleListingsRepository();
    if (_selectedTabIndex == 3) {
      _saleListings = _saleRepository.mine();
      _saleStats = _saleRepository.myStats();
    }
    _load();
  }

  @override
  void dispose() {
    _listingSearch.dispose();
    _repository.dispose();
    _saleRepository.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final results = await Future.wait<dynamic>([
        _repository.incomingBookings(),
        _repository.myProperties(),
        _repository.currentUser(),
        _repository.myWithdrawals(),
      ]);
      if (!mounted) return;
      setState(() {
        _bookings = results[0] as List<Map<String, dynamic>>;
        _properties = results[1] as List<Map<String, dynamic>>;
        _user = results[2] as Map<String, dynamic>;
        _withdrawals = results[3] as List<Map<String, dynamic>>;
        _loading = false;
        _error = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = describeError(error, fallback: AppLocalizations.of(context).app('owner.loadDashError'));
      });
    }
  }

  String _localized(Object? value) {
    if (value is Map && value['en'] is String) return value['en'] as String;
    if (value is String) return value;
    return '';
  }

  String _idOf(Map<String, dynamic> item) {
    final id = item['id'] ?? item['_id'];
    return id is String ? id : '';
  }

  String _propertyTitle(Object? property) {
    if (property is Map) {
      final title = _localized(property['title']);
      if (title.isNotEmpty) return title;
    }
    return AppLocalizations.of(context).app('owner.yourProperty');
  }

  String _guestName(Map<String, dynamic> booking) {
    final user = booking['userId'];
    if (user is Map) {
      final name = [user['firstName'], user['lastName']]
          .whereType<String>()
          .where((part) => part.trim().isNotEmpty)
          .join(' ')
          .trim();
      if (name.isNotEmpty) return name;
      final email = user['email'];
      if (email is String && email.isNotEmpty) return email;
    }
    final guest = booking['guestName'];
    if (guest is String && guest.isNotEmpty) return guest;
    return AppLocalizations.of(context).app('owner.guest');
  }

  String _date(Object? value) {
    if (value is! String || value.isEmpty) return '—';
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return value.length >= 10 ? value.substring(0, 10) : value;
    final local = parsed.toLocal();
    return '${_months[local.month - 1]} ${local.day}, ${local.year}';
  }

  String _money(num value) {
    final rounded = value.round();
    final digits = rounded.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return 'EGP ${rounded < 0 ? '-' : ''}$buffer';
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'APPROVED':
      case 'PAID':
        return Colors.green;
      case 'PENDING':
        return Colors.orange;
      case 'REJECTED':
        return AppColors.error;
      default:
        return AppColors.outline;
    }
  }

  num get _pendingWithdrawals => _withdrawals
      .where((withdrawal) => withdrawal['status'] == 'PENDING')
      .fold<num>(0, (sum, withdrawal) => sum + ((withdrawal['amount'] as num?) ?? 0));

  num get _availableBalance {
    final balance = _user['balance'];
    final total = balance is num ? balance : 0;
    final available = total - _pendingWithdrawals;
    return available < 0 ? 0 : available;
  }

  int _propertyCount(String status) {
    if (status == 'TOTAL') return _properties.length;
    return _properties.where((property) => property['status'] == status).length;
  }

  List<Map<String, dynamic>> get _filteredBookings {
    if (_selectedBookingFilter == 'ALL') return _bookings;
    return _bookings.where((booking) => booking['status'] == _selectedBookingFilter).toList();
  }

  List<Map<String, dynamic>> get _filteredProperties {
    final query = _listingQuery.trim().toLowerCase();
    if (query.isEmpty) return _properties;
    return _properties.where((property) {
      final title = _localized(property['title']).toLowerCase();
      final compound = _localized(property['compound']).toLowerCase();
      return title.contains(query) || compound.contains(query);
    }).toList();
  }

  Future<void> _decideBooking(String id, String status) async {
    if (id.isEmpty) return;
    setState(() => _busyBookingId = id);
    try {
      await _repository.setBookingStatus(id, status);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(status == 'APPROVED' ? AppLocalizations.of(context).app('owner.toastBookingApproved') : AppLocalizations.of(context).app('owner.toastBookingRejected'))),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error is AuthException ? error.message : AppLocalizations.of(context).app('owner.toastBookingFailed'))),
      );
    } finally {
      if (mounted) setState(() => _busyBookingId = null);
    }
  }

  Future<void> _archiveProperty(String id, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.of(context).app('owner.removeTitle'), style: AppFonts.cormorantGaramond(fontSize: 22, color: AppColors.primary)),
        content: Text(AppLocalizations.of(context).app('owner.archiveBody', params: {'title': title}), style: AppFonts.manrope(fontSize: 13)),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(AppLocalizations.of(context).app('owner.keepIt'))),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: Text(AppLocalizations.of(context).app('owner.archive'))),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.archiveProperty(id);
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error is AuthException ? error.message : AppLocalizations.of(context).app('owner.toastArchiveFailed'))),
      );
    }
  }

  Future<void> _openWithdrawSheet() async {
    final amount = TextEditingController();
    final notes = TextEditingController();
    final available = _availableBalance;
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.of(context).app('owner.withdrawTitle'), style: AppFonts.cormorantGaramond(fontSize: 22, color: AppColors.primary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppLocalizations.of(context).app('owner.available', params: {'amount': _money(available)}), style: AppFonts.manrope(fontSize: 12, color: AppColors.onSurfaceVariant)),
            const SizedBox(height: 12),
            TextField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: AppLocalizations.of(context).app('owner.amountLabel')),
            ),
            TextField(
              controller: notes,
              decoration: InputDecoration(labelText: AppLocalizations.of(context).app('owner.notesLabel')),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(AppLocalizations.of(context).app('owner.cancel'))),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: Text(AppLocalizations.of(context).app('owner.sendRequest'))),
        ],
      ),
    );
    if (submitted != true) return;
    final value = num.tryParse(amount.text.trim());
    if (value == null || value <= 0) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).app('owner.toastAmountFirst'))));
      return;
    }
    try {
      await _repository.requestWithdrawal(value, notes: notes.text);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).app('owner.toastWithdrawalSent'))),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error is AuthException ? error.message : AppLocalizations.of(context).app('owner.toastWithdrawalFailed'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: FittedBox(
          alignment: Alignment.centerLeft,
          fit: BoxFit.scaleDown,
          child: Text(
            'JustSahel',
            maxLines: 1,
            style: AppFonts.cormorantGaramond(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.outlineVariant),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 10),
                          child: CircleAvatar(
                            radius: 10,
                            backgroundColor: AppColors.primary,
                            child: Text(_ownerInitials, style: AppFonts.manrope(fontSize: 6, color: AppColors.white)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(_ownerName.isEmpty
                              ? AppLocalizations.of(context).t('owner.fallbackName', fallback: 'Owner')
                              : _ownerName,
                          style: AppFonts.manrope(fontSize: 11, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: 10, bottom: 10),
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          AppPageRoute(builder: (context) => const AddPropertyScreen()),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      child: Text(AppLocalizations.of(context).app('owner.addProperty'), style: AppFonts.manrope(fontSize: 11, color: AppColors.white, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context).t('owner.eyebrow', fallback: 'Owner Console').toUpperCase(),
              style: AppFonts.manrope(fontSize: 10, letterSpacing: 1.5, color: AppColors.outline),
            ),
            const SizedBox(height: 4),
            RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: AppLocalizations.of(context).t('owner.title1', fallback: 'Your'),
                    style: AppFonts.cormorantGaramond(fontSize: 40, color: AppColors.primary),
                  ),
                  TextSpan(
                    text: AppLocalizations.of(context).t('owner.titleEm', fallback: 'dashboard.'),
                    style: AppFonts.cormorantGaramond(fontSize: 40, color: AppColors.primary, fontStyle: FontStyle.italic),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context).t('owner.welcome',
                  fallback:
                      'Welcome back, $_ownerName — track your listings, bookings, and availability.',
                  params: {
                    'name': _ownerName.isEmpty
                        ? AppLocalizations.of(context).t('owner.fallbackName', fallback: 'Owner')
                        : _ownerName,
                  }),
              style: AppFonts.manrope(fontSize: 14, color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    AppPageRoute(builder: (context) => const NewSaleListingScreen()),
                  );
                },
                icon: const Icon(Icons.sell_outlined, size: 16),
                label: Text(
                  AppLocalizations.of(context).app('owner.sellHome'),
                  style: AppFonts.manrope(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 0.8),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 24),
            _buildBalanceCard(),
            const SizedBox(height: 16),
            _buildStatsGrid(),
            const SizedBox(height: 24),
            _buildTabs(),
            const SizedBox(height: 24),
            FadeInUp(
              key: ValueKey<int>(_selectedTabIndex),
              duration: 0.45,
              child: _buildTabContent(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBalanceCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppLocalizations.of(context).app('owner.availableBalance'),
                style: AppFonts.manrope(fontSize: 10, letterSpacing: 1.2, color: AppColors.outlineVariant),
              ),
              ElevatedButton.icon(
                onPressed: _availableBalance <= 0 ? null : _openWithdrawSheet,
                icon: const Icon(Icons.account_balance_wallet_outlined, size: 16, color: AppColors.primary),
                label: Text(AppLocalizations.of(context).app('owner.requestWithdrawal'), style: AppFonts.manrope(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.primary)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.white,
                  foregroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              )
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _loading ? '—' : _money(_availableBalance),
            style: AppFonts.cormorantGaramond(fontSize: 32, color: AppColors.white, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            AppLocalizations.of(context).app('owner.earningsNote'),
            style: AppFonts.manrope(fontSize: 12, color: AppColors.outlineVariant),
          ),
          const SizedBox(height: 12),
          PressScale(
            scale: 0.96,
            onTap: () => Navigator.of(context).push(
              AppPageRoute(builder: (_) => const WalletScreen()),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  AppLocalizations.of(context).app('owner.openWallet'),
                  style: AppFonts.manrope(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                    color: const Color(0xFFF1D6A7),
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.arrow_forward, size: 12, color: Color(0xFFF1D6A7)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid() {
    final cards = [
      _buildStatCard(AppLocalizations.of(context).app('owner.statProperties'), _propertyCount('TOTAL'),
          AppLocalizations.of(context).app('owner.statPropertiesHint'), Icons.home_outlined, AppColors.primary),
      _buildStatCard(AppLocalizations.of(context).app('owner.statApproved'), _propertyCount('APPROVED'),
          AppLocalizations.of(context).app('owner.statApprovedHint'), Icons.check_circle_outline, Colors.green),
      _buildStatCard(AppLocalizations.of(context).app('owner.statPending'), _propertyCount('PENDING'),
          AppLocalizations.of(context).app('owner.statPendingHint'), Icons.pending_outlined, Colors.orange),
      _buildStatCard(AppLocalizations.of(context).app('owner.statRejected'), _propertyCount('REJECTED'),
          AppLocalizations.of(context).app('owner.statRejectedHint'), Icons.cancel_outlined, AppColors.error),
    ];
    // A fixed tile height, so the cards stay the same size on a phone and on a
    // wide window instead of stretching with the width.
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        mainAxisExtent: 96,
      ),
      itemCount: cards.length,
      itemBuilder: (context, index) => cards[index],
    );
  }

  Widget _buildStatCard(String title, int value, String subtitle, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outlineVariant.withOpacity(0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppFonts.manrope(fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                const SizedBox(height: 2),
                Text(subtitle, style: AppFonts.manrope(fontSize: 9, color: AppColors.onSurfaceVariant), maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 28,
            height: 24,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _loading ? '—' : '$value',
                style: AppFonts.cormorantGaramond(fontSize: 26, color: color, fontWeight: FontWeight.bold),
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildTabs() {
    // One segmented control, the same shape as the Stays / For sale switch on
    // the home screen: four equal segments inside a single pill, so the group
    // reads as one control at any width instead of wrapping into an orphan row.
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFFDFBF7),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: const Color(0xFFF1D6A7)),
      ),
      child: Row(
        children: [
          _buildTabButton(0, AppLocalizations.of(context).app('owner.tabListings')),
          _buildTabButton(1, AppLocalizations.of(context).app('owner.tabCalendar')),
          _buildTabButton(2, AppLocalizations.of(context).app('owner.tabBookings')),
          _buildTabButton(3, AppLocalizations.of(context).t('nav.forSale', fallback: 'For sale').toUpperCase()),
        ],
      ),
    );
  }

  Widget _buildTabButton(int index, String title) {
    final isSelected = _selectedTabIndex == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() {
            _selectedTabIndex = index;
            if (index == 3) {
              _saleListings ??= _saleRepository.mine();
              _saleStats ??= _saleRepository.myStats();
            }
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(100),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              maxLines: 1,
              style: AppFonts.manrope(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
                color: isSelected ? AppColors.white : AppColors.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabContent() {
    switch (_selectedTabIndex) {
      case 0:
        return _buildListingsTab();
      case 1:
        return _buildCalendarTab();
      case 2:
        return _buildBookingsTab();
      case 3:
      default:
        return _buildSaleTab();
    }
  }

  Widget _buildSaleTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: 'Homes you are ',
                style: AppFonts.cormorantGaramond(fontSize: 24, color: AppColors.primary),
              ),
              TextSpan(
                text: 'selling:',
                style: AppFonts.cormorantGaramond(
                  fontSize: 24,
                  color: AppColors.primary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          AppLocalizations.of(context).app('owner.saleBody'),
          style: AppFonts.manrope(fontSize: 12, color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        FutureBuilder<Map<String, dynamic>>(
          future: _saleStats,
          builder: (context, snapshot) {
            final stats = snapshot.data ?? const <String, dynamic>{};
            final listings = stats['listings'];
            final views = stats['totalViews'];
            final leads = stats['totalLeads'];
            final fresh = stats['leadsLast7Days'];
            return Row(
              children: [
                _saleStat(AppLocalizations.of(context).app('owner.saleHomes'), listings is num ? '${listings.toInt()}' : '-'),
                const SizedBox(width: 10),
                _saleStat(AppLocalizations.of(context).app('owner.saleViews'), views is num ? '${views.toInt()}' : '-'),
                const SizedBox(width: 10),
                _saleStat(AppLocalizations.of(context).app('owner.saleEnquiries'), leads is num ? '${leads.toInt()}' : '-'),
                const SizedBox(width: 10),
                _saleStat(AppLocalizations.of(context).app('owner.saleLast7'), fresh is num ? '${fresh.toInt()}' : '-'),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        FutureBuilder<List<SaleListing>>(
          future: _saleListings,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const AppSkeletonRows(count: 3, height: 96);
            }
            if (snapshot.hasError) {
              return AppErrorView(
                message: describeError(snapshot.error!,
                    fallback: AppLocalizations.of(context).app('owner.loadSaleError')),
                onRetry: () => setState(() {
                  _saleListings = _saleRepository.mine();
                  _saleStats = _saleRepository.myStats();
                }),
              );
            }
            final listings = snapshot.data ?? const <SaleListing>[];
            if (listings.isEmpty) {
              return AppEmptyState(
                icon: Icons.sell_outlined,
                title: AppLocalizations.of(context).app('owner.saleEmptyTitle'),
                message: AppLocalizations.of(context).app('owner.saleEmptyBody'),
                compact: true,
              );
            }
            return Column(
              children: [
                for (var i = 0; i < listings.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _buildSaleListingCard(listings[i]),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _saleStat(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFF1D6A7).withValues(alpha: 0.55)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: AppFonts.cormorantGaramond(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppFonts.manrope(
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSaleListingCard(SaleListing listing) {
    final status = listing.status.isEmpty ? 'PENDING' : listing.status.toUpperCase();
    final color = switch (status) {
      'APPROVED' => const Color(0xFF2E7D5B),
      'REJECTED' => AppColors.error,
      'SOLD' => AppColors.primary,
      'ARCHIVED' => AppColors.outline,
      _ => const Color(0xFF715C16),
    };
    return PressScale(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => SaleListingDetailScreen(listingId: listing.id, initial: listing),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFDCC0BE).withValues(alpha: 0.6)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 64,
                height: 64,
                child: listing.coverUrl.isEmpty
                    ? const ColoredBox(
                        color: Color(0xFFF2E9E3),
                        child: Icon(Icons.home_outlined, size: 24, color: Color(0xFF897270)),
                      )
                    : CachedNetworkImage(imageUrl: listing.coverUrl, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    listing.title.isEmpty ? AppLocalizations.of(context).app('owner.homeForSale') : listing.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.cormorantGaramond(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF2C1113),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    listing.compound.isEmpty ? AppLocalizations.of(context).app('owner.northCoast') : listing.compound,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.manrope(fontSize: 11, color: AppColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      AppLocalizations.of(context)
                          .t('saleEnums.listingStatus.$status', fallback: status)
                          .toUpperCase(),
                      style: AppFonts.manrope(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBookingsTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            children: [
              TextSpan(text: AppLocalizations.of(context).app('owner.incomingPrefix'), style: AppFonts.cormorantGaramond(fontSize: 24, color: AppColors.primary)),
              TextSpan(text: AppLocalizations.of(context).app('owner.incomingEm'), style: AppFonts.cormorantGaramond(fontSize: 24, color: AppColors.primary, fontStyle: FontStyle.italic)),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(AppLocalizations.of(context).app('owner.bookingsBody'), style: AppFonts.manrope(fontSize: 12, color: AppColors.onSurfaceVariant)),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _bookingFilters.map((filter) {
              bool isSelected = _selectedBookingFilter == filter;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(AppLocalizations.of(context).app('owner.filter.$filter'), style: AppFonts.manrope(fontSize: 10, fontWeight: FontWeight.bold, color: isSelected ? AppColors.white : AppColors.onSurfaceVariant)),
                  selected: isSelected,
                  selectedColor: AppColors.primary,
                  backgroundColor: AppColors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: AppColors.outlineVariant)),
                  onSelected: (selected) {
                    if (selected) setState(() => _selectedBookingFilter = filter);
                  },
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 16),
        // VERTICAL LIST INSTEAD OF HORIZONTAL TABLE
        if (_loading)
          const AppSkeletonRows(count: 3, height: 104)
        else if (_error != null)
          AppErrorView(message: _error!, onRetry: _load)
        else if (_filteredBookings.isEmpty)
          AppEmptyState(
            icon: Icons.event_available_outlined,
            title: AppLocalizations.of(context).app('owner.emptyBookingsTitle'),
            message: AppLocalizations.of(context).app('owner.emptyBookingsBody'),
            compact: true,
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _filteredBookings.length,
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final booking = _filteredBookings[index];
              return FadeInUp(
                delay: 60 * (index < 6 ? index : 6),
                duration: 0.45,
                child: _buildBookingCard(booking),
              );
            },
          )
      ],
    );
  }

  Widget _buildBookingCard(Map<String, dynamic> booking) {
    final status = booking['status'] is String ? booking['status'] as String : 'PENDING';
    final statusColor = _statusColor(status);
    final propertyTitle = _propertyTitle(booking['propertyId']);
    final guestName = _guestName(booking);
    final dates = '${_date(booking['checkIn'])} - ${_date(booking['checkOut'])}';
    final guests = '${booking['guests'] ?? '—'}';
    final total = _money((booking['totalPrice'] as num?) ?? 0);
    final bookingId = _idOf(booking);
    final isPending = status == 'PENDING';
    final isBusy = _busyBookingId == bookingId;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineVariant.withOpacity(0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  propertyTitle,
                  style: AppFonts.manrope(fontSize: 14, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(status, style: AppFonts.manrope(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor)),
              )
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.person_outline, size: 16, color: AppColors.outline),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  guestName,
                  style: AppFonts.manrope(fontSize: 13, color: AppColors.onSurface),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.outline),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  dates,
                  style: AppFonts.manrope(fontSize: 12, color: AppColors.onSurfaceVariant),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppLocalizations.of(context).app('owner.guests').toUpperCase(), style: AppFonts.manrope(fontSize: 10, color: AppColors.outline)),
                  Text(guests, style: AppFonts.manrope(fontSize: 13, fontWeight: FontWeight.bold)),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(AppLocalizations.of(context).t('myBookings.labels.total', fallback: 'Total').toUpperCase(), style: AppFonts.manrope(fontSize: 10, color: AppColors.outline)),
                  Text(total, style: AppFonts.manrope(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.primary)),
                ],
              ),
            ],
          ),
          if (isPending) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1),
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: isBusy ? null : () => _decideBooking(bookingId, 'APPROVED'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.green,
                      side: const BorderSide(color: Colors.green),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text(AppLocalizations.of(context).app('owner.approve').toUpperCase(), style: AppFonts.manrope(fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: isBusy ? null : () => _decideBooking(bookingId, 'REJECTED'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text(AppLocalizations.of(context).app('owner.reject').toUpperCase(), style: AppFonts.manrope(fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            )
          ]
        ],
      ),
    );
  }

  Widget _buildListingsTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            children: [
              TextSpan(text: 'Your ', style: AppFonts.cormorantGaramond(fontSize: 24, color: AppColors.primary)),
              TextSpan(text: 'listings:', style: AppFonts.cormorantGaramond(fontSize: 24, color: AppColors.primary, fontStyle: FontStyle.italic)),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(AppLocalizations.of(context).app('owner.listingsBody'), style: AppFonts.manrope(fontSize: 12, color: AppColors.onSurfaceVariant)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFF711E20)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: TextField(
            controller: _listingSearch,
            onChanged: (value) => setState(() => _listingQuery = value),
            decoration: InputDecoration(
              filled: false,
              fillColor: Colors.transparent,

              icon: const Icon(Icons.search, color: Color(0xFF711E20)),
              hintText: AppLocalizations.of(context).app('owner.searchHint'),
              hintStyle: AppFonts.manrope(
                fontSize: 14,
                color: const Color(0xFF711E20),
              ),

              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 16),
        // VERTICAL LIST OF LISTINGS
        if (_loading)
          const AppSkeletonRows(count: 3, height: 116)
        else if (_error != null)
          AppErrorView(message: _error!, onRetry: _load)
        else if (_filteredProperties.isEmpty)
          AppEmptyState(
            icon: Icons.home_work_outlined,
            title: _properties.isEmpty ? AppLocalizations.of(context).app('owner.emptyListings') : 'No listings match',
            message: _properties.isEmpty
                ? 'Add your first home and it will appear here for review.'
                : 'Try a different search or filter.',
            compact: true,
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _filteredProperties.length,
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final property = _filteredProperties[index];
              return FadeInUp(
                delay: 60 * (index < 6 ? index : 6),
                duration: 0.45,
                child: _buildListingCard(property),
              );
            },
          )
      ],
    );
  }

  Widget _buildListingCard(Map<String, dynamic> property) {
    final status = property['status'] is String ? property['status'] as String : 'PENDING';
    final statusColor = _statusColor(status);
    final rawTitle = _localized(property['title']);
    final title = rawTitle.isEmpty ? 'Untitled listing' : rawTitle;
    final compound = _localized(property['compound']);
    final type = property['type'] is String ? property['type'] as String : '';
    final bedrooms = property['bedrooms'];
    final maxGuests = property['maxGuests'];
    final basePrice = property['basePrice'];
    final guestPrice = property['markupPrice'];
    final amenities = property['amenities'] is List
        ? (property['amenities'] as List).whereType<String>().toList()
        : const <String>[];
    final propertyId = _idOf(property);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineVariant.withOpacity(0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  title,
                  style: AppFonts.manrope(fontSize: 14, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(status, style: AppFonts.manrope(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor)),
              )
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.location_on_outlined, size: 16, color: AppColors.outline),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  compound.isEmpty ? '—' : compound,
                  style: AppFonts.manrope(fontSize: 13, color: AppColors.onSurface),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildDetailChip(type.isEmpty ? 'Property' : type, null),
              if (bedrooms is num) _buildDetailChip('${bedrooms.toInt()} BR', Icons.bed_outlined),
              if (maxGuests is num) _buildDetailChip('Up to ${maxGuests.toInt()}', Icons.people_outline),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final amenity in amenities) _buildAmenityChip(amenity),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppLocalizations.of(context).app('owner.price').toUpperCase(), style: AppFonts.manrope(fontSize: 10, color: AppColors.outline)),
                  Row(
                    children: [
                      if (basePrice is num && guestPrice is num && basePrice < guestPrice) ...[
                        Text(_money(basePrice), style: AppFonts.manrope(fontSize: 14, fontWeight: FontWeight.bold, decoration: TextDecoration.lineThrough, color: AppColors.outline)),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        _money(guestPrice is num ? guestPrice : (basePrice is num ? basePrice : 0)),
                        style: AppFonts.manrope(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.primary),
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.outline),
                    onPressed: propertyId.isEmpty
                        ? null
                        : () async {
                            final saved = await Navigator.push(
                              context,
                              AppPageRoute(
                                builder: (context) => AddPropertyScreen(property: property),
                              ),
                            );
                            if (saved == true && mounted) await _load();
                          },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.error),
                    onPressed: propertyId.isEmpty ? null : () => _archiveProperty(propertyId, title),
                  ),
                ],
              )
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            children: [
              TextSpan(text: 'Property ', style: AppFonts.cormorantGaramond(fontSize: 24, color: AppColors.primary)),
              TextSpan(text: 'calendar:', style: AppFonts.cormorantGaramond(fontSize: 24, color: AppColors.primary, fontStyle: FontStyle.italic)),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(AppLocalizations.of(context).app('owner.calendarBody'), style: AppFonts.manrope(fontSize: 12, color: AppColors.onSurfaceVariant)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.outlineVariant.withOpacity(0.5)),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Icon(Icons.chevron_left),
                  Text(AppLocalizations.of(context).app('owner.calendarMonth'), style: AppFonts.manrope(fontSize: 14, fontWeight: FontWeight.bold)),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 16),
              // Simple mockup of a calendar grid
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  childAspectRatio: 1,
                  crossAxisSpacing: 4,
                  mainAxisSpacing: 4,
                ),
                itemCount: 35,
                itemBuilder: (context, index) {
                  if (index < 3) return const SizedBox(); // Empty slots
                  int day = index - 2;
                  bool isBooked = day >= 13 && day <= 16; // mock booked days
                  return Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isBooked ? AppColors.primaryContainer.withOpacity(0.1) : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: isBooked ? Border.all(color: AppColors.primary.withOpacity(0.5)) : null,
                    ),
                    child: Text(
                      '$day',
                      style: AppFonts.manrope(
                        fontSize: 14,
                        color: isBooked ? AppColors.primary : AppColors.onSurface,
                        fontWeight: isBooked ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildDetailChip(String label, IconData? icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: AppColors.onSurfaceVariant),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: AppFonts.manrope(fontSize: 11, color: AppColors.onSurfaceVariant, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildAmenityChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF0F2622),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF194A42)),
      ),
      child: Text(
        label,
        style: AppFonts.manrope(fontSize: 11, color: const Color(0xFF33B7A0), fontWeight: FontWeight.w600),
      ),
    );
  }
}
