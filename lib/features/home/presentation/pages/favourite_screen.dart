import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/fade_in_up.dart';
import 'property_detail_screen.dart';
import '../../data/models/property_model.dart';
import '../../data/favorites_controller.dart';
import '../../data/favorites_repository.dart';
import '../../data/properties_repository.dart';
import '../../../../core/network/api_failure.dart';
import '../../../../core/ui/app_error_view.dart';
import '../../../../core/ui/app_skeleton.dart';
import '../../../../core/ui/press_scale.dart';
import '../../../../core/ui/staggered.dart';
import '../../../../l10n/app_localizations.dart';

class FavouriteScreen extends StatefulWidget {
  final VoidCallback onExplorePressed;

  const FavouriteScreen({
    super.key,
    required this.onExplorePressed,
    this.repository,
  });

  /// Let tests supply canned data instead of calling the API.
  final FavoritesRepository? repository;

  @override
  State<FavouriteScreen> createState() => _FavouriteScreenState();
}

class _FavouriteScreenState extends State<FavouriteScreen> {
  String _activeTab = 'STAYS';

  late final FavoritesRepository _repository =
      widget.repository ?? FavoritesRepository();
  final List<Map<String, String>> _favoriteStays = [];
  final List<Map<String, dynamic>> _favoriteExperiences = [];
  final Set<String> _removing = {};
  bool _loading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    if (widget.repository == null) _repository.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final items = await _repository.list();
      if (!mounted) return;
      setState(() {
        _favoriteStays
          ..clear()
          ..addAll(items.map(_toCard));
      });
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage =
            describeError(error, fallback: 'Could not load your saved stays.'));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, String> _toCard(ApiProperty p) => {
        'id': p.id,
        'title': p.title,
        'location': p.compound,
        'price': 'EGP ${p.price}',
        'imageUrl': p.photos.isEmpty ? '' : p.photos.first,
        'photos': p.photos.join('\n'),
        'tag': p.type,
        'rating': '',
        'description': p.description,
        'amenities': p.amenities.join(','),
        'bedrooms': '${p.bedrooms}',
        'bathrooms': '${p.bathrooms}',
        'guests': '${p.maxGuests}',
      };

  Future<void> _removeStay(int index) async {
    final id = _favoriteStays[index]['id']!;
    if (!_removing.add(id)) return;
    try {
      await _repository.remove(id);
      if (mounted)
        setState(() => _favoriteStays.removeWhere((item) => item['id'] == id));
      favoritesController.refresh();
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(describeError(error,
                  fallback: AppLocalizations.of(context)
                      .app('favorites.removeFailed')))),
        );
    } finally {
      _removing.remove(id);
    }
  }

  void _removeExperience(int index) {
    setState(() {
      _favoriteExperiences.removeAt(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    // Material so the screen inherits the app's text style even when it is
    // opened on its own; a bare Container leaves text with no inherited style.
    return Material(
      color: Colors.transparent,
      child: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFFBF9F6),
              Color(0xFFF6EFF2),
              Color(0xFFEFEFF7),
            ],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Section
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 20,
                          height: 1,
                          color: const Color(0xFFDCC0BE),
                        ),
                        SizedBox(width: 8),
                        Text(
                          AppLocalizations.of(context)
                              .app('favorites.eyebrow')
                              .toUpperCase(),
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
                              fontSize: 36,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF711E20),
                            ),
                          ),
                          TextSpan(
                            text: 'favourites.',
                            style: AppFonts.cormorantGaramond(
                              fontSize: 36,
                              fontWeight: FontWeight.w500,
                              fontStyle: FontStyle.italic,
                              color: const Color(0xFF711E20),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      AppLocalizations.of(context).app('favorites.body'),
                      style: AppFonts.manrope(
                        fontSize: 13,
                        color: const Color(0xFF2C1113).withOpacity(0.6),
                      ),
                    ),
                  ],
                ),
              ),

              // Tab Switcher
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(
                      color: const Color(0xFFF1D6A7).withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildTabButton('STAYS', _favoriteStays.length),
                      ),
                      Expanded(
                        child: _buildTabButton(
                            'EXPERIENCES', _favoriteExperiences.length),
                      ),
                    ],
                  ),
                ),
              ),

              // Main Content Area
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: _activeTab == 'STAYS'
                      ? _buildStaysTab(context)
                      : _buildExperiencesTab(context),
                ),
              ),
              SizedBox(height: bottomPadding + 90), // Bottom nav spacing
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabButton(String tabName, int count) {
    final isSelected = _activeTab == tabName;
    return GestureDetector(
      onTap: () {
        setState(() {
          _activeTab = tabName;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF711E20) : Colors.transparent,
          borderRadius: BorderRadius.circular(100),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF711E20).withOpacity(0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  )
                ]
              : null,
        ),
        child: Center(
          child: Text(
            '$tabName ($count)',
            style: AppFonts.manrope(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
              color: isSelected
                  ? Colors.white
                  : const Color(0xFF2C1113).withOpacity(0.6),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStaysTab(BuildContext context) {
    if (_loading) {
      final screenWidth = MediaQuery.of(context).size.width;
      final crossAxisCount =
          screenWidth > 1200 ? 4 : (screenWidth > 800 ? 3 : 2);
      return AppSkeletonGrid(
        crossAxisCount: crossAxisCount,
        childAspectRatio: 0.62,
        padding: EdgeInsets.fromLTRB(24, 16, 24, 24),
      );
    }
    if (_errorMessage != null) {
      return AppErrorView(message: _errorMessage!, onRetry: _load);
    }
    if (_favoriteStays.isEmpty) {
      return _buildEmptyState(
        icon: Icons.favorite_border,
        title: AppLocalizations.of(context).app('favorites.emptyStaysTitle'),
        subtitle: AppLocalizations.of(context).app('favorites.emptyStaysBody'),
        buttonText: 'EXPLORE STAYS',
      );
    }

    double screenWidth = MediaQuery.of(context).size.width;
    int crossAxisCount = screenWidth > 1200 ? 4 : (screenWidth > 800 ? 3 : 2);
    double widthPerItem =
        (screenWidth - 48 - (crossAxisCount - 1) * 16) / crossAxisCount;

    // Cards size to their own content. The old fixed cell height stretched the
    // short ones and left a white block between the chips and the price.
    return SingleChildScrollView(
      key: const ValueKey('stays_grid'),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Wrap(
        spacing: 16,
        runSpacing: 24,
        children: [
          for (var index = 0; index < _favoriteStays.length; index++)
            SizedBox(
              width: widthPerItem,
              child: _buildStayCard(context, _favoriteStays[index], index),
            ),
        ],
      ),
    );
  }

  Widget _buildStayCard(
      BuildContext context, Map<String, String> stay, int index) {
    return PressScale(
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
                    CachedNetworkImage(
                      imageUrl: stay['imageUrl']!,
                      fit: BoxFit.cover,
                      placeholder: (context, url) =>
                          Container(color: Colors.grey[100]),
                      errorWidget: (context, url, error) =>
                          const Icon(Icons.error),
                    ),
                    Positioned(
                      top: 10,
                      left: 10,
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
                    Positioned(
                      top: 6,
                      right: 6,
                      child: GestureDetector(
                        onTap: () => _removeStay(index),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.95),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              )
                            ],
                          ),
                          child: const Icon(
                            Icons.favorite,
                            size: 14,
                            color: Color(0xFF711E20),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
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
                      SizedBox(width: 2),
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

  Widget _buildExperiencesTab(BuildContext context) {
    if (_favoriteExperiences.isEmpty) {
      return _buildEmptyState(
        icon: Icons.spa_outlined,
        title:
            AppLocalizations.of(context).app('favorites.emptyExperiencesTitle'),
        subtitle:
            AppLocalizations.of(context).app('favorites.emptyExperiencesBody'),
        buttonText: 'EXPLORE EXPERIENCES',
      );
    }

    return ListView.builder(
      key: const ValueKey('experiences_list'),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      itemCount: _favoriteExperiences.length,
      itemBuilder: (context, index) {
        final experience = _favoriteExperiences[index];
        return FadeInUp(
          delay: index * 100,
          child: _buildExperienceCard(context, experience, index),
        );
      },
    );
  }

  Widget _buildExperienceCard(
      BuildContext context, Map<String, dynamic> experience, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      height: 180,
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
          Expanded(
            flex: 2,
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(15),
                bottomLeft: Radius.circular(15),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: experience['imageUrl']!,
                    fit: BoxFit.cover,
                    placeholder: (context, url) =>
                        Container(color: Colors.grey[100]),
                    errorWidget: (context, url, error) =>
                        const Icon(Icons.error),
                  ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.tertiaryFixed.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        experience['tag'] ?? 'TRENDING',
                        style: AppFonts.manrope(
                          fontSize: 7,
                          fontWeight: FontWeight.bold,
                          color: AppColors.onTertiaryFixed,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              experience['category'],
                              style: AppFonts.manrope(
                                fontSize: 8,
                                fontWeight: FontWeight.w800,
                                color: AppColors.secondary,
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => _removeExperience(index),
                            child: const Icon(
                              Icons.favorite,
                              size: 14,
                              color: Color(0xFF711E20),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        experience['title'],
                        style: AppFonts.cormorantGaramond(
                          fontSize: 16,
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
                          _buildDetailChip('Music', Icons.music_note_outlined),
                          _buildDetailChip('Food', Icons.restaurant_outlined),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          _buildAmenityChip('VIP Access'),
                        ],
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
                            Text(
                              experience['date'],
                              style: AppFonts.manrope(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey[700],
                              ),
                            ),
                            const SizedBox(height: 2),
                            RichText(
                              text: TextSpan(
                                style: AppFonts.manrope(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryContainer,
                                ),
                                children: [
                                  TextSpan(text: 'EGP ${experience['price']}'),
                                  TextSpan(
                                    text: ' / person',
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
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: AppColors.secondaryContainer.withOpacity(0.5),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.arrow_outward,
                          size: 12,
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

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    required String buttonText,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFFF1D6A7).withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 48,
                color: const Color(0xFF711E20),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              title,
              style: AppFonts.cormorantGaramond(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF2C1113),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: AppFonts.manrope(
                fontSize: 13,
                color: const Color(0xFF2C1113).withOpacity(0.55),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: widget.onExplorePressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF711E20),
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
              child: Text(
                buttonText,
                style: AppFonts.manrope(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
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
