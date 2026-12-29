import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/models/property_model.dart';
import '../../data/favorites_controller.dart';
import '../../data/favorites_repository.dart';
import '../../data/reviews_repository.dart';
import '../../../../core/widgets/fade_in_up.dart';
import '../../../auth/data/auth_repository.dart';
import 'reservation_screen.dart';
import '../../../../core/navigation/app_page_route.dart';
import '../../../../core/network/api_failure.dart';
import '../../../../core/ui/app_skeleton.dart';
import '../../../../core/ui/app_photo_gallery.dart';

class PropertyDetailScreen extends StatefulWidget {
  final Property? property;

  const PropertyDetailScreen({super.key, this.property});

  @override
  State<PropertyDetailScreen> createState() => _PropertyDetailScreenState();
}

class _PropertyDetailScreenState extends State<PropertyDetailScreen> {
  int _currentImageIndex = 0;
  bool _savingFavorite = false;

  final ReviewsRepository _reviews = ReviewsRepository();
  final TextEditingController _reviewComment = TextEditingController();
  List<PropertyReview> _reviewItems = const [];
  bool _reviewsLoading = true;
  bool _postingReview = false;
  int _draftRating = 5;

  @override
  void initState() {
    super.initState();
    favoritesController.ensureLoaded();
    _loadReviews();
  }

