import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/theme/app_fonts.dart';
import 'package:project_2/features/auth/presentation/pages/login_screen.dart';
import 'package:project_2/features/profile/presentation/pages/profile_screen.dart';
import '../../../../core/theme/app_colors.dart';
import 'events_screen.dart';
import 'property_detail_screen.dart';
import '../../data/models/property_model.dart';
import '../../data/compounds_repository.dart';
import '../../data/newsletter_repository.dart';
import '../../data/properties_repository.dart';
import '../../data/favorites_controller.dart';
import '../../data/favorites_repository.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../../core/widgets/fade_in_up.dart';
import 'favourite_screen.dart';
import '../../../sale/presentation/pages/sale_listings_screen.dart';
import 'chat_screen.dart';
import '../../../../core/navigation/app_page_route.dart';
import '../../../../core/user_identity.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../core/network/api_failure.dart';
import '../../../../core/ui/app_error_view.dart';
import '../../../../core/ui/app_empty_state.dart';
import '../../../../core/ui/app_skeleton.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.propertiesRepository});

  /// Optional so tests and previews can supply their own property source.
  final PropertiesRepository? propertiesRepository;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  final CompoundsRepository _compoundsRepository = CompoundsRepository();
  final NewsletterRepository _newsletterRepository = NewsletterRepository();
  late final PropertiesRepository _propertiesRepository =
      widget.propertiesRepository ?? PropertiesRepository();
  final FavoritesRepository _favoritesRepository = FavoritesRepository();
  final Set<String> _savingFavorites = {};
  late Future<List<ApiProperty>> _properties;
  late Future<List<ApiProperty>> _allProperties;
  Map<String, String> _propertyFilters = {};
  int _minimumBathrooms = 0;
  final TextEditingController _newsletterEmail = TextEditingController();
  bool _subscribing = false;
  late Future<List<Compound>> _compounds;
  late ScrollController _scrollController;
  final ValueNotifier<double> _scrollNotifier = ValueNotifier<double>(0.0);
  final GlobalKey _heroKey = GlobalKey();
  final ValueNotifier<double?> _heroHeightNotifier = ValueNotifier<double?>(null);

  String _selectedDestination = '';
  String _selectedStay = '';
  int _guestsCount = 2;
  String? _activeDropdown;

  String _currentTab = 'EXPLORE';

  /// The signed-in account, read from `/users/me` so the header shows the
  /// real person's initials instead of a generic icon.
  final AuthRepository _authRepository = AuthRepository();
  Map<String, dynamic>? _account;

  /// Which list the Stays tab is showing: her stays, or homes for sale.
  String _staysMode = 'STAYS';

  /// Height of the Stays | For sale row, so the floating search bar can sit
  /// where it did before the row existed.
  static const double _staysSegmentHeight = 56;
  String _selectedFilter = 'All';

  final List<Map<String, String>> stays = const [
    {
      'title': 'Alabaster Pavilion',
      'location': 'Marassi, North Coast',
      'price': 'EGP 18,500',
      'imageUrl':
          'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?w=800&q=80',
      'rating': '4.9',
      'tag': 'SIGNATURE',
    },
    {
      'title': 'Azure Sands Villa',
      'location': 'Hacienda White, North Coast',
      'price': 'EGP 15,200',
      'imageUrl':
          'https://images.unsplash.com/photo-1600596542815-ffad4c1539a9?w=800&q=80',
      'rating': '4.8',
      'tag': 'BEACHFRONT',
    },
    {
      'title': 'The Driftwood Suite',
      'location': 'Seashell, North Coast',
      'price': 'EGP 9,800',
      'imageUrl':
          'https://images.unsplash.com/photo-1600607687939-ce8a6c25118c?w=800&q=80',
      'rating': '4.7',
      'tag': 'COZY CHALET',
    },
    {
      'title': 'Obsidian Mansion',
      'location': 'Hacienda Bay, North Coast',
      'price': 'EGP 24,000',
      'imageUrl':
          'https://images.unsplash.com/photo-1600566753376-12c8ab7fb75b?w=800&q=80',
      'rating': '4.95',
      'tag': 'LUXURY VILLA',
    },
    {
      'title': 'Coral Cove Retreat',
      'location': 'Telal, North Coast',
      'price': 'EGP 12,500',
      'imageUrl':
          'https://images.unsplash.com/photo-1613490493576-7fde63acd811?w=800&q=80',
      'rating': '4.6',
      'tag': 'SEA VIEW',
    },
    {
      'title': 'Ivory Heights Penthouse',
      'location': 'Seashell, North Coast',
      'price': 'EGP 14,000',
      'imageUrl':
          'https://images.unsplash.com/photo-1512917774080-9991f1c4c750?w=800&q=80',
      'rating': '4.85',
      'tag': 'PENTHOUSE',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadAccount();
    _compounds = _compoundsRepository.fetch();
    _allProperties = _propertiesRepository.fetchAll();
    _properties = _allProperties;
    _scrollController = ScrollController()
      ..addListener(() {
        _scrollNotifier.value = _scrollController.offset;
        if (_activeDropdown != null) {
          setState(() {
            _activeDropdown = null;
          });
        }
      });
  }

  Future<void> _loadAccount() async {
    try {
      final user = await _authRepository.currentUser();
      if (!mounted) return;
      setState(() => _account = user);
    } catch (_) {
      if (!mounted) return;
      setState(() => _account = null);
    }
  }

  @override
  void dispose() {
    _authRepository.dispose();
    _compoundsRepository.dispose();
    _propertiesRepository.dispose();
    _favoritesRepository.dispose();
    _newsletterRepository.dispose();
    _newsletterEmail.dispose();
    _scrollController.dispose();
    _scrollNotifier.dispose();
    _heroHeightNotifier.dispose();
    super.dispose();
  }

  void _measureHeroHeight() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _heroKey.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        final height = box.size.height;
        if (_heroHeightNotifier.value != height) {
          _heroHeightNotifier.value = height;
        }
      }
    });
  }

  Future<void> _subscribe() async {
    if (_subscribing) return;
    final email = _newsletterEmail.text.trim();
    if (email.length > 254 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(AppLocalizations.of(context).app('newsletter.badEmail'))),
      );
      return;
    }
    setState(() => _subscribing = true);
    try {
      await _newsletterRepository.subscribe(email);
      if (!mounted) return;
      _newsletterEmail.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(AppLocalizations.of(context).app('newsletter.thanks'))),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(describeError(error,
                fallback:
                    AppLocalizations.of(context).app('newsletter.failed')))),
      );
    } finally {
      if (mounted) setState(() => _subscribing = false);
    }
  }

  Future<void> _saveFavorite(String id) async {
    if (_savingFavorites.contains(id)) return;
    _savingFavorites.add(id);
    try {
      await _favoritesRepository.add(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text(AppLocalizations.of(context).app('pd.savedFavourite'))),
        );
      }
    } on ApiException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(describeError(error,
                  fallback:
                      AppLocalizations.of(context).app('pd.saveFailed')))),
        );
    } finally {
      _savingFavorites.remove(id);
    }
  }

  void _toggleDropdown(String type) {
    setState(() {
      if (_activeDropdown == type) {
        _activeDropdown = null;
      } else {
        _activeDropdown = type;
      }
    });
  }

  Widget _buildDestinationDropdown() {
    final list = [
      {'name': 'Marassi', 'desc': 'North Coast Premium Resort'},
      {'name': 'Hacienda White', 'desc': 'Exclusive Beach Club'},
      {'name': 'Hacienda Bay', 'desc': 'Golf & Vibrant Lifestyle'},
      {'name': 'Seashell', 'desc': 'Serene & Crystal Waters'},
      {'name': 'Telal', 'desc': 'Stunning sea view slopes'},
    ];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFFF1D6A7).withOpacity(0.5),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2C1113).withOpacity(0.12),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: list.map((item) {
          final dest = item['name'] as String;
          final desc = item['desc'] as String;
          final isSelected = _selectedDestination == dest;
          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                setState(() {
                  _selectedDestination = dest;
                  _activeDropdown = null;
                });
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color:
                      isSelected ? const Color(0xFFFDF7F7) : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF711E20).withOpacity(0.1)
                            : Colors.grey.withOpacity(0.05),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.location_on_outlined,
                        color: isSelected
                            ? const Color(0xFF711E20)
                            : AppColors.outline,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            dest,
                            style: AppFonts.manrope(
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                              fontSize: 14,
                              color: isSelected
                                  ? const Color(0xFF711E20)
                                  : AppColors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            desc,
                            style: AppFonts.manrope(
                              fontSize: 11,
                              color: AppColors.outline,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isSelected)
                      const Icon(Icons.check_circle,
                          color: Color(0xFF711E20), size: 20)
                    else
                      Icon(Icons.arrow_forward_ios,
                          color: AppColors.outlineVariant.withOpacity(0.5),
                          size: 12),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildStayDropdown() {
    final list = [
      {
        'name': 'Luxury Villas',
        'desc': 'Spacious estates with private pools',
        'icon': Icons.villa_outlined
      },
      {
        'name': 'Cozy Chalets',
        'desc': 'Perfect retreats for small groups',
        'icon': Icons.home_work_outlined
      },
      {
        'name': 'Beachfront Homes',
        'desc': 'Direct sand & sea panoramic access',
        'icon': Icons.beach_access_outlined
      },
      {
        'name': 'Restaurants & Cafes',
        'desc': 'Top dining spots around the coast',
        'icon': Icons.restaurant_outlined
      },
    ];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFFF1D6A7).withOpacity(0.5),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2C1113).withOpacity(0.12),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: list.map((item) {
          final stay = item['name'] as String;
          final desc = item['desc'] as String;
          final icon = item['icon'] as IconData;
          final isSelected = _selectedStay == stay;
          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                setState(() {
                  _selectedStay = stay;
                  _activeDropdown = null;
                });
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color:
                      isSelected ? const Color(0xFFFDF7F7) : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF711E20).withOpacity(0.1)
                            : Colors.grey.withOpacity(0.05),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        icon,
                        color: isSelected
                            ? const Color(0xFF711E20)
                            : AppColors.outline,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stay,
                            style: AppFonts.manrope(
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                              fontSize: 14,
                              color: isSelected
                                  ? const Color(0xFF711E20)
                                  : AppColors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            desc,
                            style: AppFonts.manrope(
                              fontSize: 11,
                              color: AppColors.outline,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isSelected)
                      const Icon(Icons.check_circle,
                          color: Color(0xFF711E20), size: 20)
                    else
                      Icon(Icons.arrow_forward_ios,
                          color: AppColors.outlineVariant.withOpacity(0.5),
                          size: 12),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildGuestsDropdown() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFFF1D6A7).withOpacity(0.5),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2C1113).withOpacity(0.12),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).app('home.guestsLabel'),
                    style: AppFonts.manrope(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: AppColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppLocalizations.of(context).app('home.guestsHint'),
                    style: AppFonts.manrope(
                      fontSize: 11,
                      color: AppColors.outline,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  _ScaleOnTap(
                    onTap: () {
                      if (_guestsCount > 1) {
                        setState(() {
                          _guestsCount--;
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _guestsCount > 1
                              ? const Color(0xFF711E20)
                              : AppColors.outlineVariant,
                          width: 1.5,
                        ),
                      ),
                      child: Icon(
                        Icons.remove,
                        size: 18,
                        color: _guestsCount > 1
                            ? const Color(0xFF711E20)
                            : AppColors.outlineVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    '$_guestsCount',
                    style: AppFonts.manrope(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppColors.onSurface,
                    ),
                  ),
                  const SizedBox(width: 16),
                  _ScaleOnTap(
                    onTap: () {
                      setState(() {
                        _guestsCount++;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF711E20),
                          width: 1.5,
                        ),
                      ),
                      child: const Icon(
                        Icons.add,
                        size: 18,
                        color: Color(0xFF711E20),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _activeDropdown = null;
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF711E20),
              minimumSize: const Size(double.infinity, 44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(100),
              ),
              elevation: 0,
            ),
            child: Text(
              AppLocalizations.of(context).app('filters.apply'),
              style: AppFonts.manrope(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingChatButton(BuildContext context) {
    return _ScaleOnTap(
      onTap: () {
        Navigator.push(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) =>
                const ChatScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
              return SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(-1, 0),
                  end: Offset.zero,
                ).animate(
                    CurvedAnimation(parent: animation, curve: Curves.easeOut)),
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
    final topPadding = MediaQuery.of(context).padding.top;
    final double estimatedHeroHeight = topPadding + 265.0;
    final double stickyY = topPadding + 12.0;
    if (_currentTab == 'EXPLORE') {
      _measureHeroHeight();
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          if (_currentTab == 'FAVOURITES')
            FavouriteScreen(
              onExplorePressed: () {
                setState(() {
                  _currentTab = 'EXPLORE';
                });
              },
            )
          else
            SingleChildScrollView(
              controller: _scrollController,
              // Room for the floating chat button, so the last section can
              // always be scrolled clear of it.
              padding: const EdgeInsets.only(bottom: 96),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_currentTab == 'EXPLORE') ...[
                    FadeInUp(delay: 0, child: _buildHeroSection(context)),
                    const SizedBox(height: 48),
                    _buildManagedCollection(context),
                    const SizedBox(height: 36),
                    _buildCategoriesSection(context),
                    const SizedBox(height: 36),
                    _buildFeaturedCompounds(context),
                    const SizedBox(height: 36),
                    FadeInUp(delay: 400, child: _buildCoastlineMap(context)),
                    const SizedBox(height: 36),
                    FadeInUp(
                        delay: 500, child: _buildJustSahelDifference(context)),
                    const SizedBox(height: 36),
                    FadeInUp(delay: 600, child: _buildFooterSection(context)),
                  ] else if (_currentTab == 'STAYS') ...[
                    _buildStaysSegment(context),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 320),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.02),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: _staysMode == 'STAYS'
                          ? Column(
                              key: const ValueKey('stays-mode'),
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FadeInUp(
                                    delay: 0,
                                    child: _buildStaysHeroSection(context)),
                                const SizedBox(height: 10),
                                FadeInUp(
                                    delay: 100,
                                    child: _buildStaysFiltersAndSort(context)),
                                _buildStaysGridSection(context),
                                const SizedBox(height: 36),
                                FadeInUp(
                                    delay: 300,
                                    child: _buildFooterSection(context)),
                              ],
                            )
                          : const SaleListingsBody(
                              key: ValueKey('sale-mode'),
                              embedded: true,
                            ),
                    ),
                  ],
                  //SizedBox(height: MediaQuery.of(context).padding.bottom + 90), // Bottom nav spacing
                ],
              ),
            ),

          // STICKY FLOATING SEARCH BAR
          if (_currentTab == 'EXPLORE' ||
              (_currentTab == 'STAYS' && _staysMode == 'STAYS'))
            AnimatedBuilder(
              animation: Listenable.merge([_scrollNotifier, _heroHeightNotifier]),
              builder: (context, child) {
                final double scrollOffset = _scrollNotifier.value;
                final double heroHeight =
                    _heroHeightNotifier.value ?? estimatedHeroHeight;
                // Overlap the bottom of the hero by half the 64px search bar.
                final double initialSearchBarY = heroHeight - 32.0;
                final double startY = _currentTab == 'EXPLORE'
                    ? initialSearchBarY
                    : (topPadding + 160.0 + _staysSegmentHeight);
                final double currentY = startY - scrollOffset;
                final bool isSticky = currentY <= stickyY;
                final double finalY = isSticky ? stickyY : currentY;

                return Positioned(
                  top: finalY,
                  left: 16,
                  right: 16,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildSearchBar(context, isSticky: isSticky),
                    ],
                  ),
                );
              },
            ),

          // FLOATING CHAT BUTTON (RIGHT, ABOVE BOTTOM NAV). Kept off the left
          // edge so it never sits on top of the section copy that starts there.
          Positioned(
            bottom: 84 + MediaQuery.of(context).padding.bottom,
            right: 20,
            child: _buildFloatingChatButton(context),
          ),

          // WEB-STYLE FLOATING BOTTOM NAVIGATION BAR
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

  // 1. HERO SECTION (Screenshot 1)
  Widget _buildHeroSection(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    return Container(
      key: _heroKey,
      width: double.infinity,
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
        image: DecorationImage(
          image: CachedNetworkImageProvider(
            'https://images.unsplash.com/photo-1600596542815-ffad4c1539a9?w=1600&q=80&auto=format',
          ),
          fit: BoxFit.cover,
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.only(
            bottomLeft: Radius.circular(32),
            bottomRight: Radius.circular(32),
          ),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withOpacity(0.5),
              Colors.black.withOpacity(0.15),
              Colors.black.withOpacity(0.55),
            ],
          ),
        ),
        padding: EdgeInsets.fromLTRB(18, topPadding + 16, 18, 42),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              if (_account == null)
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF7B1E1E), // اللون
                    borderRadius: BorderRadius.circular(30), // الحواف الدائرية
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        offset: const Offset(0, 4),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(30),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          AppPageRoute(
                            builder: (context) => const LoginScreen(),
                          ),
                        );
                        await _loadAccount();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 9,
                        ),
                        child: Text(
                          AppLocalizations.of(context)
                              .t('nav.signIn', fallback: 'Sign In')
                              .toUpperCase(),
                          style: AppFonts.manrope(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(
                width: 8,
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white, // نفس اللون
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      offset: const Offset(0, 4),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(30),
                    onTap: () async {
                      await Navigator.push(
                        context,
                        AppPageRoute(
                          builder: (context) => const ProfileScreen(),
                        ),
                      );
                      await _loadAccount();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_account == null)
                            Image.asset(
                              'assets/icons/user.gif',
                              width: 30,
                              height: 30,
                            )
                          else
                            Container(
                              width: 30,
                              height: 30,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                color: Color(0xFF7B1E1E),
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                userInitials(_account),
                                style: AppFonts.manrope(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              )
            ]),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                RichText(
                  text: TextSpan(
                    style: AppFonts.cormorantGaramond(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: 2,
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
              ],
            ),
            const SizedBox(height: 14),
            // Hero Texts
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context)
                      .t('hero.eyebrow', fallback: 'The Curated Sanctuary')
                      .toUpperCase(),
                  style: AppFonts.manrope(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2.5,
                    color: const Color(0xFFF1D6A7),
                  ),
                ),
                const SizedBox(height: 10),
                RichText(
                  text: TextSpan(
                    style: AppFonts.cormorantGaramond(
                      fontSize: 35,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      height: 1.1,
                    ),
                    children: [
                      TextSpan(
                          text:
                              '${AppLocalizations.of(context).t('hero.title1', fallback: 'Your Escape to')}\n'),
                      TextSpan(
                        text: AppLocalizations.of(context)
                            .t('hero.title2', fallback: 'Sahelian Bliss'),
                        style: AppFonts.cormorantGaramond(
                          fontStyle: FontStyle.italic,
                          fontWeight: FontWeight.w300,
                          color: const Color(0xFFFDFBF7),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context, {required bool isSticky}) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: isSticky ? Colors.white.withOpacity(0.92) : Colors.white,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color: const Color(0xFFF1D6A7).withOpacity(isSticky ? 0.6 : 0.35),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2C1113).withOpacity(0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 0, sigmaY: 0),
          child: GestureDetector(
            onTap: () {
              _showFilterBottomSheet(context);
            },
            behavior: HitTestBehavior.opaque,
            child: Row(
              children: [
                const SizedBox(width: 16),
                const Icon(Icons.search, color: Color(0xFF711E20), size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        AppLocalizations.of(context).app('home.searchHeadline'),
                        style: AppFonts.manrope(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppLocalizations.of(context).app('home.searchHint'),
                        style: AppFonts.manrope(
                          fontSize: 11,
                          color: AppColors.outline,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                _ScaleOnTap(
                  onTap: () {
                    _showFilterBottomSheet(context);
                  },
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border:
                          Border.all(color: const Color(0xFFF1D6A7), width: 1),
                      color: Colors.white,
                    ),
                    child: Center(
                      child: Image.asset(
                        'assets/icons/filter.gif',
                        width: 24,
                        height: 24,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showFilterBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _buildFilterBottomSheet();
      },
    );
  }

  Widget _buildFilterBottomSheet() {
    int bedrooms = 0;
    int beds = 0;
    int bathrooms = 0;
    String selectedDestination = '';
    String selectedUnitType = '';
    List<String> selectedAmenities = [];
    String minPrice = '';
    String maxPrice = '';
    int priceReset = 0;

    return StatefulBuilder(
      builder: (context, setState) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.88,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(32),
              topRight: Radius.circular(32),
            ),
          ),
          child: Column(
            children: [
              // Handle
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 16),
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppLocalizations.of(context).app('home.filters'),
                      style: AppFonts.cormorantGaramond(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryContainer,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close,
                          color: AppColors.primaryContainer),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Divider(color: Color(0xFFF1D6A7), thickness: 0.5),
              // Content
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    // Destination
                    _buildFilterSectionTitle(AppLocalizations.of(context)
                        .app('filters.destination')),
                    const SizedBox(height: 12),
                    _buildFilterWrap(
                      [
                        'Marassi',
                        'Hacienda White',
                        'Hacienda Bay',
                        'Seashell',
                        'Telal'
                      ],
                      selectedDestination,
                      (val) => setState(() => selectedDestination =
                          val == selectedDestination ? '' : val),
                    ),

                    const SizedBox(height: 28),

                    // Unit Type
                    _buildFilterSectionTitle(
                        AppLocalizations.of(context).app('filters.unitType')),
                    const SizedBox(height: 12),
                    _buildFilterWrap(
                      ['Villa', 'Chalet', 'Penthouse', 'Studio', 'Twin House'],
                      selectedUnitType,
                      (val) => setState(() => selectedUnitType =
                          val == selectedUnitType ? '' : val),
                    ),

                    const SizedBox(height: 28),

                    // Price Range
                    _buildFilterSectionTitle(
                        AppLocalizations.of(context).app('filters.priceRange')),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildPriceInput(
                              AppLocalizations.of(context).app('filters.min'),
                              (value) => minPrice = value,
                              ValueKey('min-$priceReset')),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child:
                              Text('-', style: TextStyle(color: Colors.grey)),
                        ),
                        Expanded(
                          child: _buildPriceInput(
                              AppLocalizations.of(context).app('filters.max'),
                              (value) => maxPrice = value,
                              ValueKey('max-$priceReset')),
                        ),
                      ],
                    ),

                    const SizedBox(height: 28),

                    // Rooms and Beds
                    _buildFilterSectionTitle(
                        AppLocalizations.of(context).app('filters.rooms')),
                    const SizedBox(height: 16),
                    _buildCounterRow(
                      AppLocalizations.of(context).app('filters.bedrooms'),
                      bedrooms,
                      () => setState(() {
                        if (bedrooms > 0) bedrooms--;
                      }),
                      () => setState(() {
                        bedrooms++;
                      }),
                    ),
                    const SizedBox(height: 16),
                    _buildCounterRow(
                      AppLocalizations.of(context).app('filters.beds'),
                      beds,
                      () => setState(() {
                        if (beds > 0) beds--;
                      }),
                      () => setState(() {
                        beds++;
                      }),
                    ),
                    const SizedBox(height: 16),
                    _buildCounterRow(
                      AppLocalizations.of(context).app('filters.bathrooms'),
                      bathrooms,
                      () => setState(() {
                        if (bathrooms > 0) bathrooms--;
                      }),
                      () => setState(() {
                        bathrooms++;
                      }),
                    ),

                    const SizedBox(height: 28),

                    // Amenities
                    _buildFilterSectionTitle(
                        AppLocalizations.of(context).app('filters.amenities')),
                    const SizedBox(height: 12),
                    _buildMultiSelectWrap(
                      [
                        'WiFi',
                        'Pool',
                        'Beach Access',
                        'Gym',
                        'Parking',
                        'Smart TV'
                      ],
                      selectedAmenities,
                      (val) {
                        setState(() {
                          if (selectedAmenities.contains(val)) {
                            selectedAmenities.remove(val);
                          } else {
                            selectedAmenities.add(val);
                          }
                        });
                      },
                    ),

                    const SizedBox(height: 8),
                  ],
                ),
              ),
              // Footer
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () {
                        setState(() {
                          bedrooms = 0;
                          beds = 0;
                          bathrooms = 0;
                          minPrice = '';
                          maxPrice = '';
                          priceReset++;
                          selectedDestination = '';
                          selectedUnitType = '';
                          selectedAmenities.clear();
                        });
                      },
                      child: Text(
                        AppLocalizations.of(context).app('filters.clearAll'),
                        style: AppFonts.manrope(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[700],
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        final minimum =
                            minPrice.isEmpty ? null : num.tryParse(minPrice);
                        final maximum =
                            maxPrice.isEmpty ? null : num.tryParse(maxPrice);
                        if ((minPrice.isNotEmpty &&
                                (minimum == null || minimum < 0)) ||
                            (maxPrice.isNotEmpty &&
                                (maximum == null || maximum < 0)) ||
                            (minimum != null &&
                                maximum != null &&
                                minimum > maximum)) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: Text(AppLocalizations.of(context)
                                  .app('filters.priceError'))));
                          return;
                        }
                        if (beds > 0 ||
                            ['Penthouse', 'Studio', 'Twin House']
                                .contains(selectedUnitType) ||
                            selectedAmenities.contains('Gym')) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: Text(AppLocalizations.of(context)
                                  .app('filters.unsupported'))));
                          return;
                        }
                        const amenityValues = {
                          'WiFi': 'wifi',
                          'Pool': 'pool',
                          'Beach Access': 'beach',
                          'Parking': 'parking',
                          'Smart TV': 'tv'
                        };
                        final filters = <String, String>{
                          if (selectedUnitType.isNotEmpty)
                            'type': selectedUnitType.toUpperCase(),
                          if (bedrooms > 0) 'bedrooms': '$bedrooms',
                          if (minimum != null) 'priceMin': '$minimum',
                          if (maximum != null) 'priceMax': '$maximum',
                          if (selectedAmenities.isNotEmpty)
                            'amenities': selectedAmenities
                                .map((a) => amenityValues[a]!)
                                .join(','),
                        };
                        Navigator.pop(context);
                        this.setState(() {
                          _selectedDestination = selectedDestination;
                          _propertyFilters = filters;
                          _minimumBathrooms = bathrooms;
                          _selectedFilter = 'All';
                          _properties = _propertiesRepository.fetchAll(
                              compound: selectedDestination, filters: filters);
                          _currentTab = 'STAYS';
                        });
                        if (_scrollController.hasClients) {
                          _scrollController.animateTo(0,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOut);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF711E20),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 32, vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        AppLocalizations.of(context)
                            .app('filters.showProperties'),
                        style: AppFonts.manrope(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilterSectionTitle(String title) {
    return Text(
      title,
      style: AppFonts.manrope(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: AppColors.onSurface,
      ),
    );
  }

  Widget _buildFilterWrap(
      List<String> options, String selectedValue, Function(String) onSelect) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: options.map((option) {
        final isSelected = option == selectedValue;
        return GestureDetector(
          onTap: () => onSelect(option),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected
                  ? const Color(0xFF711E20).withOpacity(0.1)
                  : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? const Color(0xFF711E20) : Colors.grey[300]!,
              ),
            ),
            child: Text(
              AppLocalizations.of(context)
                  .appOr('filters.unit.$option', option),
              style: AppFonts.manrope(
                fontSize: 14,
                color:
                    isSelected ? const Color(0xFF711E20) : AppColors.onSurface,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildMultiSelectWrap(List<String> options,
      List<String> selectedValues, Function(String) onSelect) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: options.map((option) {
        final isSelected = selectedValues.contains(option);
        return GestureDetector(
          onTap: () => onSelect(option),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected
                  ? const Color(0xFF711E20).withOpacity(0.1)
                  : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? const Color(0xFF711E20) : Colors.grey[300]!,
              ),
            ),
            child: Text(
              option,
              style: AppFonts.manrope(
                fontSize: 14,
                color:
                    isSelected ? const Color(0xFF711E20) : AppColors.onSurface,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPriceInput(
      String hint, ValueChanged<String> onChanged, Key key) {
    return TextField(
      key: key,
      onChanged: onChanged,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppFonts.manrope(color: Colors.grey),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF711E20)),
        ),
      ),
    );
  }

  Widget _buildCounterRow(String label, int value, VoidCallback onDecrement,
      VoidCallback onIncrement) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppFonts.manrope(
            fontSize: 15,
            color: AppColors.onSurface,
          ),
        ),
        Row(
          children: [
            GestureDetector(
              onTap: onDecrement,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: value > 0
                          ? const Color(0xFF711E20)
                          : Colors.grey[300]!),
                ),
                child: Icon(Icons.remove,
                    size: 16,
                    color: value > 0 ? const Color(0xFF711E20) : Colors.grey),
              ),
            ),
            const SizedBox(width: 16),
            SizedBox(
              width: 24,
              child: Text(
                value.toString(),
                textAlign: TextAlign.center,
                style: AppFonts.manrope(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 16),
            GestureDetector(
              onTap: onIncrement,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF711E20)),
                ),
                child:
                    const Icon(Icons.add, size: 16, color: Color(0xFF711E20)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // 2. THE MANAGED COLLECTION (Screenshot 2)
  Widget _buildManagedCollection(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context)
                .t('managed.eyebrow', fallback: 'Signature Properties')
                .toUpperCase(),
            style: AppFonts.manrope(
              fontSize: 8,
              fontWeight: FontWeight.w800,
              letterSpacing: 2,
              color: const Color(0xFF711E20),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  AppLocalizations.of(context)
                      .t('managed.title', fallback: 'The Managed Collection'),
                  style: AppFonts.cormorantGaramond(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryContainer,
                  ),
                ),
              ),
              _ScaleOnTap(
                onTap: () {
                  setState(() {
                    _selectedDestination = '';
                    _propertyFilters = {};
                    _minimumBathrooms = 0;
                    _selectedFilter = 'All';
                    _properties = _propertiesRepository.fetchAll();
                    _currentTab = 'STAYS';
                  });
                  if (_scrollController.hasClients) {
                    _scrollController.animateTo(
                      0,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                    );
                  }
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppLocalizations.of(context)
                          .t('common.viewAll', fallback: 'View All')
                          .toUpperCase(),
                      style: AppFonts.manrope(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                        color: const Color(0xFF711E20),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_forward_ios,
                        size: 10, color: Color(0xFF711E20)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            AppLocalizations.of(context).app('home.managedBody'),
            style: AppFonts.manrope(
              fontSize: 10,
              color: AppColors.outline,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),

          // Horizontal scroll for cards
          FutureBuilder<List<ApiProperty>>(
            future: _allProperties,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const AppSkeletonRow(count: 3, height: 210, width: 172);
              }
              if (snapshot.hasError) {
                return AppErrorView(
                  compact: true,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  message: describeError(snapshot.error!,
                      fallback: 'Could not load the managed collection.'),
                  onRetry: () => setState(() {
                    _allProperties = _propertiesRepository.fetchAll();
                  }),
                );
              }
              final properties =
                  (snapshot.data ?? []).where((p) => p.isManaged).toList();
              if (properties.isEmpty) {
                return AppEmptyState(
                  compact: true,
                  icon: Icons.villa_outlined,
                  title: AppLocalizations.of(context)
                      .app('home.managedEmptyTitle'),
                  message:
                      AppLocalizations.of(context).app('home.managedEmptyBody'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                );
              }
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(
                  children: [
                    for (var i = 0; i < properties.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: SizedBox(
                          width: MediaQuery.of(context).size.width * 0.4,
                          child: FadeInUp(
                            delay: 100 + i * 100,
                            child: _buildSmallCollectionCard(context,
                                property: properties[i]),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCollectionCard(
    BuildContext context, {
    required String imageUrl,
    required String title,
    required String location,
    required String price,
    required String badge,
    required String rating,
  }) {
    return _ScaleOnTap(
      onTap: () {
        Navigator.push(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) =>
                const PropertyDetailScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
              return FadeTransition(opacity: animation, child: child);
            },
          ),
        );
      },
      child: Container(
        height: 290,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          image: DecorationImage(
            image: CachedNetworkImageProvider(imageUrl),
            fit: BoxFit.cover,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2C1113).withOpacity(0.04),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
          border: Border.all(
              color: const Color(0xFFF1D6A7).withOpacity(0.2), width: 1),
        ),
        child: Stack(
          children: [
            Positioned(
              top: 14,
              left: 14,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1D6A7),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  badge,
                  style: AppFonts.manrope(
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                    color: AppColors.primaryContainer,
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius:
                      const BorderRadius.vertical(bottom: Radius.circular(24)),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withOpacity(0.8),
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppFonts.cormorantGaramond(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.location_on,
                            color: Colors.white70, size: 10),
                        const SizedBox(width: 4),
                        Text(
                          location,
                          style: AppFonts.manrope(
                            fontSize: 11,
                            color: Colors.white.withOpacity(0.7),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        _buildDetailChip('Chalet', null, isDark: true),
                        _buildDetailChip('2 BR', Icons.bed_outlined,
                            isDark: true),
                        _buildDetailChip('Up to 5', Icons.people_outline,
                            isDark: true),
                        _buildDetailChip('Floor 1', null, isDark: true),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        _buildAmenityChip('Smart TV'),
                        _buildAmenityChip('WiFi'),
                        _buildAmenityChip('coffee_machine'),
                        _buildAmenityChip('Shared Pool'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: price,
                                style: AppFonts.manrope(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: Colors.white,
                                ),
                              ),
                              TextSpan(
                                text: ' / night',
                                style: AppFonts.manrope(
                                  fontSize: 11,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1D6A7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.star,
                                  color: AppColors.primaryContainer, size: 10),
                              const SizedBox(width: 2),
                              Text(
                                rating,
                                style: AppFonts.manrope(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primaryContainer,
                                ),
                              ),
                            ],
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

  Widget _buildSmallCollectionCard(
    BuildContext context, {
    required ApiProperty property,
  }) {
    final imageUrl = property.photos.isEmpty ? '' : property.photos.first;
    final title = property.title;
    final location = property.compound;
    final price = 'EGP ${property.price}';
    return _ScaleOnTap(
      onTap: () {
        Navigator.push(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) =>
                PropertyDetailScreen(
              property: Property(
                id: property.id,
                title: property.title,
                location: property.compound,
                price: price,
                imageUrl: imageUrl,
                description: property.description,
                amenities: property.amenities,
                photos: property.photos,
                bedrooms: property.bedrooms,
                bathrooms: property.bathrooms,
                maxGuests: property.maxGuests,
                type: property.type,
              ),
            ),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
              return FadeTransition(opacity: animation, child: child);
            },
          ),
        );
      },
      child: Container(
        height: 240,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          image: DecorationImage(
            image: CachedNetworkImageProvider(imageUrl),
            fit: BoxFit.cover,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2C1113).withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ],
          border: Border.all(
              color: const Color(0xFFF1D6A7).withOpacity(0.1), width: 1),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.black.withOpacity(0.85),
              ],
            ),
          ),
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppFonts.cormorantGaramond(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 1),
              Text(
                location,
                style: AppFonts.manrope(
                  fontSize: 10,
                  color: Colors.white70,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  _buildDetailChip('Chalet', null, isDark: true),
                  _buildDetailChip('2 BR', Icons.bed_outlined, isDark: true),
                  _buildDetailChip('Up to 5', Icons.people_outline,
                      isDark: true),
                ],
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  _buildAmenityChip('Smart TV'),
                  _buildAmenityChip('WiFi'),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '$price ${AppLocalizations.of(context).t('common.perNight', fallback: '/ night')}',
                style: AppFonts.manrope(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFFDFBF7),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 3. BROWSE BY CATEGORY (Screenshot 3)
  Widget _buildCategoriesSection(BuildContext context) {
    final categories = [
      {
        'title': 'Luxury Villas',
        'subtitle': 'Private estates with infinity pools & full staff',
        'image':
            'https://images.unsplash.com/photo-1613490493576-7fde63acd811?auto=format&fit=crop&w=600&q=80'
      },
      {
        'title': 'Cozy Chalets',
        'subtitle': 'Intimate retreats steps from the shore',
        'image':
            'https://images.unsplash.com/photo-1518780664697-55e3ad937233?auto=format&fit=crop&w=600&q=80'
      },
      {
        'title': 'Beachfront Homes',
        'subtitle': 'Wake to the Mediterranean at your doorstep',
        'image':
            'https://images.unsplash.com/photo-1582719508461-905c673771fd?auto=format&fit=crop&w=600&q=80'
      },
      {
        'title': 'Restaurants & Cafes',
        'subtitle': 'The coast\'s most coveted tables',
        'image':
            'https://images.unsplash.com/photo-1555396273-367ea4eb4db5?auto=format&fit=crop&w=600&q=80'
      },
      {
        'title': 'Boutique Hotels',
        'subtitle': 'Curated stays with bespoke service',
        'image':
            'https://images.unsplash.com/photo-1542314831-c6a4d27ce66f?auto=format&fit=crop&w=600&q=80'
      },
      {
        'title': 'Wellness Retreats',
        'subtitle': 'Spas and mindfulness centers by the sea',
        'image':
            'https://images.unsplash.com/photo-1544367567-0f2fcb009e0b?auto=format&fit=crop&w=600&q=80'
      },
      {
        'title': 'Exclusive Clubs',
        'subtitle': 'Private access to premier beach clubs',
        'image':
            'https://images.unsplash.com/photo-1573843981267-be1999ff37cd?auto=format&fit=crop&w=600&q=80'
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.of(context)
                    .t('categories.eyebrow', fallback: 'Browse by Category')
                    .toUpperCase(),
                style: AppFonts.manrope(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                  color: const Color(0xFF711E20),
                ),
              ),
              const SizedBox(height: 6),
              RichText(
                text: TextSpan(
                  style: AppFonts.cormorantGaramond(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryContainer,
                  ),
                  children: [
                    TextSpan(
                        text:
                            '${AppLocalizations.of(context).t('categories.title', fallback: 'Find your')} '),
                    TextSpan(
                      text: AppLocalizations.of(context)
                          .t('categories.titleEm', fallback: 'retreat'),
                      style: AppFonts.cormorantGaramond(
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w300,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                // The floating chat button lives in this lane; keep the copy
                // out from under it.
                padding: const EdgeInsetsDirectional.only(end: 56),
                child: Text(
                  AppLocalizations.of(context).app('home.categoriesBody'),
                  style: AppFonts.manrope(
                    fontSize: 10,
                    color: AppColors.outline,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 200,
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            itemBuilder: (context, index) {
              final cat = categories[index];
              return FadeInUp(
                  delay: 200 + (index * 100),
                  child: Container(
                    width: 170,
                    margin: const EdgeInsets.only(right: 16),
                    child: _ScaleOnTap(
                      onTap: () {
                        const types = {
                          'Luxury Villas': 'VILLA',
                          'Cozy Chalets': 'CHALET',
                          'Beachfront Homes': 'HOME',
                          'Restaurants & Cafes': 'RESTAURANT',
                        };
                        final type = types[cat['title']];
                        if (type == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                                content: Text(AppLocalizations.of(context)
                                    .app('home.categorySoon'))),
                          );
                          return;
                        }
                        setState(() {
                          _selectedStay = cat['title']!;
                          _selectedDestination = '';
                          _minimumBathrooms = 0;
                          _selectedFilter = 'All';
                          _propertyFilters = {'type': type};
                          _properties = _propertiesRepository.fetchAll(
                              filters: _propertyFilters);
                          _currentTab = 'STAYS';
                        });
                        if (_scrollController.hasClients) {
                          _scrollController.animateTo(0,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOut);
                        }
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          image: DecorationImage(
                            image: CachedNetworkImageProvider(cat['image']!),
                            fit: BoxFit.cover,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF2C1113).withOpacity(0.04),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            )
                          ],
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black.withOpacity(0.75),
                              ],
                            ),
                          ),
                          padding: const EdgeInsets.all(14),
                          child: Stack(
                            children: [
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 28, // leave space for the arrow button
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppLocalizations.of(context)
                                          .app('cat.${cat['title']}'),
                                      style: AppFonts.cormorantGaramond(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      AppLocalizations.of(context)
                                          .app('catSub.${cat['title']}'),
                                      style: AppFonts.manrope(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w400,
                                        color: Colors.white.withOpacity(0.75),
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Container(
                                  width: 24,
                                  height: 24,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white,
                                  ),
                                  child: const Icon(
                                    Icons.arrow_outward,
                                    size: 12,
                                    color: Color(0xFF711E20),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ));
            },
          ),
        ),
      ],
    );
  }

  // 4. EXCLUSIVE COMMUNITIES (Screenshot 4)
  Widget _buildFeaturedCompounds(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context)
                .t('compounds.eyebrow', fallback: 'Exclusive Communities')
                .toUpperCase(),
            style: AppFonts.manrope(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 2,
              color: const Color(0xFF711E20),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            AppLocalizations.of(context)
                .t('compounds.title', fallback: 'Featured Compounds'),
            style: AppFonts.cormorantGaramond(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.primaryContainer,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            AppLocalizations.of(context).app('home.compoundsBody'),
            style: AppFonts.manrope(
              fontSize: 10,
              color: AppColors.outline,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          FutureBuilder<List<Compound>>(
            future: _compounds,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const AppSkeletonRow(count: 3, height: 170, width: 150);
              }
              if (snapshot.hasError) {
                return AppErrorView(
                  compact: true,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  message: describeError(snapshot.error!,
                      fallback: AppLocalizations.of(context)
                          .app('home.compoundsError')),
                  onRetry: () =>
                      setState(() => _compounds = _compoundsRepository.fetch()),
                );
              }
              final compounds = snapshot.data ?? [];
              if (compounds.isEmpty) {
                return AppEmptyState(
                  compact: true,
                  icon: Icons.location_city_outlined,
                  title: AppLocalizations.of(context)
                      .app('home.compoundsEmptyTitle'),
                  message: AppLocalizations.of(context)
                      .app('home.compoundsEmptyBody'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                );
              }
              return SizedBox(
                height: 170,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: compounds.length,
                  itemBuilder: (context, index) {
                    final c = compounds[index];
                    return FadeInUp(
                      delay: 300 + (index * 100),
                      child: Container(
                        width: 250,
                        margin: const EdgeInsets.only(right: 16),
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(
                              0xFFF2F6FA), // Light blue-grey background
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFF711E20).withOpacity(0.05),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c.name,
                                  style: AppFonts.cormorantGaramond(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF711E20),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  AppLocalizations.of(context).t(
                                      'compounds.listings',
                                      fallback: '${c.propertyCount} Listings',
                                      params: {'count': '${c.propertyCount}'}),
                                  style: AppFonts.manrope(
                                    fontSize: 11,
                                    color: const Color(0xFF564241),
                                    height: 1.4,
                                  ),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  _selectedDestination = c.name;
                                  _propertyFilters = {};
                                  _minimumBathrooms = 0;
                                  _selectedFilter = 'All';
                                  _properties = _propertiesRepository.fetchAll(
                                      compound: c.name);
                                  _currentTab = 'STAYS';
                                });
                                if (_scrollController.hasClients) {
                                  _scrollController.animateTo(
                                    0,
                                    duration: const Duration(milliseconds: 300),
                                    curve: Curves.easeOut,
                                  );
                                }
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    AppLocalizations.of(context)
                                        .t('compounds.viewListings',
                                            fallback: 'View Listings')
                                        .toUpperCase(),
                                    style: AppFonts.manrope(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.8,
                                      color: const Color(0xFF711E20),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.arrow_forward,
                                    size: 10,
                                    color: Color(0xFF711E20),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // 5. THE COASTLINE, MAPPED (Screenshot 5)
  Widget _buildCoastlineMap(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context)
                .t('mapPreview.eyebrow', fallback: 'The Coastline, Mapped')
                .toUpperCase(),
            style: AppFonts.manrope(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 2,
              color: const Color(0xFF711E20),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: AppFonts.cormorantGaramond(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryContainer,
                    ),
                    children: [
                      TextSpan(
                          text:
                              '${AppLocalizations.of(context).t('mapPreview.title', fallback: 'Explore the')} \n'),
                      TextSpan(
                        text: AppLocalizations.of(context)
                            .t('mapPreview.titleEm', fallback: 'North Coast'),
                        style: AppFonts.cormorantGaramond(
                          fontStyle: FontStyle.italic,
                          fontWeight: FontWeight.w300,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _ScaleOnTap(
                onTap: () => launchUrl(
                  Uri.parse('https://justsahel.com/properties'),
                  mode: LaunchMode.externalApplication,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppLocalizations.of(context)
                          .t('mapPreview.openMap', fallback: 'Open Full Map')
                          .toUpperCase(),
                      style: AppFonts.manrope(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: const Color(0xFF711E20),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_forward,
                        size: 10, color: Color(0xFF711E20)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'From Sidi Abdel Rahman to Marsa Matruh — every property pinned where it stands. Browse the Sahel by geography and find your stretch of shore.',
            style: AppFonts.manrope(
              fontSize: 10,
              color: AppColors.outline,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),

          // Stylized Vector Map Container in Flutter
          Container(
            height: 200,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFFF1D6A7).withOpacity(0.3),
                width: 1.5,
              ),
              color: const Color(0xFFE5F1F9), // Light sea blue
            ),
            child: Stack(
              children: [
                // Land Body Graphic
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  height: 90,
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Color(0xFFFAF7F0), // Sand/Beige color
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(22),
                        bottomRight: Radius.circular(22),
                      ),
                    ),
                  ),
                ),
                // Wavy Shoreline border
                Positioned(
                  bottom: 85,
                  left: 0,
                  right: 0,
                  child: ClipPath(
                    clipper: _WaveClipper(),
                    child: Container(
                      height: 15,
                      color: const Color(0xFFFAF7F0),
                    ),
                  ),
                ),
                // Coastal labels
                Positioned(
                  bottom: 25,
                  left: 30,
                  child: Text(
                    'Marsa Matruh',
                    style: AppFonts.cormorantGaramond(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF897270),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 40,
                  left: 140,
                  child: Text(
                    'Sidi Abdel Rahman',
                    style: AppFonts.cormorantGaramond(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF897270),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 30,
                  right: 30,
                  child: Text(
                    'El Alamein',
                    style: AppFonts.cormorantGaramond(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF897270),
                    ),
                  ),
                ),
                // Interactive Pins
                Positioned(
                  top: 75,
                  left: 50,
                  child: _buildMapPin('Almaza Bay', 'EGP 9.5K'),
                ),
                Positioned(
                  top: 60,
                  left: 160,
                  child: _buildMapPin('Hacienda', 'EGP 12K'),
                ),
                Positioned(
                  top: 80,
                  right: 60,
                  child: _buildMapPin('Marassi', 'EGP 18.5K'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapPin(String compoundName, String price) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF711E20),
            borderRadius: BorderRadius.circular(100),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 4,
              ),
            ],
          ),
          child: Text(
            price,
            style: AppFonts.manrope(
              color: Colors.white,
              fontSize: 8.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const Icon(Icons.arrow_drop_down, color: Color(0xFF711E20), size: 14),
      ],
    );
  }

  // 6. BEYOND THE FOUR WALLS (Screenshot 6)
  Widget _buildJustSahelDifference(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context)
                .t('concierge.eyebrow', fallback: 'The Just Sahel Difference')
                .toUpperCase(),
            style: AppFonts.manrope(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 2,
              color: const Color(0xFF711E20),
            ),
          ),
          const SizedBox(height: 6),
          RichText(
            text: TextSpan(
              style: AppFonts.cormorantGaramond(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryContainer,
              ),
              children: [
                TextSpan(
                    text:
                        '${AppLocalizations.of(context).t('concierge.title', fallback: 'Beyond the')} '),
                TextSpan(
                  text: AppLocalizations.of(context)
                      .t('concierge.titleEm', fallback: 'Four Walls'),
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
            AppLocalizations.of(context).t('concierge.description',
                fallback:
                    "We don't just provide keys; we provide access. Our concierge team curates exclusive experiences."),
            style: AppFonts.manrope(
              fontSize: 10,
              color: AppColors.outline,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),

          // Image with overlay Butler/Concierge box
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: CachedNetworkImage(
                  imageUrl:
                      'https://images.unsplash.com/photo-1540555700478-4be289fbecef?auto=format&fit=crop&w=800&q=80',
                  height: 200,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                bottom: 12,
                left: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF711E20).withOpacity(0.92),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.15),
                        ),
                        child: const Icon(Icons.notifications_active_outlined,
                            color: Colors.white, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.of(context).t(
                                  'concierge.cardTitle',
                                  fallback: 'Private Concierge'),
                              style: AppFonts.cormorantGaramond(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppLocalizations.of(context).t(
                                  'concierge.cardText',
                                  fallback:
                                      'From private chefs to yacht bookings, we manage the details so you can enjoy the moment.'),
                              style: AppFonts.manrope(
                                fontSize: 10,
                                color: Colors.white.withOpacity(0.8),
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // List Items
          _buildDifferenceItem(
            icon: Icons.flatware_outlined,
            title: AppLocalizations.of(context)
                .t('concierge.services.dining',
                    fallback: 'In-Villa Gourmet Dining')
                .toUpperCase(),
          ),
          const SizedBox(height: 12),
          _buildDifferenceItem(
            icon: Icons.directions_boat_outlined,
            title: AppLocalizations.of(context)
                .t('concierge.services.yacht', fallback: 'Charter Yacht Access')
                .toUpperCase(),
          ),
          const SizedBox(height: 12),
          _buildDifferenceItem(
            icon: Icons.spa_outlined,
            title: AppLocalizations.of(context)
                .t('concierge.services.wellness',
                    fallback: 'Wellness & Spa Retreats')
                .toUpperCase(),
          ),
          const SizedBox(height: 20),

          // Button
          _ScaleOnTap(
            onTap: () => launchUrl(
              Uri.parse('https://justsahel.com/contact'),
              mode: LaunchMode.externalApplication,
            ),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFF711E20),
                borderRadius: BorderRadius.circular(100),
              ),
              child: Center(
                child: Text(
                  AppLocalizations.of(context)
                      .t('concierge.cta',
                          fallback: 'Explore Concierge Services')
                      .toUpperCase(),
                  style: AppFonts.manrope(
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    letterSpacing: 1,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDifferenceItem({required IconData icon, required String title}) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Color(0xFFE5F1F9), // Light blue circle
          ),
          child: Icon(icon, color: const Color(0xFF396283), size: 18),
        ),
        const SizedBox(width: 14),
        Text(
          title,
          style: AppFonts.manrope(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            color: AppColors.primaryContainer,
          ),
        ),
      ],
    );
  }

  // 7. FOOTER & NEWSLETTER (Screenshot 7)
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
                const TextSpan(text: 'Stay close to the '),
                TextSpan(
                  text: 'coast.',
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
                    controller: _newsletterEmail,
                    keyboardType: TextInputType.emailAddress,
                    style: AppFonts.manrope(
                      color: Colors.white,
                      fontSize: 12,
                    ),
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context).t(
                          'footer.emailPlaceholder',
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
                _ScaleOnTap(
                  onTap: _subscribe,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1D6A7),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          AppLocalizations.of(context)
                              .t('common.subscribe', fallback: 'Subscribe')
                              .toUpperCase(),
                          style: AppFonts.manrope(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF2C1113),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_forward,
                            size: 10, color: Color(0xFF2C1113)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 14),
            child: Text(
              AppLocalizations.of(context).t('footer.subscribeNote',
                  fallback:
                      'We send fewer than 6 emails a year. Unsubscribe any time.'),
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
                AppLocalizations.of(context)
                    .t('footer.location', fallback: 'Sahel · Egypt')
                    .toUpperCase(),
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
                    AppLocalizations.of(context).app('footer.forGuests'), [
                  'Stays',
                  'Experiences',
                  'Renters Guide',
                  'Safety & Trust',
                ]),
              ),
              Expanded(
                child: _buildFooterLinkCategory(
                    AppLocalizations.of(context).app('footer.forOwners'), [
                  'List Property',
                  'Owner Resources',
                  'Management',
                  'Pricing',
                ]),
              ),
              Expanded(
                child: _buildFooterLinkCategory(
                    AppLocalizations.of(context).app('footer.company'), [
                  'About Us',
                  'Press',
                  'Careers',
                  'Contact',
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
                    children: const [
                      TextSpan(text: '© 2026 JustSahel — We\'ve got you '),
                      TextSpan(
                        text: 'Covered.',
                        style: TextStyle(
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
                      AppLocalizations.of(context).app('footer.verified')),
                  const SizedBox(height: 4),
                  _buildFooterBadge(Icons.lock_outline,
                      AppLocalizations.of(context).app('footer.securePay')),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFF1D6A7).withOpacity(0.25)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: const Color(0xFFF1D6A7), size: 10),
          const SizedBox(width: 4),
          Text(
            text,
            style: AppFonts.manrope(
              color: Colors.white60,
              fontSize: 7.5,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  // 8. WEB-STYLE CAPSULE BOTTOM NAVIGATION BAR
  Widget _buildBottomNav(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      margin: const EdgeInsets.symmetric(
          horizontal: 16), // Add some margin from screen edges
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
              // Navigation Texts
              Expanded(
                  child: _buildBottomNavText('EXPLORE',
                      _currentTab == 'EXPLORE', 'assets/icons/house.gif',
                      label: AppLocalizations.of(context)
                          .t('nav.explore', fallback: 'EXPLORE'))),
              Expanded(
                  child: _buildBottomNavText('STAYS', _currentTab == 'STAYS',
                      'assets/icons/calendar-time.gif',
                      label: AppLocalizations.of(context)
                          .t('nav.stays', fallback: 'STAYS'))),
              Expanded(
                  child: _buildBottomNavText(
                      'EXPERIENCES', false, 'assets/icons/rate.gif',
                      label: AppLocalizations.of(context)
                          .t('nav.experiences', fallback: 'EXPERIENCES'))),
              Expanded(
                  child: _buildBottomNavText('FAVOURITES',
                      _currentTab == 'FAVOURITES', 'assets/icons/like.gif',
                      label: AppLocalizations.of(context)
                          .t('nav.favorites', fallback: 'FAVOURITES'))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavText(String text, bool isActive, String iconPath,
      {String? label}) {
    return _ScaleOnTap(
      onTap: () {
        if (text == 'EXPLORE') {
          setState(() {
            _currentTab = 'EXPLORE';
            _activeDropdown = null;
          });
          if (_scrollController.hasClients) {
            _scrollController.animateTo(0,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut);
          }
        } else if (text == 'STAYS') {
          setState(() {
            _currentTab = 'STAYS';
            _activeDropdown = null;
            _selectedDestination = '';
            _propertyFilters = {};
            _minimumBathrooms = 0;
            _properties = _propertiesRepository.fetchAll();
          });
          if (_scrollController.hasClients) {
            _scrollController.animateTo(0,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut);
          }
        } else if (text == 'EXPERIENCES') {
          Navigator.push<String>(
            context,
            PageRouteBuilder(
              pageBuilder: (context, animation, secondaryAnimation) =>
                  const EventsScreen(),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) =>
                      FadeTransition(opacity: animation, child: child),
            ),
          ).then((value) {
            if (value != null) {
              setState(() {
                _currentTab = value;
                _activeDropdown = null;
              });
              if (_scrollController.hasClients) {
                _scrollController.animateTo(0,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut);
              }
            }
          });
        } else if (text == 'FAVOURITES') {
          setState(() {
            _currentTab = 'FAVOURITES';
            _activeDropdown = null;
          });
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
              label ?? text,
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

  Widget _buildStaysSegment(BuildContext context) {
    Widget segment(String label, String mode) {
      final isSelected = _staysMode == mode;
      return GestureDetector(
        onTap: () => setState(() => _staysMode = mode),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 9),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF711E20) : Colors.white,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF711E20)
                  : const Color(0xFFF1D6A7).withOpacity(0.5),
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
          child: Text(
            label,
            style: AppFonts.manrope(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.6,
              color: isSelected ? Colors.white : const Color(0xFF2C1113),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
          24, MediaQuery.of(context).padding.top + 12, 24, 8),
      child: Row(
        children: [
          segment(
              AppLocalizations.of(context).t('nav.stays', fallback: 'Stays'),
              'STAYS'),
          const SizedBox(width: 8),
          segment(
              AppLocalizations.of(context)
                  .t('nav.forSale', fallback: 'For sale'),
              'SALE'),
        ],
      ),
    );
  }

  Widget _buildStaysHeroSection(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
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
            AppLocalizations.of(context)
                .t('hero.eyebrow', fallback: 'The Curated Sanctuary')
                .toUpperCase(),
            style: AppFonts.manrope(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.5,
              color: const Color(0xFF711E20),
            ),
          ),
          const SizedBox(height: 10),
          RichText(
            text: TextSpan(
              style: AppFonts.cormorantGaramond(
                fontSize: 30,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF2C1113),
                height: 1.1,
              ),
              children: [
                TextSpan(
                    text:
                        '${AppLocalizations.of(context).t('properties.title1', fallback: 'Escape to the')}\n'),
                TextSpan(
                  text: AppLocalizations.of(context)
                      .t('properties.title2', fallback: 'Sahel Shore.'),
                  style: AppFonts.cormorantGaramond(
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w300,
                    color: const Color(0xFF711E20),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Search Bar Placeholder (floating search bar is positioned on top of this space)
          const SizedBox(height: 44),
        ],
      ),
    );
  }

  Widget _buildStaysFiltersAndSort(BuildContext context) {
    final filters = [
      'All',
      'Beachfront',
      'Private Villas',
      'Pool Houses',
      'Penthouse',
      'Compounds'
    ];
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Filter Chips (Scrollable row)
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
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFF711E20)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(100),
                              border: Border.all(
                                color: isSelected
                                    ? const Color(0xFF711E20)
                                    : const Color(0xFFF1D6A7).withOpacity(0.5),
                              ),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: const Color(0xFF711E20)
                                            .withOpacity(0.2),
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
                                  filter,
                                  style: AppFonts.manrope(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: isSelected
                                        ? Colors.white
                                        : AppColors.onSurfaceVariant,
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
                //const SizedBox(width: 16),
                // Sort by Dropdown
              ],
            ),
            const SizedBox(
              height: 15,
            ),
            Row(
              children: [
                Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(
                        color: const Color(0xFFF1D6A7).withOpacity(0.35)),
                  ),
                  child: Row(
                    children: [
                      Text(
                        '${AppLocalizations.of(context).t('properties.sort.label', fallback: 'Sort by').toUpperCase()} ',
                        style: AppFonts.manrope(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.outline,
                        ),
                      ),
                      Text(
                        AppLocalizations.of(context)
                            .t('properties.sort.newest', fallback: 'Newest'),
                        style: AppFonts.manrope(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF711E20),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.keyboard_arrow_down,
                          size: 12, color: Color(0xFF711E20)),
                    ],
                  ),
                ),
              ],
            )
          ],
        ));
  }

  Widget _buildStaysGridSection(BuildContext context) {
    return FutureBuilder<List<ApiProperty>>(
      future: _properties,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          final width = MediaQuery.of(context).size.width;
          return AppSkeletonGrid(
            crossAxisCount: width > 1200 ? 4 : (width > 800 ? 3 : 2),
            childAspectRatio: 0.62,
            padding: const EdgeInsets.symmetric(horizontal: 24),
          );
        }
        if (snapshot.hasError) {
          return AppErrorView(
            message: describeError(snapshot.error!,
                fallback: AppLocalizations.of(context).app('home.staysError')),
            onRetry: () => setState(
              () => _properties = _propertiesRepository.fetchAll(
                compound:
                    _selectedDestination.isEmpty ? null : _selectedDestination,
                filters: _propertyFilters,
              ),
            ),
          );
        }
        final filteredStays = (snapshot.data ?? []).where((stay) {
          if (stay.bathrooms < _minimumBathrooms) return false;
          if (_selectedFilter == 'All') return true;
          if (_selectedFilter == 'Beachfront')
            return stay.amenities.contains('beach');
          if (_selectedFilter == 'Private Villas') return stay.type == 'VILLA';
          if (_selectedFilter == 'Pool Houses')
            return stay.amenities.contains('pool');
          if (_selectedFilter == 'Penthouse') return false;
          if (_selectedFilter == 'Compounds') return stay.compound.isNotEmpty;
          return true;
        }).toList();
        if (filteredStays.isEmpty) {
          return Center(
              child: Text(AppLocalizations.of(context).t('properties.noMatches',
                  fallback: 'No properties match.')));
        }

        double screenWidth = MediaQuery.of(context).size.width;
        int crossAxisCount =
            screenWidth > 1200 ? 4 : (screenWidth > 800 ? 3 : 2);
        double widthPerItem =
            (screenWidth - 48 - (crossAxisCount - 1) * 16) / crossAxisCount;

        // Cards size to their own content. The old fixed cell height stretched the
        // short ones and left a white block between the chips and the price.
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Wrap(
            spacing: 16,
            runSpacing: 24,
            children: [
              for (final stay in filteredStays)
                SizedBox(
                  width: widthPerItem,
                  child: FadeInUp(
                    delay: 200 + (filteredStays.indexOf(stay) * 100),
                    child: _buildStayCard(context, {
                      'title': stay.title,
                      'location': stay.compound,
                      'price': 'EGP ${stay.price}',
                      'imageUrl': stay.photos.isEmpty ? '' : stay.photos.first,
                      'tag': stay.type,
                      'rating': '',
                      'description': stay.description,
                      'amenities': stay.amenities.join(','),
                      'bedrooms': '${stay.bedrooms}',
                      'guests': '${stay.maxGuests}',
                      'bathrooms': '${stay.bathrooms}',
                      'photos': stay.photos.join('\n'),
                      'id': stay.id,
                    }),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStayCard(BuildContext context, Map<String, String> stay) {
    return _ScaleOnTap(
      onTap: () {
        Navigator.push(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) =>
                PropertyDetailScreen(
              property: Property(
                id: stay['id'],
                title: stay['title']!,
                location: stay['location']!,
                price: stay['price']!,
                imageUrl: stay['imageUrl']!,
                description: stay['description'] ?? '',
                amenities: (stay['amenities'] ?? '')
                    .split(',')
                    .where((s) => s.isNotEmpty)
                    .toList(),
                photos: (stay['photos'] ?? '')
                    .split('\n')
                    .where((s) => s.isNotEmpty)
                    .toList(),
                bedrooms: int.tryParse(stay['bedrooms'] ?? ''),
                bathrooms: int.tryParse(stay['bathrooms'] ?? ''),
                maxGuests: int.tryParse(stay['guests'] ?? ''),
                type: stay['tag'],
              ),
            ),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) =>
                    FadeTransition(opacity: animation, child: child),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2C1113).withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(
            color: const Color(0xFFF1D6A7).withOpacity(0.2),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Stack
            AspectRatio(
              aspectRatio: 1.15,
              child: ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag: 'stay-${stay['id']}-0',
                      child: CachedNetworkImage(
                        imageUrl: stay['imageUrl']!,
                        fit: BoxFit.cover,
                        placeholder: (context, url) =>
                            Container(color: Colors.grey[100]),
                        errorWidget: (context, url, error) =>
                            const Icon(Icons.error),
                      ),
                    ),
                    // Tag Badge
                    Positioned(
                      top: 10,
                      left: 10,
                      child: GestureDetector(
                        onTap: () => _saveFavorite(stay['id']!),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF711E20),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            stay['tag']!,
                            style: AppFonts.manrope(
                              fontSize: 7.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Favorite Button - reads the shared saved state, taps toggle it
                    Positioned(
                      top: 6,
                      right: 6,
                      child: GestureDetector(
                        onTap: () async {
                          final id = stay['id'];
                          if (id == null || id.isEmpty) return;
                          try {
                            await favoritesController.toggle(id);
                          } catch (_) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                    content: Text(AppLocalizations.of(context).t(
                                        'common.actionFailed',
                                        fallback:
                                            'Could not update favourites.'))),
                              );
                            }
                          }
                        },
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.9),
                            shape: BoxShape.circle,
                          ),
                          child: ListenableBuilder(
                            listenable: favoritesController,
                            builder: (context, _) => Icon(
                              favoritesController.isSaved(stay['id'])
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              size: 14,
                              color: const Color(0xFF711E20),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Text Details - the card follows its content so the price sits
            // right under the chips.
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              stay['title']!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppFonts.cormorantGaramond(
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF2C1113),
                              ),
                            ),
                          ),
                          if ((stay['rating'] ?? '').isNotEmpty)
                            Row(
                              children: [
                                const Icon(Icons.star,
                                    color: Color(0xFFF1D6A7), size: 10),
                                const SizedBox(width: 2),
                                Text(
                                  stay['rating']!,
                                  style: AppFonts.manrope(
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF2C1113),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined,
                              color: Colors.grey, size: 10),
                          const SizedBox(width: 2),
                          Expanded(
                            child: Text(
                              stay['location']!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppFonts.manrope(
                                fontSize: 9.5,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          _buildDetailChip(stay['tag'] ?? '', null),
                          _buildDetailChip(
                              '${stay['bedrooms']} BR', Icons.bed_outlined),
                          _buildDetailChip(
                              'Up to ${stay['guests']}', Icons.people_outline),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          for (final amenity in (stay['amenities'] ?? '')
                              .split(',')
                              .where((s) => s.isNotEmpty)
                              .take(3))
                            _buildAmenityChip(amenity),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        stay['price']!,
                        style: AppFonts.manrope(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF711E20),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Text(
                        AppLocalizations.of(context)
                            .t('common.perNight', fallback: '/ night'),
                        style: AppFonts.manrope(
                          fontSize: 8,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ],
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
        border: Border.all(
            color: isDark
                ? Colors.white.withOpacity(0.5)
                : AppColors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon,
                size: 10,
                color: isDark ? Colors.white : AppColors.onSurfaceVariant),
            const SizedBox(width: 2),
          ],
          Text(
            label,
            style: AppFonts.manrope(
                fontSize: 8.5,
                color: isDark ? Colors.white : AppColors.onSurfaceVariant,
                fontWeight: FontWeight.w600),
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
        style: AppFonts.manrope(
            fontSize: 8.5,
            color: const Color(0xFF33B7A0),
            fontWeight: FontWeight.w600),
      ),
    );
  }
}

// 9. WAVE CLIPPER FOR COASTLINE MAP DESIGN
class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    var path = Path();
    path.lineTo(0, size.height);

    // Wave 1
    var controlPoint1 = Offset(size.width / 5, 0);
    var endPoint1 = Offset(size.width * 2 / 5, size.height / 2);
    path.quadraticBezierTo(
        controlPoint1.dx, controlPoint1.dy, endPoint1.dx, endPoint1.dy);

    // Wave 2
    var controlPoint2 = Offset(size.width * 3 / 5, size.height);
    var endPoint2 = Offset(size.width, size.height / 3);
    path.quadraticBezierTo(
        controlPoint2.dx, controlPoint2.dy, endPoint2.dx, endPoint2.dy);

    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

// PREMIUM SPRINGY MICRO-INTERACTION BUTTON WRAPPER
class _ScaleOnTap extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;

  const _ScaleOnTap({
    required this.child,
    required this.onTap,
  });

  @override
  State<_ScaleOnTap> createState() => _ScaleOnTapState();
}

class _ScaleOnTapState extends State<_ScaleOnTap>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      lowerBound: 0.96, // Luxurious bouncy micro-interaction feel
      upperBound: 1.0,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _controller.reverse(),
      onTapUp: (_) {
        _controller.forward();
        widget.onTap();
      },
      onTapCancel: () => _controller.forward(),
      child: ScaleTransition(
        scale: _controller,
        child: widget.child,
      ),
    );
  }
}
