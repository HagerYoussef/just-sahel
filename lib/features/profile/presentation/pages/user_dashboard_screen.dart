import 'package:flutter/material.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../core/user_identity.dart';
import '../../../../core/widgets/fade_in_up.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../../features/home/data/booking_filters.dart';
import '../../../../features/home/data/bookings_repository.dart';
import '../../../../features/home/data/chat_repository.dart';
import '../../../../features/home/data/favorites_repository.dart';
import '../../../../features/home/data/properties_repository.dart';
import '../../../../features/home/presentation/pages/booking_detail_screen.dart';
import '../../../../features/home/presentation/pages/chat_screen.dart';
import '../../../../core/network/api_failure.dart';
import '../../../../core/ui/app_error_view.dart';
import '../../../../core/ui/app_empty_state.dart';
import '../../../../core/ui/app_skeleton.dart';

class UserDashboardScreen extends StatefulWidget {
  const UserDashboardScreen({
    super.key,
    this.bookingsRepository,
    this.favoritesRepository,
    this.authRepository,
  });

  /// Let tests supply canned data instead of calling the API.
  final BookingsRepository? bookingsRepository;
  final FavoritesRepository? favoritesRepository;
  final AuthRepository? authRepository;

  @override
  State<UserDashboardScreen> createState() => _UserDashboardScreenState();
}

class _UserDashboardScreenState extends State<UserDashboardScreen> {
  static const List<String> _statusFilters = ['ALL', 'PENDING', 'APPROVED', 'COMPLETED', 'CANCELLED'];
  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  late final BookingsRepository _bookingsRepository;
  late final FavoritesRepository _favoritesRepository;
  late final AuthRepository _authRepository;
  final TextEditingController _search = TextEditingController();

  List<Map<String, dynamic>> _bookings = const [];
  List<ApiProperty> _favorites = const [];
  Map<String, dynamic> _user = const {};
  bool _loading = true;
  String? _error;
  String _statusFilter = 'ALL';
  String _query = '';