  Future<void> _loadReviews() async {
    final id = widget.property?.id;
    if (id == null || id.isEmpty) {
      setState(() => _reviewsLoading = false);
      return;
    }
    try {
      final items = await _reviews.list(id);
      if (!mounted) return;
      setState(() {
        _reviewItems = items;
        _reviewsLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _reviewsLoading = false);
    }
  }

  Future<void> _postReview() async {
    final id = widget.property?.id;
    if (id == null || id.isEmpty) return;
    final comment = _reviewComment.text.trim();
    if (comment.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).app('pd.reviewShort'))),
      );
      return;
    }
    setState(() => _postingReview = true);
    try {
      await _reviews.create(propertyId: id, rating: _draftRating, comment: comment);
      _reviewComment.clear();
      await _loadReviews();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).app('pd.reviewThanks'))),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('pd.reviewFailed')))),
      );
    } finally {
      if (mounted) setState(() => _postingReview = false);
    }
  }

  double get _averageRating {
    if (_reviewItems.isEmpty) return 0;
    final total = _reviewItems.fold<int>(0, (sum, review) => sum + review.rating);
    return total / _reviewItems.length;
  }

  Future<void> _saveFavorite() async {
    final id = widget.property?.id;
    if (id == null || id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).app('pd.unavailable'))),
      );
      return;
    }
    if (_savingFavorite) return;
    _savingFavorite = true;
    try {
      final saved = await favoritesController.toggle(id);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(saved
            ? AppLocalizations.of(context).app('pd.savedFavourite')
            : AppLocalizations.of(context).t('pd.removedFavourite', fallback: 'Removed from favourites.'))),
      );
    } on ApiException catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('pd.saveFailed')))),
      );
    } finally {
      _savingFavorite = false;
    }
  }

  @override
  void dispose() {
    _reviews.dispose();
    _reviewComment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeroGallery(context),
                _buildContentCanvas(context),
              ],
            ),
          ),

          // Inline Sticky Booking Card
          Positioned(
            bottom: 32 + MediaQuery.of(context).padding.bottom,
            left: 16,
            right: 16,
            child: _buildBookingCard(context),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroGallery(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final List<String> images = widget.property != null
        ? (widget.property!.photos.isNotEmpty
            ? widget.property!.photos
            : [widget.property!.imageUrl])
        : [
      'https://lh3.googleusercontent.com/aida-public/AB6AXuC5DKEWcgWAEVSnz36QDH28YdWB6l64_k-k_YSW4DFyTWaReloYc44Yqdf1NB055AW3JnPHFunOSIYU9lZ2q6UIV8jcXSIjjvHfhABChgeWLGuzB173Efxe_esEkYLL_dxQe1eAKU2Tw6t-pmL633v579rJTiCr1C7yBvcJG1_IkXQje4skdZF5QelfJdPyGLoc96ORdRrLI4YZwkc8jYxSqfpxdXBcV9neuIsTl64JnFIfAyudo9CHr_fHdH0tkSXvFDewv1vFNWc',
      'https://images.unsplash.com/photo-1600596542815-ffad4c1539a9?auto=format&fit=crop&w=800&q=80',
      'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?auto=format&fit=crop&w=800&q=80',
      'https://images.unsplash.com/photo-1512917774080-9991f1c4c750?auto=format&fit=crop&w=800&q=80',
    ];

    return SizedBox(
      height: 480,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Gallery: swipe through the photos, dots under them.
          AppPhotoGallery(
            photos: images,
            heroTag: 'stay-${widget.property?.id}-0',
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(32),
              bottomRight: Radius.circular(32),
            ),
            showIndicator: false,
            onPageChanged: (index) => setState(() => _currentImageIndex = index),
          ),
          
          // Gradient Overlay
          IgnorePointer(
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
                    Colors.black.withOpacity(0.85),
                  ],
                  stops: const [0.0, 0.4, 1.0],
                ),
              ),
            ),
          ),

          // Content Overlay
          Container(
            padding: EdgeInsets.fromLTRB(24, topPadding + 16, 24, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.15),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white.withOpacity(0.3)),
                        ),
                        child: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 16),
                      ),
                    ),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () async {
                            final id = widget.property?.id ?? '';
                            final url = id.isNotEmpty
                                ? 'https://justsahel.com/properties/$id'
                                : 'https://justsahel.com/properties';
                            await Clipboard.setData(ClipboardData(text: url));
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(AppLocalizations.of(context).app('pd.linkCopied')),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.15),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white.withOpacity(0.3)),
                            ),
                            child: const Icon(Icons.share, color: Colors.white, size: 18),
                          ),
                        ),
                        const SizedBox(width: 12),
                        GestureDetector(
                          onTap: _saveFavorite,
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.15),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white.withOpacity(0.3)),
                            ),
                            child: ListenableBuilder(
                              listenable: favoritesController,
                              builder: (context, _) {
                                final saved = favoritesController.isSaved(widget.property?.id);
                                return Icon(
                                  saved ? Icons.favorite : Icons.favorite_border,
                                  color: saved ? const Color(0xFFF1D6A7) : Colors.white,
                                  size: 18,
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1D6A7),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        widget.property?.type == null ||
                                widget.property!.type!.isEmpty
                            ? AppLocalizations.of(context).app('pd.premiumSanctuary')
                            : AppLocalizations.of(context).t('saleEnums.type.${widget.property!.type}',
                                fallback: widget.property!.type!),
                        style: AppFonts.manrope(
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2,
                          color: const Color(0xFF2C1113),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    RichText(
                      text: TextSpan(
                        style: AppFonts.cormorantGaramond(
                          fontSize: 36,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          height: 1.1,
                        ),
                        children: [
                          TextSpan(text: widget.property != null ? widget.property!.title : 'The Ivory Sands\n'),
                          TextSpan(
                            text: widget.property != null ? '' : 'Retreat',
                            style: AppFonts.cormorantGaramond(
                              fontStyle: FontStyle.italic,
                              fontWeight: FontWeight.w300,
                              color: const Color(0xFFFDFBF7),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(Icons.location_on, color: Color(0xFFF1D6A7), size: 16),
                        const SizedBox(width: 4),
                        Text(
                          widget.property?.location ?? 'North Coast, Sidi Abd El Rahman',
                          style: AppFonts.manrope(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withOpacity(0.9),
                          ),
                        ),
                        const Spacer(),
                        if (widget.property == null) Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(100),
                            border: Border.all(color: Colors.white.withOpacity(0.3)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.star, color: Color(0xFFF1D6A7), size: 14),
                              const SizedBox(width: 4),
                              Text(
                                '4.96',
                                style: AppFonts.manrope(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    // Page Indicator
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(images.length, (index) {
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: _currentImageIndex == index ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: _currentImageIndex == index
                                ? const Color(0xFFF1D6A7)
                                : Colors.white.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        );
                      }),
                    ),
                  ],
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

  Widget _buildContentCanvas(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Property Stats Bento
          const SizedBox(height: 32),
          Row(
            children: [
              Expanded(child: _buildStatCard(Icons.bed, '${widget.property?.bedrooms ?? 4}',
                  AppLocalizations.of(context).t('propertyDetail.attributes.bedrooms', fallback: 'Bedrooms').toUpperCase())),
              const SizedBox(width: 12),
              Expanded(child: _buildStatCard(Icons.bathtub, '${widget.property?.bathrooms ?? 3}',
                  AppLocalizations.of(context).t('propertyDetail.attributes.bathrooms', fallback: 'Bathrooms').toUpperCase())),
              const SizedBox(width: 12),
              Expanded(child: _buildStatCard(widget.property == null ? Icons.straighten : Icons.people_outline, '${widget.property?.maxGuests ?? 320}', widget.property == null
                      ? AppLocalizations.of(context).app('pd.sqm')
                      : AppLocalizations.of(context).app('pd.guests'))),
            ],
          ),

          // Description
          const SizedBox(height: 48),
          RichText(
            text: TextSpan(
              style: AppFonts.cormorantGaramond(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF2C1113),
              ),
              children: [
                TextSpan(text: AppLocalizations.of(context).app('pd.experiencePrefix')),
                TextSpan(
                  text: AppLocalizations.of(context).app('pd.experienceEm'),
                  style: AppFonts.cormorantGaramond(
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w300,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            (widget.property?.description.trim().isNotEmpty ?? false)
                ? widget.property!.description
                : AppLocalizations.of(context).t('propertyDetail.narrative1',
                    fallback:
                        'Designed as a rhythmic continuation of the shoreline.',
                    params: {'name': widget.property?.title ?? ''}),
            style: AppFonts.manrope(
              fontSize: 13.5,
              height: 1.6,
              color: Colors.grey[700],
            ),
          ),
          if (widget.property?.description.trim().isEmpty ?? true) ...[
            const SizedBox(height: 12),
            Text(
              AppLocalizations.of(context).t('propertyDetail.narrative2',
                  fallback:
                      'Every sunrise here feels intentional. Curated seclusion with a full concierge.'),
              style: AppFonts.manrope(
                fontSize: 13.5,
                height: 1.6,
                color: Colors.grey[700],
              ),
            ),
          ],

          // Amenities
          const SizedBox(height: 48),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              RichText(
                text: TextSpan(
                  style: AppFonts.cormorantGaramond(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF2C1113),
                  ),
                  children: [
                    TextSpan(text: AppLocalizations.of(context).app('pd.amenitiesPrefix')),
                    TextSpan(
                      text: AppLocalizations.of(context).app('pd.amenitiesEm'),
                      style: AppFonts.cormorantGaramond(
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w300,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                AppLocalizations.of(context).app('pd.showAll'),
                style: AppFonts.manrope(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                  color: const Color(0xFF711E20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          GridView.count(
            crossAxisCount: MediaQuery.of(context).size.width > 900 ? 4 : (MediaQuery.of(context).size.width > 600 ? 3 : 2),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 24,
            crossAxisSpacing: 16,
            childAspectRatio: 3,
            padding: EdgeInsets.zero,
            children: widget.property != null
                ? widget.property!.amenities.map((amenity) => _buildAmenityItem(Icons.check_circle_outline, amenity)).toList()
                : [
                    _buildAmenityItem(Icons.pool, AppLocalizations.of(context).app('pd.amenityPool')),
                    _buildAmenityItem(Icons.wifi, AppLocalizations.of(context).app('pd.amenityWifi')),
                    _buildAmenityItem(Icons.kitchen, AppLocalizations.of(context).app('pd.amenityKitchen')),
                    _buildAmenityItem(Icons.ac_unit, AppLocalizations.of(context).app('pd.amenityAc')),
                  ],
          ),

          // Location Map
          const SizedBox(height: 48),
          RichText(
            text: TextSpan(
              style: AppFonts.cormorantGaramond(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF2C1113),
              ),
              children: [
                TextSpan(text: AppLocalizations.of(context).app('pd.locationPrefix')),
                TextSpan(
                  text: AppLocalizations.of(context).app('pd.locationEm'),
                  style: AppFonts.cormorantGaramond(
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w300,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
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
                if (widget.property == null) Positioned(
                  top: 75,
                  left: 50,
                  child: _buildMapPin('Almaza Bay', 'EGP 9.5K'),
                ),
                if (widget.property == null) Positioned(
                  top: 60,
                  left: 160,
                  child: _buildMapPin('Hacienda', 'EGP 12K'),
                ),
                if (widget.property == null) Positioned(
                  top: 80,
                  right: 60,
                  child: _buildMapPin('Marassi', 'EGP 18.5K'),
                ),
              ],
            ),
          ),
          FadeInUp(delay: 120, child: _buildReviewsSection(context)),
          const SizedBox(height: 160), // Extra space for sticky booking card
        ],
      ),
    );
  }

  Widget _buildReviewsSection(BuildContext context) {
    final count = _reviewItems.length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context).app('pd.guestReviews'),
            style: AppFonts.manrope(
              fontSize: 10,
              letterSpacing: 1.5,
              color: const Color(0xFF897270),
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                AppLocalizations.of(context).app('pd.whatGuests'),
                style: AppFonts.cormorantGaramond(fontSize: 30, color: const Color(0xFF711E20)),
              ),
              Text(
                AppLocalizations.of(context).app('pd.whatGuestsEm'),
                style: AppFonts.cormorantGaramond(
                  fontSize: 30,
                  color: const Color(0xFF711E20),
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_reviewsLoading)
            const AppSkeletonRows(
              count: 2,
              height: 58,
              padding: EdgeInsets.symmetric(vertical: 12),
            )
          else ...[
            Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  Icon(
                    i <= _averageRating.round() ? Icons.star : Icons.star_border,
                    size: 16,
                    color: const Color(0xFF715C16),
                  ),
                const SizedBox(width: 8),
                Text(
                  count == 0
                      ? AppLocalizations.of(context).app('pd.noReviews')
                      : AppLocalizations.of(context).app(
                          count == 1 ? 'pd.ratingSummaryOne' : 'pd.ratingSummary',
                          params: {
                            'rating': _averageRating.toStringAsFixed(1),
                            'count': '$count',
                          },
                        ),
                  style: AppFonts.manrope(fontSize: 12, color: const Color(0xFF564241)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            for (final review in _reviewItems)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF897270).withOpacity(0.25)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            review.userName,
                            style: AppFonts.manrope(fontSize: 13, fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Row(
                          children: [
                            for (var i = 1; i <= 5; i++)
                              Icon(
                                i <= review.rating ? Icons.star : Icons.star_border,
                                size: 13,
                                color: const Color(0xFF715C16),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      review.comment,
                      style: AppFonts.manrope(fontSize: 13, color: const Color(0xFF564241)),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context).app('pd.writeReview'),
              style: AppFonts.manrope(
                fontSize: 10,
                letterSpacing: 1.5,
                color: const Color(0xFF897270),
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: _postingReview ? null : () => setState(() => _draftRating = i),
                    icon: Icon(
                      i <= _draftRating ? Icons.star : Icons.star_border,
                      size: 22,
                      color: const Color(0xFF715C16),
                    ),
                  ),
              ],
            ),
            TextField(
              controller: _reviewComment,
              maxLines: 3,
              enabled: !_postingReview,
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context).app('pd.reviewHint'),
                hintStyle: AppFonts.manrope(fontSize: 14, color: const Color(0xFF897270)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFD9CFC9)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF711E20)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _postingReview ? null : _postReview,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF711E20),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: Text(
                _postingReview ? AppLocalizations.of(context).app('pd.posting')
                    : AppLocalizations.of(context).app('pd.postReview'),
                style: AppFonts.manrope(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatCard(IconData icon, String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF1D6A7).withOpacity(0.6)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2C1113).withOpacity(0.04),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: const Color(0xFF711E20), size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: AppFonts.manrope(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF2C1113),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppFonts.manrope(
              fontSize: 8,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAmenityItem(IconData icon, String label) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFF711E20).withOpacity(0.05),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: const Color(0xFF711E20), size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: AppFonts.manrope(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF2C1113),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildBookingCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: const Color(0xFFF1D6A7).withOpacity(0.5)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2C1113).withOpacity(0.12),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: widget.property?.price ?? 'EGP 12,500',
                      style: AppFonts.cormorantGaramond(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF2C1113),
                      ),
                    ),
                    TextSpan(
                      text: AppLocalizations.of(context).app('pd.perNight'),
                      style: AppFonts.manrope(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  const Icon(Icons.calendar_month, size: 10, color: Color(0xFF711E20)),
                  const SizedBox(width: 4),
                  Text(
                    widget.property == null
                        ? '${AppLocalizations.of(context).t('propertyDetail.checkInDate', fallback: 'Dec 12, 2026')} - ${AppLocalizations.of(context).t('propertyDetail.checkOutDate', fallback: 'Dec 18, 2026')}'
                        : AppLocalizations.of(context).app('pd.selectDates'),
                    style: AppFonts.manrope(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                      color: const Color(0xFF711E20),
                    ),
                  ),
                ],
              ),
            ],
          ),
          ElevatedButton(
            onPressed: () async {
              final property = widget.property;
              if (property?.id == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(AppLocalizations.of(context).app('pd.unavailable'))),
                );
                return;
              }
              final created = await Navigator.push<bool>(
                context,
                AppPageRoute(builder: (_) => ReservationScreen(property: property!)),
              );
              if (!context.mounted || created != true) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(AppLocalizations.of(context).app('pd.bookedToast'))),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2C1113),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(100),
              ),
              elevation: 0,
            ),
            child: Text(
              AppLocalizations.of(context).app('pd.reserve'),
              style: AppFonts.manrope(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFF1D6A7),
                letterSpacing: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    var path = Path();
    path.lineTo(0, size.height);
    
    // Wave 1
    var controlPoint1 = Offset(size.width / 5, 0);
    var endPoint1 = Offset(size.width * 2 / 5, size.height / 2);
    path.quadraticBezierTo(controlPoint1.dx, controlPoint1.dy, endPoint1.dx, endPoint1.dy);

    // Wave 2
    var controlPoint2 = Offset(size.width * 3 / 5, size.height);
    var endPoint2 = Offset(size.width, size.height / 3);
    path.quadraticBezierTo(controlPoint2.dx, controlPoint2.dy, endPoint2.dx, endPoint2.dy);
    
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
