import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/fade_in_up.dart';
import 'chat_screen.dart';
import '../../data/events_repository.dart';
import '../../data/newsletter_repository.dart';
import 'event_detail_screen.dart';
import '../../../../core/navigation/app_page_route.dart';
import '../../../../core/network/api_failure.dart';
import '../../../../core/ui/app_error_view.dart';
import '../../../../core/ui/app_empty_state.dart';
import '../../../../core/ui/app_skeleton.dart';

class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  String _selectedFilter = 'All Events';
  final _repository = EventsRepository();
  final _newsletter = NewsletterRepository();
  final _newsletterEmail = TextEditingController();
  bool _subscribing = false;
  late Future<List<Map<String, dynamic>>> _events;

  @override
  void initState() {
    super.initState();
    _events = _repository.fetchAll();
  }

  @override
  void dispose() {
    _repository.dispose();
    _newsletter.dispose();
    _newsletterEmail.dispose();
    super.dispose();
  }

  Future<void> _subscribe() async {
    if (_subscribing) return;
    final email = _newsletterEmail.text.trim();
    if (email.length > 254 || !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).app('newsletter.badEmail'))));
      return;
    }
    setState(() => _subscribing = true);
    try {
      await _newsletter.subscribe(email, source: 'mobile-events');
      if (!mounted) return;
      _newsletterEmail.clear();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).app('newsletter.thanks'))));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('newsletter.failed')))));
    } finally {
      if (mounted) setState(() => _subscribing = false);
    }
  }

  Map<String, dynamic> _eventForCard(Map<String, dynamic> event) {
    String localized(Object? value) => value is String ? value : value is Map && value['en'] is String ? value['en'] as String : '';
    const categories = {'CONCERT': 'Concerts', 'SPORTS': 'Sports', 'PARTY': 'Parties', 'BEACH': 'Beach', 'NIGHTLIFE': 'Nightlife', 'OTHER': 'Other'};
    final image = event['coverImage'];
    final date = event['date'] is String ? DateTime.tryParse(event['date'] as String)?.toLocal() : null;
    return {
      'type': 'normal',
      'id': event['_id'] ?? event['id'] ?? '',
      'title': localized(event['title']),
      'description': localized(event['description']),
      'location': localized(event['location']),
      'category': event['category'] is String ? event['category'] as String : '',
      'filterCategory': categories[event['category']] ?? '',
      'date': date == null ? '' : '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
      'price': event['price'] is num ? 'EGP ${event['price']}' : '',
      'imageUrl': image is String && image.isNotEmpty ? Uri.parse('https://justsahel.com/api/').resolve(image).toString() : '',
      'isSoldOut': event['spotsLeft'] is num && event['spotsLeft'] <= 0,
    };
  }

  Widget _buildFloatingChatButton(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) => const ChatScreen(),
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              return SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(-1, 0),
                  end: Offset.zero,
                ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut)),
                child: child,
              );
            },
          ),
        );
      },
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2C1113).withOpacity(0.15),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(
            color: const Color(0xFFF1D6A7),
            width: 1.5,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Image.asset(
              'assets/icons/chat.gif',
              width: 24,
              height: 24,
            ),
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFFF1D6A7),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white, // Matching HomeScreen cream background
      body: Stack(
        children: [
          // Scrollable Content
          SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FadeInUp(delay: 10, child: _buildHeroSection(context)),
                const SizedBox(height: 10),
                FadeInUp(delay: 100, child: _buildCategoryFilters(context)),
                const SizedBox(height: 22),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _events,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 24),
                        child: AppSkeletonList(count: 2, imageHeight: 190),
                      );
                    }
                    if (snapshot.hasError) {
                      return AppErrorView(
                        message: describeError(snapshot.error!,
                            fallback: AppLocalizations.of(context).app('events.loadFailed')),
                        onRetry: () => setState(() => _events = _repository.fetchAll()),
                      );
                    }
                    final events = (snapshot.data ?? []).map(_eventForCard).where(
                      (event) => _selectedFilter == 'All Events' || event['filterCategory'] == _selectedFilter,
                    ).toList();
                    return _buildEventsSection(context, events);
                  },
                ),
                const SizedBox(height: 36),
                FadeInUp(delay: 300, child: _buildInnerCircleSection(context)),
                const SizedBox(height: 56),
                FadeInUp(delay: 400, child: _buildFooterSection(context)),
                //SizedBox(height: MediaQuery.of(context).padding.bottom + 90), // Space for bottom nav
              ],
            ),
          ),

          // FLOATING CHAT BUTTON (FAR LEFT, ABOVE BOTTOM NAV)
          Positioned(
            bottom: 84 + MediaQuery.of(context).padding.bottom,
            left: 20,
            child: _buildFloatingChatButton(context),
          ),

          // Capsule Bottom Nav
          Positioned(
            bottom: 16 + MediaQuery.of(context).padding.bottom,
            left: 16,
            right: 16,
            child: _buildBottomNav(context),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroSection(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    return Container(
      padding: EdgeInsets.fromLTRB(24, topPadding + 14, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              RichText(
                text: TextSpan(
                  style: AppFonts.cormorantGaramond(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2C1113),
                    letterSpacing: 2,
                  ),
                  children: [
                    const TextSpan(text: 'JUST '),
                    TextSpan(
                      text: 'SAHEL',
                      style: AppFonts.cormorantGaramond(
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w300,
                        color: const Color(0xFF711E20),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            AppLocalizations.of(context).app('events.marketplace'),
            style: AppFonts.manrope(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.5,
              color: const Color(0xFF711E20),
            ),
          ),
          const SizedBox(height: 16),
          RichText(
            text: TextSpan(
              style: AppFonts.cormorantGaramond(
                fontSize: 30,
                fontWeight: FontWeight.w400,
                color: const Color(0xFF2C1113),
                height: 1.1,
              ),
              children: [
                TextSpan(
                    text: AppLocalizations.of(context).t('events.marketplaceTitle1',
                        fallback: 'Curated')),
                TextSpan(
                  text: AppLocalizations.of(context).t('events.marketplaceTitleEm', fallback: 'experiences'),
                  style: AppFonts.cormorantGaramond(
                    fontStyle: FontStyle.italic,
                    color: const Color(0xFF711E20),
                  ),
                ),
                TextSpan(
                    text: AppLocalizations.of(context).t('events.marketplaceTitle2',
                        fallback: ', from sunrise to last light.')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryFilters(BuildContext context) {
    final filters = ['All Events', 'Concerts', 'Sports', 'Parties', 'Beach', 'Nightlife', 'Other'];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: filters.map((filter) {
                  final isSelected = _selectedFilter == filter;
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedFilter = filter;
                      });
                    },
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFF711E20) : Colors.white,
                        borderRadius: BorderRadius.circular(100),
                        border: Border.all(
                          color: isSelected ? const Color(0xFF711E20) : const Color(0xFFF1D6A7).withOpacity(0.5),
                        ),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: const Color(0xFF711E20).withOpacity(0.2),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                )
                              ]
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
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
                            const SizedBox(width: 6),
                          ],
                          Text(
                            AppLocalizations.of(context).app('events.filter.$filter'),
                            style: AppFonts.manrope(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isSelected ? Colors.white : AppColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
    );
  }

  Widget _buildEventsSection(BuildContext context, List<Map<String, dynamic>> events) {
    if (events.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 48),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: AppEmptyState(
            icon: Icons.celebration_outlined,
            title: AppLocalizations.of(context).app('events.emptyTitle'),
            message: _selectedFilter == 'All Events'
                ? AppLocalizations.of(context).app('events.emptyAll')
                : AppLocalizations.of(context).app('events.emptyFilter'),
            actionLabel:
                _selectedFilter == 'All Events' ? null : AppLocalizations.of(context).app('events.allEvents'),
            onAction: _selectedFilter == 'All Events'
                ? null
                : () => setState(() => _selectedFilter = 'All Events'),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
          ),
        ),
      );
    }

    final holisticAndPersonalize = events.where((e) => e['type'] != 'normal').toList();
    final normalEvents = events.where((e) => e['type'] == 'normal').toList();

    double screenWidth = MediaQuery.of(context).size.width;
    int crossAxisCount = screenWidth > 1200 ? 4 : (screenWidth > 800 ? 3 : 2);
    double widthPerItem = (screenWidth - 48 - (crossAxisCount - 1) * 16) / crossAxisCount;
    double desiredHeight = 350.0;
    double childAspectRatio = widthPerItem / desiredHeight;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Asymmetrical / Highlighted Cards
          ...holisticAndPersonalize.asMap().entries.map((entry) {
            final index = entry.key;
            final event = entry.value;
            Widget card = const SizedBox.shrink();
            if (event['type'] == 'holistic') {
              card = _buildHolisticCard(context, event);
            } else if (event['type'] == 'personalize') {
              card = _buildPersonalizeCard(context, event);
            }
            return FadeInUp(delay: 200 + index * 100, child: card);
          }),

          // 2. Normal Event Cards Grid (2 columns on mobile)
          if (normalEvents.isNotEmpty) ...[
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 16,
                mainAxisSpacing: 24,
                childAspectRatio: childAspectRatio,
              ),
              itemCount: normalEvents.length,
              itemBuilder: (context, index) {
                final event = normalEvents[index];
                return FadeInUp(
                  delay: 200 + (holisticAndPersonalize.length * 100) + (index * 100),
                  child: _buildNormalEventCard(context, event),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHolisticCard(BuildContext context, Map<String, dynamic> event) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      height: 195,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF1D6A7).withOpacity(0.35)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2C1113).withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Sage green block on left
          Expanded(
            flex: 2,
            child: Container(
              decoration: const BoxDecoration(
                color: Color(0xFFC2D0A7), // Beautiful sage green
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(15),
                  bottomLeft: Radius.circular(15),
                ),
              ),
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.spa_outlined,
                    color: Color(0xFF5A6E46),
                    size: 40,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppLocalizations.of(context).app('events.yogaTitle'),
                    textAlign: TextAlign.center,
                    style: AppFonts.cormorantGaramond(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF2C1113),
                    ),
                  ),
                  Text(
                    AppLocalizations.of(context).app('events.yogaSub'),
                    textAlign: TextAlign.center,
                    style: AppFonts.cormorantGaramond(
                      fontSize: 10,
                      fontStyle: FontStyle.italic,
                      color: const Color(0xFF2C1113).withOpacity(0.6),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Details on right
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              event['category'],
                              style: AppFonts.manrope(
                                fontSize: 8,
                                fontWeight: FontWeight.w800,
                                color: AppColors.secondary,
                                letterSpacing: 1,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.tertiaryFixed.withOpacity(0.3),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              event['tag'],
                              style: AppFonts.manrope(
                                fontSize: 7,
                                fontWeight: FontWeight.bold,
                                color: AppColors.tertiary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        event['title'],
                        style: AppFonts.cormorantGaramond(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF2C1113),
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        event['description'],
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.manrope(
                          fontSize: 10.5,
                          color: Colors.grey[600],
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                              Row(
                                children: [
                                  const Icon(Icons.calendar_today, size: 10, color: Colors.grey),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      event['date'],
                                      style: AppFonts.manrope(
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.grey[700],
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const Icon(Icons.location_on_outlined, size: 10, color: Colors.grey),
                                  const SizedBox(width: 2),
                                  Expanded(
                                    child: Text(
                                      event['location'],
                                      style: AppFonts.manrope(
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.grey[700],
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                          const SizedBox(height: 4),
                          RichText(
                            text: TextSpan(
                              style: AppFonts.manrope(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryContainer,
                              ),
                              children: [
                                TextSpan(text: event['price']),
                                TextSpan(
                                  text: AppLocalizations.of(context).t('events.perPerson', fallback: ' / person'),
                                  style: AppFonts.manrope(
                                    fontSize: 8.5,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Blue up-right arrow button
                    Container(
                      width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: AppColors.secondaryContainer.withOpacity(0.5),
                           shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.arrow_outward,
                          size: 14,
                          color: AppColors.secondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPersonalizeCard(BuildContext context, Map<String, dynamic> event) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF7EFE5), // Soft beige background from screenshot
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF1D6A7).withOpacity(0.4)),
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.auto_awesome,
                color: AppColors.secondary,
                size: 24,
              ),
              const SizedBox(height: 12),
              Text(
                event['title'],
                style: AppFonts.cormorantGaramond(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF2C1113),
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                event['description'],
                style: AppFonts.manrope(
                  fontSize: 11,
                  color: Colors.grey[700],
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => launchUrl(
                  Uri.parse('https://justsahel.com/contact'),
                  mode: LaunchMode.externalApplication,
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  minimumSize: const Size(double.infinity, 40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(100),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  AppLocalizations.of(context).app('events.requestProposal'),
                  style: AppFonts.manrope(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.tertiaryFixed,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.tertiaryFixed.withOpacity(0.3),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(
                Icons.chat_bubble_outline,
                size: 14,
                color: Color(0xFF231B00),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNormalEventCard(BuildContext context, Map<String, dynamic> event) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        AppPageRoute(builder: (_) => EventDetailScreen(event: event)),
      ),
      child: Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF1D6A7).withOpacity(0.25)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2C1113).withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Image Stack
          AspectRatio(
            aspectRatio: 1.4,
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: event['imageUrl'],
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(color: Colors.grey[100]),
                    errorWidget: (context, url, error) => const Icon(Icons.error),
                  ),
                  if (event['isSoldOut'] == true)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.75),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          AppLocalizations.of(context).t('events.badges.soldOut', fallback: 'Sold out').toUpperCase(),
                          style: AppFonts.manrope(
                            fontSize: 7.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  if (event['isTrending'] == true)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.tertiaryFixed,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          AppLocalizations.of(context).t('events.badges.trending', fallback: 'Trending').toUpperCase(),
                          style: AppFonts.manrope(
                            fontSize: 7.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.onTertiaryFixed,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                      Text(
                        event['category'],
                        style: AppFonts.manrope(
                          fontSize: 8,
                          fontWeight: FontWeight.w800,
                          color: AppColors.outline,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        event['title'],
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.cormorantGaramond(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF2C1113),
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          if ((event['location'] as String).isNotEmpty)
                            _buildDetailChip(event['location'], Icons.location_on_outlined),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                        ],
                      ),
                    ],
                  ),
                ),
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          event['date'],
                          style: AppFonts.manrope(
                            fontSize: 9,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                      Text(
                        event['price'],
                        style: AppFonts.manrope(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryContainer,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildInnerCircleSection(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF711E20), // Dark Red
              Color(0xFF53060D),
            ],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: const Color(0xFFF1D6A7).withOpacity(0.15),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              AppLocalizations.of(context).t('events.newsletter.eyebrow', fallback: 'The Inner Circle')
                  .toUpperCase(),
              style: AppFonts.manrope(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: const Color(0xFFF1D6A7),
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 12),
            RichText(
              textAlign: TextAlign.center,
              text: TextSpan(
                style: AppFonts.cormorantGaramond(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  height: 1.15,
                ),
                children: [
                  TextSpan(
                      text:
                          '${AppLocalizations.of(context).t('events.newsletter.title1', fallback: 'Never miss a')} '),
                  TextSpan(
                    text: AppLocalizations.of(context).t('events.newsletter.titleEm',
                        fallback: 'Sanctuary moment.'),
                    style: AppFonts.cormorantGaramond(
                      fontStyle: FontStyle.italic,
                      color: const Color(0xFFF1D6A7),
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              AppLocalizations.of(context).t('events.newsletter.description',
                  fallback:
                      'Priority access to secret gatherings and seasonal experiences across the Sahel, hand-delivered to your inbox.'),
              textAlign: TextAlign.center,
              style: AppFonts.manrope(
                fontSize: 11,
                color: Colors.white.withOpacity(0.7),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(color: Colors.white.withOpacity(0.15)),
                    ),
                    child: Center(
                      child: TextField(
                        controller: _newsletterEmail,
                        keyboardType: TextInputType.emailAddress,
                        style: AppFonts.manrope(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                        decoration: InputDecoration(
                          hintText: AppLocalizations.of(context).t('footer.emailPlaceholder',
                              fallback: 'your@email.com'),
                          hintStyle: AppFonts.manrope(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                          filled: true,
                          fillColor: Colors.transparent,
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _subscribe,
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1D6A7),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          AppLocalizations.of(context).t('common.subscribe', fallback: 'Subscribe')
                              .toUpperCase(),
                          style: AppFonts.manrope(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF2C1113),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.send_rounded,
                          size: 12,
                          color: Color(0xFF2C1113),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooterSection(BuildContext context) {
    return Container(
      color: const Color(0xFF2C1113), // Deep burgundy wine red
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Stay close to the coast
          RichText(
            text: TextSpan(
              style: AppFonts.cormorantGaramond(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFF1D6A7),
              ),
              children: [
                TextSpan(
                    text:
                        '${AppLocalizations.of(context).t('footer.headline', fallback: 'Stay close to the')} '),
                TextSpan(
                  text: AppLocalizations.of(context).t('footer.headlineEm', fallback: 'coast.'),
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
            AppLocalizations.of(context).t('footer.subhead',
                fallback:
                    "Quiet drops on the season's most sought-after estates, private events, and concierge-only experiences. No noise — only the Sahel."),
            style: AppFonts.manrope(
              fontSize: 11.5,
              color: Colors.white.withOpacity(0.7),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          
          // Newsletter Textbox and Subscribe button
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(100),
              border: Border.all(color: Colors.white.withOpacity(0.15)),
            ),
            child: Row(
              children: [
                const Icon(Icons.mail_outline, color: Colors.white54, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    style: AppFonts.manrope(
                      color: Colors.white,
                      fontSize: 12,
                    ),
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context).t('footer.emailPlaceholder',
                          fallback: 'your@email.com'),
                      hintStyle: AppFonts.manrope(
                        color: Colors.white38,
                        fontSize: 12,
                      ),
                      filled: true,
                      fillColor: Colors.transparent,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                /*_ScaleOnTap(
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Thank you for subscribing!')),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1D6A7),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'SUBSCRIBE',
                          style: AppFonts.manrope(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF2C1113),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_forward, size: 10, color: Color(0xFF2C1113)),
                      ],
                    ),
                  ),
                  ),
                ),
                */
              ],
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 14),
            child: Text(
              'We send fewer than 6 emails a year. Unsubscribe any time.',
              style: AppFonts.manrope(
                fontSize: 9,
                color: Colors.white38,
              ),
            ),
          ),
          const SizedBox(height: 36),
          
          // Brand info
          RichText(
            text: TextSpan(
              style: AppFonts.cormorantGaramond(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                letterSpacing: 1.5,
              ),
              children: [
                const TextSpan(text: 'JUST '),
                TextSpan(
                  text: 'SAHEL',
                  style: AppFonts.cormorantGaramond(
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w300,
                    color: const Color(0xFFF1D6A7),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(context).t('footer.tagline',
                fallback:
                    "Egypt's most curated North Coast marketplace. Hand-picked estates, vetted owners, and a concierge that knows every cove."),
            style: AppFonts.manrope(
              fontSize: 11,
              color: Colors.white.withOpacity(0.55),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.location_on, color: Color(0xFFF1D6A7), size: 14),
              const SizedBox(width: 6),
              Text(
                AppLocalizations.of(context).t('footer.location', fallback: 'Sahel · Egypt').toUpperCase(),
                style: AppFonts.manrope(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Colors.white70,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          
          // Social icons Row
          Row(
            children: [
              _buildSocialIcon(Icons.camera_alt_outlined),
              const SizedBox(width: 10),
              _buildSocialIcon(Icons.facebook_outlined),
              const SizedBox(width: 10),
              _buildSocialIcon(Icons.close), // X logo approximation
            ],
          ),
          const SizedBox(height: 36),
          
          // Navigation Link categories (represented cleanly for mobile)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildFooterLinkCategory(
                    AppLocalizations.of(context).t('footer.guests', fallback: 'For Guests'), [
                  AppLocalizations.of(context).t('nav.stays', fallback: 'Stays'),
                  AppLocalizations.of(context).t('nav.experiences', fallback: 'Experiences'),
                  AppLocalizations.of(context).app('footer.rentersGuide'),
                  AppLocalizations.of(context).app('footer.safety'),
                ]),
              ),
              Expanded(
                child: _buildFooterLinkCategory(
                    AppLocalizations.of(context).t('footer.owners', fallback: 'For Owners'), [
                  AppLocalizations.of(context).app('footer.listProperty'),
                  AppLocalizations.of(context).app('footer.ownerResources'),
                  AppLocalizations.of(context).app('footer.management'),
                  AppLocalizations.of(context).app('footer.pricing'),
                ]),
              ),
              Expanded(
                child: _buildFooterLinkCategory(
                    AppLocalizations.of(context).t('footer.company', fallback: 'Company'), [
                  AppLocalizations.of(context).app('footer.about'),
                  AppLocalizations.of(context).t('footer.press', fallback: 'Press'),
                  AppLocalizations.of(context).app('footer.careers'),
                  AppLocalizations.of(context).app('footer.contact'),
                ]),
              ),
            ],
          ),
          const SizedBox(height: 36),
          
          Container(
            height: 1,
            color: Colors.white.withOpacity(0.08),
          ),
          const SizedBox(height: 20),
          
          // Copyright & security badges
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: AppFonts.manrope(
                      fontSize: 9.5,
                      color: Colors.white38,
                    ),
                    children: [
                      TextSpan(
                          text:
                              '${AppLocalizations.of(context).t('footer.copyright', fallback: '© {{year}} JustSahel — We\'ve got you', params: {'year': '2026'})} '),
                      TextSpan(
                        text: AppLocalizations.of(context).t('footer.covered', fallback: 'Covered.'),
                        style: const TextStyle(
                          color: Color(0xFFF1D6A7),
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _buildFooterBadge(Icons.verified_user_outlined,
                      AppLocalizations.of(context).t('footer.verified', fallback: 'Verified').toUpperCase()),
                  const SizedBox(height: 4),
                  _buildFooterBadge(Icons.lock_outline,
                      AppLocalizations.of(context).t('footer.securePay', fallback: 'Secure Pay').toUpperCase()),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSocialIcon(IconData icon) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: Center(
        child: Icon(icon, color: Colors.white70, size: 14),
      ),
    );
  }

  Widget _buildFooterLinkCategory(String title, List<String> links) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppFonts.manrope(
            fontSize: 9,
            fontWeight: FontWeight.w800,
            color: const Color(0xFFF1D6A7),
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 10),
        ...links.map((link) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                link,
                style: AppFonts.manrope(
                  fontSize: 10.5,
                  color: Colors.white.withOpacity(0.55),
                ),
              ),
            )),
      ],
    );
  }

  Widget _buildFooterBadge(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.white38, size: 10),
        const SizedBox(width: 4),
        Text(
          text,
          style: AppFonts.manrope(
            fontSize: 8,
            fontWeight: FontWeight.w800,
            color: Colors.white38,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }

  Widget _buildBottomNav(BuildContext context) {

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(100),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2C1113).withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
        border: Border.all(
          color: const Color(0xFFF1D6A7).withOpacity(0.35),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(100),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Row(
            mainAxisSize: MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Expanded(child: _buildBottomNavText(context, 'EXPLORE', false, 'assets/icons/house.gif')),
              Expanded(child: _buildBottomNavText(context, 'STAYS', false, 'assets/icons/calendar-time.gif')),
              Expanded(child: _buildBottomNavText(context, 'EXPERIENCES', true, 'assets/icons/rate.gif')),
              Expanded(child: _buildBottomNavText(context, 'FAVOURITES', false, 'assets/icons/like.gif')),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavText(BuildContext context, String text, bool isActive, String iconPath) {
    final label = switch (text) {
      'EXPLORE' => AppLocalizations.of(context).t('nav.explore', fallback: 'Explore'),
      'STAYS' => AppLocalizations.of(context).t('nav.stays', fallback: 'Stays'),
      'EXPERIENCES' => AppLocalizations.of(context).t('nav.experiences', fallback: 'Experiences'),
      'FAVOURITES' => AppLocalizations.of(context).t('nav.favorites', fallback: 'Favorites'),
      _ => text,
    };
    return GestureDetector(
      onTap: () {
        if (text == 'EXPLORE') {
          Navigator.pop(context, 'EXPLORE');
        } else if (text == 'STAYS') {
          Navigator.pop(context, 'STAYS');
        } else if (text == 'FAVOURITES') {
          Navigator.pop(context, 'FAVOURITES');
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Opacity(
              opacity: isActive ? 1.0 : 0.4,
              child: Image.asset(
                iconPath,
                width: 22,
                height: 22,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.manrope(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: isActive ? const Color(0xFF711E20) : Colors.black54,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailChip(String label, IconData? icon, {bool isDark = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.5) : AppColors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 10, color: isDark ? Colors.white : AppColors.onSurfaceVariant),
            const SizedBox(width: 2),
          ],
          Text(
            label,
            style: AppFonts.manrope(fontSize: 8.5, color: isDark ? Colors.white : AppColors.onSurfaceVariant, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildAmenityChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF0F2622),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF194A42)),
      ),
      child: Text(
        label,
        style: AppFonts.manrope(fontSize: 8.5, color: const Color(0xFF33B7A0), fontWeight: FontWeight.w600),
      ),
    );
  }
}