  @override
  void initState() {
    super.initState();
    _bookingsRepository = widget.bookingsRepository ?? BookingsRepository();
    _favoritesRepository = widget.favoritesRepository ?? FavoritesRepository();
    _authRepository = widget.authRepository ?? AuthRepository();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    _bookingsRepository.dispose();
    _favoritesRepository.dispose();
    _authRepository.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final results = await Future.wait<dynamic>([
        _bookingsRepository.mine(),
        _favoritesRepository.list(),
        _authRepository.currentUser(),
      ]);
      if (!mounted) return;
      setState(() {
        _bookings = results[0] as List<Map<String, dynamic>>;
        _favorites = results[1] as List<ApiProperty>;
        final user = results[2];
        _user = user is Map ? Map<String, dynamic>.from(user) : <String, dynamic>{};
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
        _error = describeError(error, fallback: 'Could not load your dashboard. Try again.');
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

  String _date(Object? value) {
    if (value is! String || value.isEmpty) return '—';
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return value.length >= 10 ? value.substring(0, 10) : value;
    final local = parsed.toLocal();
    return '${_months[local.month - 1]} ${local.day.toString().padLeft(2, '0')}';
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

  num get _balance {
    final balance = _user['balance'];
    return balance is num ? balance : 0;
  }

  String get _firstName => userFirstName(_user);

  int get _upcomingCount => _bookings
      .where((booking) => matchesBookingFilter(
            booking,
            filter: 'UPCOMING',
            query: '',
            now: DateTime.now(),
          ))
      .length;

  List<Map<String, dynamic>> get _visibleBookings {
    final now = DateTime.now();
    return _bookings.where((booking) {
      switch (_statusFilter) {
        case 'COMPLETED':
          return matchesBookingFilter(booking, filter: 'PAST', query: _query, now: now);
        case 'CANCELLED':
          return matchesBookingFilter(booking, filter: 'CANCELLED / REJECTED', query: _query, now: now);
        case 'ALL':
          return matchesBookingFilter(booking, filter: '', query: _query, now: now);
        default:
          final status = booking['status'];
          if (status != _statusFilter) return false;
          return matchesBookingFilter(booking, filter: '', query: _query, now: now);
      }
    }).toList();
  }

  Future<void> _openChat(Map<String, dynamic> booking) async {
    final property = booking['propertyId'];
    final propertyId = property is Map ? _idOf(Map<String, dynamic>.from(property)) : '';
    if (propertyId.isEmpty) return;
    final repository = ChatRepository();
    try {
      final conversationId = await repository.start(propertyId);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ChatScreen(initialConversationId: conversationId)),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('history.openChatFailed')))),
      );
    } finally {
      repository.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF2C1113)),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFE8F0E6),
              Color(0xFFF3F4F6),
              Color(0xFFEBEFF4),
            ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),
                  _buildHeaderRow(context),
                  const SizedBox(height: 32),
                  FadeInUp(delay: 40, child: _buildBalanceCard(context)),
                  const SizedBox(height: 24),
                  FadeInUp(delay: 120, child: _buildStatsGrid(context)),
                  const SizedBox(height: 32),
                  _buildTabsRow(),
                  const SizedBox(height: 32),
                  _buildListingsHeader(),
                  const SizedBox(height: 24),
                  _buildFiltersRow(),
                  const SizedBox(height: 24),
                  FadeInUp(delay: 200, child: _buildListingsTable(context)),
                  const SizedBox(height: 48),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderRow(BuildContext context) {
    bool isMobile = MediaQuery.of(context).size.width < 600;

    Widget titlePart = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 24,
              height: 1,
              color: const Color(0xFFDCC0BE),
            ),
            const SizedBox(width: 8),
            Text(
              AppLocalizations.of(context).app('member.console'),
              style: AppFonts.manrope(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
                color: const Color(0xFF711E20).withOpacity(0.7),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: 'Your ',
                style: AppFonts.cormorantGaramond(
                  fontSize: isMobile ? 36 : 48,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF711E20),
                ),
              ),
              TextSpan(
                text: 'dashboard.',
                style: AppFonts.cormorantGaramond(
                  fontSize: isMobile ? 36 : 48,
                  fontWeight: FontWeight.w500,
                  fontStyle: FontStyle.italic,
                  color: const Color(0xFF711E20),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _firstName.isEmpty
              ? 'Welcome back — track your reservations, saved properties, and wallet balance.'
              : 'Welcome back, $_firstName — track your reservations, saved properties, and wallet balance.',
          style: AppFonts.manrope(
            fontSize: 14,
            color: const Color(0xFF2C1113).withOpacity(0.6),
          ),
        ),
      ],
    );

    Widget actionPart = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(100),
          ),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                  color: Color(0xFF711E20),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    userInitials(_user),
                    style: AppFonts.manrope(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 10,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                userDisplayName(_user).isEmpty
                    ? AppLocalizations.of(context).app('profile.member')
                    : userDisplayName(_user),
                style: AppFonts.manrope(
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF2C1113),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        ElevatedButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.explore_outlined, size: 16),
          label: Text(
            AppLocalizations.of(context).app('member.explore'),
            style: AppFonts.manrope(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF4A0E10), // Darker red
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(100),
            ),
          ),
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titlePart,
          const SizedBox(height: 24),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: actionPart,
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: titlePart),
        const SizedBox(width: 24),
        actionPart,
      ],
    );
  }

  Widget _buildBalanceCard(BuildContext context) {
    bool isMobile = MediaQuery.of(context).size.width < 600;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: const Color(0xFF5D1214), // Deep dark red
        borderRadius: BorderRadius.circular(24),
      ),
      child: Flex(
        direction: isMobile ? Axis.vertical : Axis.horizontal,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: isMobile ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.of(context).app('wallet.balance'),
                style: AppFonts.manrope(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                  color: Colors.white.withOpacity(0.7),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _loading ? '—' : _money(_balance),
                style: AppFonts.cormorantGaramond(
                  fontSize: 48,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppLocalizations.of(context).app('wallet.note'),
                style: AppFonts.manrope(
                  fontSize: 12,
                  color: Colors.white.withOpacity(0.7),
                ),
              ),
            ],
          ),
          if (isMobile) const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.account_balance_wallet_outlined, size: 16, color: Color(0xFF2C1113)),
            label: Text(
              AppLocalizations.of(context).app('wallet.topUp'),
              style: AppFonts.manrope(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
                color: const Color(0xFF2C1113),
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(100),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid(BuildContext context) {
    bool isMobile = MediaQuery.of(context).size.width < 800;

    if (isMobile) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: _buildStatCard(AppLocalizations.of(context).app('member.totalBookings'), _loading ? '—' : '${_bookings.length}',
                  AppLocalizations.of(context).app('member.totalBookingsHint'), Icons.history, const Color(0xFF711E20))),
              const SizedBox(width: 16),
              Expanded(child: _buildStatCard(AppLocalizations.of(context).app('member.upcoming'), _loading ? '—' : '$_upcomingCount',
                  AppLocalizations.of(context).app('member.upcomingHint'), Icons.check_circle_outline, const Color(0xFF4CAF50))),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildStatCard(AppLocalizations.of(context).app('member.savedStays'), _loading ? '—' : '${_favorites.length}',
                  AppLocalizations.of(context).app('member.savedStaysHint'), Icons.favorite_border, const Color(0xFFE91E63))),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: _buildStatCard(AppLocalizations.of(context).app('member.totalBookings'), _loading ? '—' : '${_bookings.length}',
                  AppLocalizations.of(context).app('member.totalBookingsHint'), Icons.history, const Color(0xFF711E20))),
        const SizedBox(width: 16),
        Expanded(child: _buildStatCard(AppLocalizations.of(context).app('member.upcoming'), _loading ? '—' : '$_upcomingCount',
                  AppLocalizations.of(context).app('member.upcomingHint'), Icons.check_circle_outline, const Color(0xFF4CAF50))),
        const SizedBox(width: 16),
        Expanded(child: _buildStatCard(AppLocalizations.of(context).app('member.savedStays'), _loading ? '—' : '${_favorites.length}',
                  AppLocalizations.of(context).app('member.savedStaysHint'), Icons.favorite_border, const Color(0xFFE91E63))),
      ],
    );
  }

  Widget _buildStatCard(String title, String count, String subtitle, IconData icon, Color iconColor) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 16, color: iconColor),
              ),
              Text(
                count,
                style: AppFonts.cormorantGaramond(
                  fontSize: 32,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF711E20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: AppFonts.manrope(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
              color: const Color(0xFF2C1113).withOpacity(0.6),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: AppFonts.manrope(
              fontSize: 11,
              color: const Color(0xFF2C1113).withOpacity(0.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabsRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildTab('RECENT BOOKINGS', Icons.list_alt, true),
          const SizedBox(width: 12),
          _buildTab('SAVED', Icons.favorite_border, false),
          const SizedBox(width: 12),
          _buildTab('ACTIVITY', Icons.history, false),
        ],
      ),
    );
  }

  Widget _buildTab(String label, IconData icon, bool isSelected) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: BoxDecoration(
        color: isSelected ? const Color(0xFF711E20) : Colors.transparent,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 16,
            color: isSelected ? Colors.white : const Color(0xFF2C1113).withOpacity(0.6),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: AppFonts.manrope(
              color: isSelected ? Colors.white : const Color(0xFF2C1113).withOpacity(0.6),
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListingsHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: 'Your ',
                style: AppFonts.cormorantGaramond(
                  fontSize: 32,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF2C1113),
                ),
              ),
              TextSpan(
                text: 'bookings.',
                style: AppFonts.cormorantGaramond(
                  fontSize: 32,
                  fontWeight: FontWeight.w500,
                  fontStyle: FontStyle.italic,
                  color: const Color(0xFF711E20),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          AppLocalizations.of(context).app('member.trackBody'),
          style: AppFonts.manrope(
            fontSize: 13,
            color: const Color(0xFF2C1113).withOpacity(0.6),
          ),
        ),
      ],
    );
  }

  Widget _buildFiltersRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          Container(
            width: 250,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Row(
              children: [
                Icon(Icons.search, size: 18, color: const Color(0xFF2C1113).withOpacity(0.4)),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: (value) => setState(() => _query = value),
                    style: AppFonts.manrope(color: const Color(0xFF2C1113), fontSize: 12),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: AppLocalizations.of(context).t('myBookings.searchPlaceholder', fallback: 'Search destinations or hosts…'),
                      hintStyle: AppFonts.manrope(
                        color: const Color(0xFF2C1113).withOpacity(0.4),
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          for (final filter in _statusFilters) ...[
            _buildFilterChip(filter),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label) {
    final isSelected = _statusFilter == label;
    return GestureDetector(
      onTap: () => setState(() => _statusFilter = label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF711E20) : Colors.white,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Text(
          label,
          style: AppFonts.manrope(
            color: isSelected ? Colors.white : const Color(0xFF2C1113).withOpacity(0.6),
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1,
          ),
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'APPROVED':
      case 'PAID':
        return const Color(0xFF4CAF50);
      case 'PENDING':
        return const Color(0xFFFFA000);
      case 'REJECTED':
      case 'CANCELLED':
        return const Color(0xFFB3261E);
      default:
        return const Color(0xFF711E20);
    }
  }

  Widget _buildListingsTable(BuildContext context) {
    if (_loading) {
      return const AppSkeletonRows(count: 3, height: 96);
    }
    if (_error != null) {
      return AppErrorView(message: _error!, onRetry: _load);
    }
    final bookings = _visibleBookings;
    if (bookings.isEmpty) {
      return AppEmptyState(
        icon: Icons.event_note_outlined,
        title: _bookings.isEmpty ? AppLocalizations.of(context).app('member.emptyStays') : 'Nothing matches this view',
        message: _bookings.isEmpty
            ? 'Your trips will show up here once you book a stay.'
            : 'Try another filter to see the rest of your bookings.',
      );
    }
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: bookings.length,
      separatorBuilder: (context, index) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final booking = bookings[index];
        final rawProperty = booking['propertyId'];
        final property = rawProperty is Map ? Map<String, dynamic>.from(rawProperty) : const <String, dynamic>{};
        final title = _localized(property['title']);
        final compound = _localized(property['compound']);
        final type = property['type'] is String ? property['type'] as String : '';
        final status = booking['status'] is String ? booking['status'] as String : 'PENDING';
        final statusColor = _statusColor(status);
        final total = booking['totalPrice'];
        return FadeInUp(
          delay: 60 * (index < 6 ? index : 6),
          duration: 0.45,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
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
                        title.isEmpty ? 'Your stay' : title,
                        style: AppFonts.manrope(fontSize: 16, fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: statusColor.withOpacity(0.3)),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        AppLocalizations.of(context)
                            .t('myBookings.status.$status', fallback: status)
                            .toUpperCase(),
                        style: AppFonts.manrope(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                          color: statusColor,
                        ),
                      ),
                    )
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 16, color: Color(0xFF711E20)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        compound.isEmpty ? 'North Coast' : compound,
                        style: AppFonts.manrope(fontSize: 13, color: const Color(0xFF2C1113).withOpacity(0.7)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.home_outlined, size: 16, color: Color(0xFF711E20)),
                    const SizedBox(width: 4),
                    Text(
                      type.isEmpty ? 'Stay' : type,
                      style: AppFonts.manrope(fontSize: 13, color: const Color(0xFF2C1113).withOpacity(0.7)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.calendar_today_outlined, size: 16, color: Color(0xFF711E20)),
                    const SizedBox(width: 4),
                    Text(
                      '${_date(booking['checkIn'])} - ${_date(booking['checkOut'])}',
                      style: AppFonts.manrope(fontSize: 13, color: const Color(0xFF2C1113).withOpacity(0.7)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(AppLocalizations.of(context).t('myBookings.labels.total', fallback: 'Total').toUpperCase(), style: AppFonts.manrope(fontSize: 10, letterSpacing: 1.5, color: const Color(0xFF2C1113).withOpacity(0.5))),
                        Text(
                          total is num ? _money(total) : '—',
                          style: AppFonts.manrope(fontSize: 16, fontWeight: FontWeight.bold, color: const Color(0xFF711E20)),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.receipt_long_outlined, size: 20, color: Color(0xFF2C1113)),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => BookingDetailScreen(booking: booking)),
                            );
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.chat_bubble_outline, size: 20, color: Color(0xFF2C1113)),
                          onPressed: () => _openChat(booking),
                        ),
                      ],
                    )
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
