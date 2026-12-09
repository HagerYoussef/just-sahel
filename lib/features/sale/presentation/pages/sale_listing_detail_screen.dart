import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../core/widgets/fade_in_up.dart';
import '../../data/sale_listings_repository.dart';
import '../../../../core/network/api_failure.dart';
import '../../../../core/ui/app_error_view.dart';
import '../../../../core/ui/app_skeleton.dart';
import '../../../../core/ui/app_photo_gallery.dart';

/// One home for sale, mirroring the web's sale listing detail page.
class SaleListingDetailScreen extends StatefulWidget {
  const SaleListingDetailScreen({
    super.key,
    required this.listingId,
    this.initial,
    this.repository,
  });

  final String listingId;
  final SaleListing? initial;
  final SaleListingsRepository? repository;

  @override
  State<SaleListingDetailScreen> createState() => _SaleListingDetailScreenState();
}

class _SaleListingDetailScreenState extends State<SaleListingDetailScreen> {
  late final SaleListingsRepository _repository;
  late SaleListing? _listing = widget.initial;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? SaleListingsRepository();
    if (_listing == null) {
      _load();
    } else {
      _refresh();
    }
  }

  @override
  void dispose() {
    _repository.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    await _refresh();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _refresh() async {
    try {
      final listing = await _repository.detail(widget.listingId);
      if (!mounted) return;
      setState(() {
        _listing = listing;
        _error = null;
      });
    } catch (error) {
      if (!mounted || _listing != null) return;
      setState(() => _error =
          describeError(error, fallback: AppLocalizations.of(context).app('sale.loadOneFailed')));
    }
  }

  String _price(SaleListing listing) {
    if (listing.priceOnRequest || listing.price == null) return AppLocalizations.of(context).app('sale.priceOnRequest');
    final digits = listing.price!.round().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return 'EGP $buffer';
  }

  /// Enum codes arrive from the API; the website shows them through its own
  /// locale file, so look the same keys up before falling back to the code.
  String _enumText(String value) {
    if (value.isEmpty) return '';
    final l10n = AppLocalizations.of(context);
    for (final group in const [
      'type',
      'finishing',
      'delivery',
      'payment',
      'market',
      'purpose',
      'listingStatus',
    ]) {
      final text = l10n.t('saleEnums.$group.$value', fallback: '');
      if (text.isNotEmpty) return text;
    }
    return _label(value);
  }

  String _label(String value) {
    if (value.isEmpty) return '';
    return value
        .replaceAll('_', ' ')
        .toLowerCase()
        .split(' ')
        .map((word) => word.isEmpty ? word : word[0].toUpperCase() + word.substring(1))
        .join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final listing = _listing;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF2C1113)),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          AppLocalizations.of(context).app('sale.homeForSale'),
          style: AppFonts.cormorantGaramond(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
      ),
      body: _loading && listing == null
          ? const SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppSkeleton(height: 240, radius: 18),
                  SizedBox(height: 20),
                  AppSkeleton(width: 220, height: 22),
                  SizedBox(height: 12),
                  AppSkeleton(width: 150, height: 12),
                  SizedBox(height: 20),
                  AppSkeleton(height: 90, radius: 16),
                ],
              ),
            )
          : listing == null
              ? Center(
                  child: AppErrorView(
                    message: _error ?? AppLocalizations.of(context).app('sale.loadOneFailed'),
                    onRetry: _load,
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: 32),
                  children: [
                    _buildGallery(listing),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FadeInUp(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    listing.title.isEmpty ? AppLocalizations.of(context).app('sale.homeForSale') : listing.title,
                                    style: AppFonts.cormorantGaramond(
                                      fontSize: 28,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF2C1113),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _price(listing),
                                  style: AppFonts.manrope(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.location_on_outlined,
                                  size: 15, color: Color(0xFF897270)),
                              const SizedBox(width: 4),
                              Text(
                                listing.compound.isEmpty ? AppLocalizations.of(context).app('sale.northCoast') : listing.compound,
                                style: AppFonts.manrope(
                                    fontSize: 13, color: AppColors.onSurfaceVariant),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              if (_enumText(listing.type).isNotEmpty)
                                _spec(Icons.home_outlined, _enumText(listing.type)),
                              if (listing.bedrooms > 0)
                                _spec(Icons.bed_outlined,
                                    AppLocalizations.of(context).t('saleDetail.facts.bedrooms',
                                        fallback: 'Bedrooms')),
                              if (listing.bathrooms > 0)
                                _spec(Icons.bathtub_outlined,
                                    AppLocalizations.of(context).t('saleDetail.facts.bathrooms',
                                        fallback: 'Bathrooms')),
                              if (listing.areaM2 > 0)
                                _spec(Icons.crop_square,
                                    AppLocalizations.of(context).t('saleDetail.facts.areaValue',
                                        fallback: '${listing.areaM2.round()} m²',
                                        params: {
                                          'n': '${listing.areaM2.round()}'
                                        })),
                              if (_enumText(listing.finishing).isNotEmpty)
                                _spec(Icons.format_paint_outlined,
                                    _enumText(listing.finishing)),
                              if (_enumText(listing.market).isNotEmpty)
                                _spec(Icons.sell_outlined,
                                    _enumText(listing.market)),
                            ],
                          ),
                          if (listing.description.isNotEmpty) ...[
                            const SizedBox(height: 24),
                            FadeInUp(
                              delay: 80,
                              child: Text(
                                AppLocalizations.of(context).app('sale.about'),
                                style: AppFonts.cormorantGaramond(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF2C1113),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              listing.description,
                              style: AppFonts.manrope(
                                fontSize: 13,
                                height: 1.6,
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF1EA),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: const Color(0xFFDCC0BE)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.support_agent,
                                        color: AppColors.primary, size: 22),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        '${AppLocalizations.of(context).t('saleLead.title', fallback: 'Interested in this')} '
                                        '${AppLocalizations.of(context).t('saleLead.titleEm', fallback: 'home?')} '
                                        '${AppLocalizations.of(context).t('saleLead.help', fallback: 'Our team will call you; your details are never shared with the seller.')}',
                                        style: AppFonts.manrope(
                                          fontSize: 13,
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton(
                                    onPressed: () => _openEnquiry(listing),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: AppColors.onPrimary,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(24),
                                      ),
                                    ),
                                    child: Text(
                                      AppLocalizations.of(context).app('sale.registerCta'),
                                      style: AppFonts.manrope(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 1.2,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }

  Future<void> _openEnquiry(SaleListing listing) async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final email = TextEditingController();
    final message = TextEditingController();
    var sending = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.of(context).app('sale.registerTitle'),
                style: AppFonts.cormorantGaramond(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppLocalizations.of(context).app('sale.registerBody'),
                style: AppFonts.manrope(fontSize: 12, color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              for (final field in [
                [AppLocalizations.of(context).app('sale.yourName'), name, TextInputType.name],
                [
                  AppLocalizations.of(context).t('saleLead.phone', fallback: 'Phone').toUpperCase(),
                  phone,
                  TextInputType.phone
                ],
                [
                  AppLocalizations.of(context).t('saleLead.email', fallback: 'Email').toUpperCase(),
                  email,
                  TextInputType.emailAddress
                ],
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    controller: field[1] as TextEditingController,
                    keyboardType: field[2] as TextInputType,
                    style: AppFonts.manrope(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: field[0] as String,
                      hintStyle: AppFonts.manrope(fontSize: 12, color: AppColors.outline),
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFDCC0BE)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.primary),
                      ),
                    ),
                  ),
                ),
              TextField(
                controller: message,
                maxLines: 3,
                style: AppFonts.manrope(fontSize: 14),
                decoration: InputDecoration(
                  hintText: AppLocalizations.of(context).app('sale.notesHint'),
                  hintStyle: AppFonts.manrope(fontSize: 12, color: AppColors.outline),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFDCC0BE)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.primary),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: sending
                      ? null
                      : () async {
                          if (name.text.trim().isEmpty ||
                              phone.text.trim().isEmpty ||
                              email.text.trim().isEmpty) {
                            ScaffoldMessenger.of(sheetContext).showSnackBar(
                              SnackBar(content: Text(AppLocalizations.of(context).app('sale.formIncomplete')),
                              ),
                            );
                            return;
                          }
                          setSheetState(() => sending = true);
                          try {
                            await _repository.registerInterest(
                              listingId: listing.id,
                              name: name.text,
                              phone: phone.text,
                              email: email.text,
                              message: message.text,
                            );
                            if (!sheetContext.mounted) return;
                            Navigator.of(sheetContext).pop();
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(AppLocalizations.of(context).app('sale.enquirySent')),
                              ),
                            );
                          } catch (error) {
                            if (!sheetContext.mounted) return;
                            setSheetState(() => sending = false);
                            ScaffoldMessenger.of(sheetContext).showSnackBar(
                              SnackBar(
                                content: Text(describeError(
                                  error,
                                  fallback: AppLocalizations.of(context).app('sale.enquiryFailed'),
                                )),
                              ),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: Text(
                    sending
                        ? AppLocalizations.of(context).t('saleLead.submitting', fallback: 'Sending…')
                            .toUpperCase()
                        : AppLocalizations.of(context).t('saleLead.submit', fallback: "I'm interested")
                            .toUpperCase(),
                    style: AppFonts.manrope(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGallery(SaleListing listing) {
    final photos = listing.photos.isNotEmpty
        ? listing.photos
        : (listing.coverUrl.isEmpty ? const <String>[] : <String>[listing.coverUrl]);
    if (photos.isEmpty) {
      return const SizedBox(
        height: 260,
        width: double.infinity,
        child: ColoredBox(
          color: Color(0xFFF2E9E3),
          child: Icon(Icons.home_outlined, size: 48, color: Color(0xFF897270)),
        ),
      );
    }
    return SizedBox(
      height: 260,
      child: AppPhotoGallery(
        photos: photos,
        heroTag: 'sale-${listing.id}-0',
        placeholderIcon: Icons.home_outlined,
      ),
    );
  }


  Widget _spec(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDCC0BE)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppFonts.manrope(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
