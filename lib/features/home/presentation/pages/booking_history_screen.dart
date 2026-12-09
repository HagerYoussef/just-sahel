import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/bookings_repository.dart';
import '../../data/booking_filters.dart';
import '../../data/chat_repository.dart';
import 'chat_screen.dart';
import 'booking_detail_screen.dart';
import '../../../../core/navigation/app_page_route.dart';
import '../../../../core/widgets/fade_in_up.dart';
import '../../../../core/network/api_failure.dart';
import '../../../../core/ui/app_error_view.dart';
import '../../../../core/ui/app_empty_state.dart';
import '../../../../core/ui/app_skeleton.dart';

class BookingHistoryScreen extends StatefulWidget {
  const BookingHistoryScreen({super.key});

  @override
  State<BookingHistoryScreen> createState() => _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends State<BookingHistoryScreen> {
  final _repository = BookingsRepository();
  final _chatRepository = ChatRepository();
  final Set<String> _openingChats = {};
  late Future<List<Map<String, dynamic>>> _bookings;
  late Future<List<Map<String, dynamic>>> _eventBookings;
  bool _showEvents = false;
  String _filter = 'ALL';
  String _query = '';
  final Set<String> _cancelling = {};

  @override
  void initState() {
    super.initState();
    _bookings = _repository.mine();
    _eventBookings = _repository.eventBookings();
  }

  @override
  void dispose() {
    _repository.dispose();
    _chatRepository.dispose();
    super.dispose();
  }

  Future<void> _openPropertyChat(String propertyId) async {
    if (!_openingChats.add(propertyId)) return;
    try {
      final id = await _chatRepository.start(propertyId);
      if (!mounted) return;
      await Navigator.push(context, AppPageRoute(
        builder: (_) => ChatScreen(initialConversationId: id),
      ));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('history.openChatFailed')))),
        );
      }
    } finally {
      _openingChats.remove(propertyId);
    }
  }

  Future<void> _openBookingDetails(Map<String, dynamic> booking) async {
    await Navigator.push(
      context,
      AppPageRoute(builder: (_) => BookingDetailScreen(booking: booking)),
    );
    if (mounted) setState(() => _bookings = _repository.mine());
  }

  Future<void> _cancelBooking(String id) async {
    if (_cancelling.contains(id)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.of(context).app('history.cancelTitle')),
        content: Text(AppLocalizations.of(context).app('history.cancelBody')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(AppLocalizations.of(context).app('history.keepBooking'))),
          TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(AppLocalizations.of(context).app('history.cancelBooking'))),
        ],
      ),
    );
    if (confirmed != true || !mounted || !_cancelling.add(id)) return;
    try {
      await _repository.cancel(id);
      if (!mounted) return;
      setState(() => _bookings = _repository.mine());
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).app('history.cancelled'))));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('history.cancelFailed')))),
        );
      }
    } finally {
      _cancelling.remove(id);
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
                  _buildCategoryTabs(),
                  const SizedBox(height: 24),
                  _buildFilterRow(),
                  const SizedBox(height: 32),
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: _showEvents ? _eventBookings : _bookings,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const AppSkeletonRows(count: 3, height: 108);
                      }
                      if (snapshot.hasError) {
                        return AppErrorView(
                          message: describeError(snapshot.error!,
                              fallback: AppLocalizations.of(context).app('history.loadFailed')),
                          onRetry: () => setState(() {
                            if (_showEvents) {
                              _eventBookings = _repository.eventBookings();
                            } else {
                              _bookings = _repository.mine();
                            }
                          }),
                        );
                      }
                      final now = DateTime.now();
                      final entries = _showEvents
                          ? (snapshot.data ?? []).map(_eventBookingForCard).toList()
                          : (snapshot.data ?? []);
                      final bookings = entries.where(
                        (booking) => matchesBookingFilter(booking, filter: _filter, query: _query, now: now),
                      ).toList();
                      if (bookings.isEmpty) {
                        return AppEmptyState(
                          icon: Icons.event_note_outlined,
                          title: AppLocalizations.of(context).app('history.emptyTitle'),
                          message: _query.isEmpty && _filter == 'ALL'
                              ? AppLocalizations.of(context).app('history.emptyAll')
                              : AppLocalizations.of(context).app('history.emptyFilter'),
                        );
                      }
                      return Column(
                        children: [
                          for (var i = 0; i < bookings.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: FadeInUp(
                                delay: 60 * (i < 6 ? i : 6),
                                duration: 0.5,
                                child: _buildBookingCard(context, bookings[i]),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 48),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Map<String, dynamic> _eventBookingForCard(Map<String, dynamic> booking) {
    final rawEvent = booking['eventId'];
    final event = rawEvent is Map ? rawEvent : const {};
    const statuses = {'PAID': 'PAID', 'PENDING_PAYMENT': 'PENDING', 'FAILED': 'REJECTED', 'REFUNDED': 'CANCELLED'};
    final cover = event['coverImage'];
    return {
      'isEvent': true,
      'status': statuses[booking['status']] ?? 'PENDING',
      'checkIn': event['date'],
      'checkOut': event['date'],
      'guests': booking['tickets'],
      'totalPrice': booking['totalPrice'],
      'propertyId': {
        'title': event['title'],
        'compound': event['location'],
        'photos': cover is String && cover.isNotEmpty ? [{'url': cover}] : [],
      },
    };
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
              AppLocalizations.of(context).app('history.member'),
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
                text: 'My booking ',
                style: AppFonts.cormorantGaramond(
                  fontSize: isMobile ? 36 : 48,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF711E20),
                ),
              ),
              TextSpan(
                text: 'history.',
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
          AppLocalizations.of(context).t('myBookings.description',
                fallback:
                    'A curated record of your stays and soulful escapes across the Sahel coast.'),
          style: AppFonts.manrope(
            fontSize: 14,
            color: const Color(0xFF2C1113).withOpacity(0.6),
          ),
        ),
      ],
    );

    Widget avatarPart = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(
            color: Color(0xFF711E20),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              'SG',
              style: AppFonts.manrope(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context).app('history.sahelGuest'),
              style: AppFonts.manrope(
                fontWeight: FontWeight.bold,
                color: const Color(0xFF2C1113),
                fontSize: 14,
              ),
            ),
            Text(
              AppLocalizations.of(context).app('history.owner').toUpperCase(),
              style: AppFonts.manrope(
                fontSize: 10,
                letterSpacing: 1,
                color: const Color(0xFF2C1113).withOpacity(0.5),
              ),
            ),
          ],
        )
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titlePart,
          const SizedBox(height: 24),
          avatarPart,
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: titlePart),
        const SizedBox(width: 24),
        avatarPart,
      ],
    );
  }

  Widget _buildCategoryTabs() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          GestureDetector(
            onTap: () => setState(() => _showEvents = false),
            child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            decoration: BoxDecoration(
              color: !_showEvents ? const Color(0xFF711E20) : Colors.white,
              borderRadius: BorderRadius.circular(100),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF711E20).withOpacity(0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Text(
              AppLocalizations.of(context).t('myBookings.tabs.stays', fallback: 'Stays').toUpperCase(),
              style: AppFonts.manrope(
                color: !_showEvents ? Colors.white : const Color(0xFF2C1113),
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () => setState(() => _showEvents = true),
            child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            decoration: BoxDecoration(
              color: _showEvents ? const Color(0xFF711E20) : Colors.white,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Text(
              AppLocalizations.of(context).t('myBookings.tabs.tickets', fallback: 'Event Tickets')
                  .toUpperCase(),
              style: AppFonts.manrope(
                color: _showEvents ? Colors.white : const Color(0xFF2C1113),
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          Container(
            width: 300,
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
                    onChanged: (value) => setState(() => _query = value.trim()),
                    style: AppFonts.manrope(fontSize: 13, color: const Color(0xFF2C1113)),
                    decoration: InputDecoration(
                      hintText:
                  AppLocalizations.of(context).t('myBookings.searchPlaceholder', fallback: 'Search destinations or hosts…'),
                      hintStyle: AppFonts.manrope(
                        color: const Color(0xFF2C1113).withOpacity(0.4),
                        fontSize: 13,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 24),
          _buildFilterChip('ALL', _filter == 'ALL'),
          const SizedBox(width: 8),
          _buildFilterChip('UPCOMING', _filter == 'UPCOMING'),
          const SizedBox(width: 8),
          _buildFilterChip('PAST', _filter == 'PAST'),
          const SizedBox(width: 8),
          _buildFilterChip('CANCELLED / REJECTED', _filter == 'CANCELLED / REJECTED'),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, bool isSelected) {
    return InkWell(
      onTap: () => setState(() => _filter = label),
      borderRadius: BorderRadius.circular(100),
      child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: isSelected ? const Color(0xFF711E20) : Colors.white,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        children: [
          if (isSelected) ...[
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Color(0xFFF1D6A7),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Text(
            label,
            style: AppFonts.manrope(
              color: isSelected ? Colors.white : const Color(0xFF2C1113).withOpacity(0.6),
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildBookingCard(BuildContext context, Map<String, dynamic> booking) {
    bool isMobile = MediaQuery.of(context).size.width < 800;
    final isEvent = booking['isEvent'] == true;
    final rawProperty = booking['propertyId'];
    final property = rawProperty is Map ? rawProperty : const {};
    final rawPropertyId = rawProperty is String
        ? rawProperty
        : rawProperty is Map
            ? rawProperty['_id'] ?? rawProperty['id']
            : null;
    final propertyId = rawPropertyId is String && rawPropertyId.isNotEmpty ? rawPropertyId : null;
    final checkIn = booking['checkIn'] is String ? DateTime.tryParse(booking['checkIn'] as String) : null;
    final checkOut = booking['checkOut'] is String ? DateTime.tryParse(booking['checkOut'] as String) : null;
    final nights = checkIn != null && checkOut != null
        ? DateTime.utc(checkOut.year, checkOut.month, checkOut.day)
            .difference(DateTime.utc(checkIn.year, checkIn.month, checkIn.day)).inDays
        : null;
    final nightlyPrice = property['markupPrice'];
    final total = booking['totalPrice'] is num
        ? booking['totalPrice']
        : nightlyPrice is num && nights != null && nights > 0
            ? nightlyPrice * nights
            : null;
    final bookingId = booking['id'] ?? booking['_id'];
    final status = booking['status'];
    final canCancel = bookingId is String &&
        (status == 'PENDING' || status == 'APPROVED');
    final rawPhotos = property['photos'];
    final photo = rawPhotos is List && rawPhotos.isNotEmpty && rawPhotos.first is Map
        ? (rawPhotos.first as Map)['url']
        : null;
    final imageUrl = photo is String && photo.isNotEmpty
        ? Uri.parse('https://justsahel.com/api/').resolve(photo).toString()
        : '';
    String text(Object? value, [String fallback = '—']) {
      if (value is String && value.isNotEmpty) return value;
      if (value is Map && value['en'] is String) return value['en'] as String;
      return fallback;
    }
    String date(Object? value) {
      final parsed = value is String ? DateTime.tryParse(value) : null;
      return parsed == null ? '—' : '${parsed.year}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}';
    }

    Widget imageWidget = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: CachedNetworkImage(
        imageUrl: imageUrl,
        width: isMobile ? double.infinity : 180,
        height: isMobile ? 200 : 120,
        fit: BoxFit.cover,
        errorWidget: (context, url, error) => const Icon(Icons.home_outlined),
      ),
    );

    Widget destinationInfo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isEvent
              ? AppLocalizations.of(context).t('myBookings.labels.event', fallback: 'Event').toUpperCase()
              : AppLocalizations.of(context).t('myBookings.labels.destination', fallback: 'Destination')
                  .toUpperCase(),
          style: AppFonts.manrope(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
            color: const Color(0xFF2C1113).withOpacity(0.5),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          text(property['title'], AppLocalizations.of(context).app('history.property')),
          style: AppFonts.cormorantGaramond(
            fontSize: 24,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF711E20),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          text(property['compound']),
          style: AppFonts.manrope(
            fontSize: 13,
            color: const Color(0xFF2C1113).withOpacity(0.7),
          ),
        ),
      ],
    );

    Widget stayDurationInfo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isEvent
              ? AppLocalizations.of(context).app('history.eventDate')
              : AppLocalizations.of(context).t('myBookings.labels.duration', fallback: 'Stay Duration')
                  .toUpperCase(),
          style: AppFonts.manrope(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
            color: const Color(0xFF2C1113).withOpacity(0.5),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(Icons.calendar_today_outlined, size: 14, color: Color(0xFF711E20)),
            const SizedBox(width: 8),
            Text(
              isEvent ? date(booking['checkIn']) : '${date(booking['checkIn'])} - ${date(booking['checkOut'])}',
              style: AppFonts.manrope(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF2C1113),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          isEvent
              ? (booking['guests'] is num ? '${booking['guests']} Tickets' : '—')
              : '${nights != null && nights > 0 ? '$nights Nights' : '—'} • ${booking['guests'] is num ? '${booking['guests']} Guests' : '—'}',
          style: AppFonts.manrope(
            fontSize: 13,
            color: const Color(0xFF2C1113).withOpacity(0.7),
          ),
        ),
      ],
    );

    Widget statusAndPrice = Column(
      crossAxisAlignment: isMobile ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: const Color(0xFF4CAF50).withOpacity(0.3)),
            borderRadius: BorderRadius.circular(100),
          ),
          child: Text(
            text(booking['status'], 'UNKNOWN'),
            style: AppFonts.manrope(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
              color: const Color(0xFF4CAF50),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          AppLocalizations.of(context).t('myBookings.labels.total', fallback: 'Total').toUpperCase(),
          style: AppFonts.manrope(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
            color: const Color(0xFF2C1113).withOpacity(0.5),
          ),
        ),
        Text(
          total is num ? 'EGP $total' : '—',
          style: AppFonts.cormorantGaramond(
            fontSize: 24,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF2C1113),
          ),
        ),
      ],
    );

    Widget actions = isMobile
        ? Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildIconButton(Icons.receipt_long_outlined, onTap: isEvent ? null : () => _openBookingDetails(booking)),
              const SizedBox(width: 16),
              _buildIconButton(Icons.chat_bubble_outline, onTap: propertyId == null ? null : () => _openPropertyChat(propertyId)),
              const SizedBox(width: 16),
              _buildIconButton(Icons.close, onTap: canCancel ? () => _cancelBooking(bookingId) : null),
            ],
          )
        : Column(
            children: [
              _buildIconButton(Icons.receipt_long_outlined, onTap: isEvent ? null : () => _openBookingDetails(booking)),
              const SizedBox(height: 8),
              _buildIconButton(Icons.chat_bubble_outline, onTap: propertyId == null ? null : () => _openPropertyChat(propertyId)),
              const SizedBox(height: 8),
              _buildIconButton(Icons.close, onTap: canCancel ? () => _cancelBooking(bookingId) : null),
            ],
          );

    if (isMobile) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            imageWidget,
            const SizedBox(height: 24),
            destinationInfo,
            const SizedBox(height: 24),
            stayDurationInfo,
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                statusAndPrice,
                actions,
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          imageWidget,
          const SizedBox(width: 24),
          Expanded(flex: 2, child: destinationInfo),
          Expanded(flex: 2, child: stayDurationInfo),
          statusAndPrice,
          const SizedBox(width: 24),
          actions,
        ],
      ),
    );
  }

  Widget _buildIconButton(IconData icon, {VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF2C1113).withOpacity(0.1)),
      ),
      child: Icon(
        icon,
        size: 16,
        color: const Color(0xFF2C1113).withOpacity(0.6),
      ),
      ),
    );
  }
}
