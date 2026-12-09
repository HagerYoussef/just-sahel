import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/network/api_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../core/ui/app_empty_state.dart';
import '../../../../core/ui/app_error_view.dart';
import '../../../../core/ui/app_skeleton.dart';
import '../../../../core/ui/press_scale.dart';
import '../../../../core/ui/staggered.dart';
import '../../data/sale_listings_repository.dart';
import 'sale_listing_detail_screen.dart';

/// The sort orders the website offers on its For Sale page.
const Map<String, String> kSaleSorts = {
  'newest': 'Newest first',
  'priceAsc': 'Price: low to high',
  'priceDesc': 'Price: high to low',
  'areaDesc': 'Largest first',
};

/// The price bands the filter sheet offers, in EGP.
const List<Map<String, Object?>> kSalePriceBands = [
  {'label': 'Under 5M', 'key': 'sale.band.under5', 'min': null, 'max': 5000000},
  {'label': '5M - 10M', 'key': 'sale.band.5to10', 'min': 5000000, 'max': 10000000},
  {'label': '10M - 20M', 'key': 'sale.band.10to20', 'min': 10000000, 'max': 20000000},
  {'label': '20M and up', 'key': 'sale.band.over20', 'min': 20000000, 'max': null},
];

/// The sale types the API accepts, with the label shown on a chip.
const Map<String, String> kSaleTypes = {
  'VILLA': 'Villa',
  'TWIN_HOUSE': 'Twin house',
  'TOWNHOUSE': 'Townhouse',
  'CHALET': 'Chalet',
  'APARTMENT': 'Apartment',
  'PENTHOUSE': 'Penthouse',
  'DUPLEX': 'Duplex',
  'STUDIO': 'Studio',
  'CABIN': 'Cabin',
  'LAND': 'Land',
};

/// Homes for sale, mirroring the web's For Sale page.
class SaleListingsScreen extends StatelessWidget {
  const SaleListingsScreen({super.key, this.repository});

  /// Let tests supply canned data instead of calling the API.
  final SaleListingsRepository? repository;

  @override
  Widget build(BuildContext context) {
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
          AppLocalizations.of(context).app('sale.title'),
          style: AppFonts.cormorantGaramond(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
      ),
      body: SaleListingsBody(repository: repository),
    );
  }
}

/// The list itself, so the home screen can show it inside its own segment
/// switch without a second app bar.
class SaleListingsBody extends StatefulWidget {
  const SaleListingsBody({super.key, this.repository, this.embedded = false});

  final SaleListingsRepository? repository;

  /// When the home screen shows the list inside its own scroll view.
  final bool embedded;

  @override
  State<SaleListingsBody> createState() => _SaleListingsBodyState();
}

class _SaleListingsBodyState extends State<SaleListingsBody> {
  static const int _pageSize = 12;

  late final SaleListingsRepository _repository;
  final TextEditingController _search = TextEditingController();

  List<SaleListing> _listings = const [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _page = 1;
  String? _error;
  String _query = '';
  String _sort = 'newest';
  final Set<String> _types = <String>{};
  int? _priceBand;

  int get _activeFilters =>
      _types.length + (_priceBand == null ? 0 : 1) + (_sort == 'newest' ? 0 : 1);

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? SaleListingsRepository();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    _repository.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final listings = await _fetch(1);
      if (!mounted) return;
      setState(() {
        _listings = listings;
        _loading = false;
        _error = null;
        _page = 1;
        _hasMore = listings.length == _pageSize;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = describeError(error, fallback: AppLocalizations.of(context).app('sale.loadFailed'));
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final next = await _fetch(_page + 1);
      if (!mounted) return;
      setState(() {
        _listings = [..._listings, ...next];
        _page += 1;
        _hasMore = next.length == _pageSize;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(describeError(error, fallback: AppLocalizations.of(context).app('sale.loadMoreFailed')))),
      );
    }
  }

  Future<List<SaleListing>> _fetch(int page) {
    final band = _priceBand == null ? null : kSalePriceBands[_priceBand!];
    return _repository.list(
      page: page,
      limit: _pageSize,
      query: _query,
      types: _types.toList(),
      sort: _sort,
      priceMin: band?['min'] as int?,
      priceMax: band?['max'] as int?,
    );
  }

  String _price(SaleListing listing) {
    if (listing.priceOnRequest || listing.price == null) {
      return AppLocalizations.of(context).t('forSale.priceOnRequest', fallback: 'Price on request');
    }
    final value = listing.price!.round();
    final digits = value.toString();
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
    final words = value.replaceAll('_', ' ').toLowerCase().split(' ');
    return words
        .map((word) => word.isEmpty ? word : word[0].toUpperCase() + word.substring(1))
        .join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final list = ListView(
        padding: const EdgeInsets.all(16),
        shrinkWrap: widget.embedded,
        physics: widget.embedded ? const NeverScrollableScrollPhysics() : null,
        children: [
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (value) {
              setState(() => _query = value);
              _load();
            },
            decoration: InputDecoration(
              hintText: AppLocalizations.of(context).t('forSale.filters.searchPlaceholder',
                  fallback: 'Search by name or compound'),
              hintStyle: AppFonts.manrope(fontSize: 14, color: AppColors.outline),
              prefixIcon: const Icon(Icons.search, color: Color(0xFF711E20)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(100),
                borderSide: const BorderSide(color: Color(0xFFD9CFC9)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(100),
                borderSide: const BorderSide(color: AppColors.primary),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _FilterButton(
                activeFilters: _activeFilters,
                onPressed: _openFilters,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppLocalizations.of(context).app('sale.sort.$_sort'),
                  style: AppFonts.manrope(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
              if (!_loading && _error == null && _listings.isNotEmpty)
                Text(
                  AppLocalizations.of(context).t(
                    _listings.length == 1
                        ? 'forSale.resultCount_one'
                        : 'forSale.resultCount_other',
                    fallback: '${_listings.length}${_hasMore ? '+' : ''} homes',
                    params: {'n': '${_listings.length}${_hasMore ? '+' : ''}'},
                  ),
                  style: AppFonts.manrope(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: AppColors.primary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loading)
            const AppSkeletonList(count: 3)
          else if (_error != null)
            AppErrorView(message: _error!, onRetry: _load)
          else if (_listings.isEmpty)
            AppEmptyState(
              icon: Icons.home_work_outlined,
              title: AppLocalizations.of(context).t('forSale.empty.title', fallback: 'No homes match yet'),
              message: _query.isEmpty && _activeFilters == 0
                  ? AppLocalizations.of(context).t('forSale.empty.hintNone',
                      fallback: 'New homes are listed every week — check back soon.')
                  : AppLocalizations.of(context).t('forSale.empty.hint',
                      fallback: 'Try fewer filters or another compound.'),
              actionLabel: _query.isEmpty && _activeFilters == 0
                  ? null
                  : AppLocalizations.of(context).app('filters.clearAll'),
              onAction: _query.isEmpty && _activeFilters == 0
                  ? null
                  : () {
                      _search.clear();
                      setState(() {
                        _query = '';
                        _types.clear();
                        _priceBand = null;
                        _sort = 'newest';
                      });
                      _load();
                    },
            )
          else ...[
            for (var i = 0; i < _listings.length; i++)
              StaggeredItem(
                index: i,
                step: 50,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _buildCard(_listings[i]),
                ),
              ),
            if (_hasMore)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 12),
                child: OutlinedButton(
                  onPressed: _loadingMore ? null : _loadMore,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: _loadingMore
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          AppLocalizations.of(context).app('sale.loadMore').toUpperCase(),
                          style: AppFonts.manrope(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.8,
                          ),
                        ),
                ),
              ),
          ],
        ],
    );
    if (widget.embedded) return list;
    return RefreshIndicator(onRefresh: _load, child: list);
  }

  Future<void> _openFilters() async {
    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final types = Set<String>.from(_types);
        var sort = _sort;
        var band = _priceBand;
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 4,
                bottom: MediaQuery.of(sheetContext).padding.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppLocalizations.of(context).t('forSale.filters.title', fallback: 'Filter homes'),
                      style: AppFonts.cormorantGaramond(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryContainer,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _sheetLabel(AppLocalizations.of(context).t('forSale.sort.label', fallback: 'Sort by').toUpperCase()),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final entry in kSaleSorts.entries)
                          _SheetChip(
                            label: AppLocalizations.of(context).t('forSale.sort.${entry.key}',
                                fallback: entry.value),
                            selected: sort == entry.key,
                            onTap: () => setSheetState(() => sort = entry.key),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _sheetLabel(AppLocalizations.of(context).t('forSale.filters.type', fallback: 'Property type').toUpperCase()),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final entry in kSaleTypes.entries)
                          _SheetChip(
                            label: AppLocalizations.of(context).t('saleEnums.type.${entry.key}',
                                fallback: entry.value),
                            selected: types.contains(entry.key),
                            onTap: () => setSheetState(() {
                              if (!types.remove(entry.key)) types.add(entry.key);
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _sheetLabel(AppLocalizations.of(context).t('forSale.filters.price', fallback: 'Price').toUpperCase()),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < kSalePriceBands.length; i++)
                          _SheetChip(
                            label: AppLocalizations.of(context).app(kSalePriceBands[i]['key']! as String),
                            selected: band == i,
                            onTap: () => setSheetState(() => band = band == i ? null : i),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => setSheetState(() {
                              types.clear();
                              sort = 'newest';
                              band = null;
                            }),
                            child: Text(
                              AppLocalizations.of(context).t('forSale.filters.clear', fallback: 'Clear filters')
                                  .toUpperCase(),
                              style: AppFonts.manrope(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.8,
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: () {
                              setState(() {
                                _types
                                  ..clear()
                                  ..addAll(types);
                                _sort = sort;
                                _priceBand = band;
                              });
                              Navigator.of(sheetContext).pop(true);
                            },
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                            ),
                            child: Text(
                              AppLocalizations.of(context).t('forSale.filters.apply', fallback: 'Show homes')
                                  .toUpperCase(),
                              style: AppFonts.manrope(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.8,
                                color: AppColors.onPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (applied == true) _load();
  }

  Widget _sheetLabel(String text) => Text(
        text,
        style: AppFonts.manrope(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 2,
          color: AppColors.primaryContainer,
        ),
      );

  Widget _buildCard(SaleListing listing) {
    return PressScale(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SaleListingDetailScreen(listingId: listing.id, initial: listing),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF897270).withValues(alpha: 0.25)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 200,
              width: double.infinity,
              child: Hero(
                tag: 'sale-${listing.id}-0',
                child: listing.coverUrl.isEmpty
                    ? const ColoredBox(
                        color: Color(0xFFF2E9E3),
                        child: Icon(Icons.home_outlined, size: 40, color: Color(0xFF897270)),
                      )
                    : CachedNetworkImage(
                        imageUrl: listing.coverUrl,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => const ColoredBox(
                          color: Color(0xFFF2E9E3),
                          child: Icon(Icons.home_outlined, size: 40, color: Color(0xFF897270)),
                        ),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    listing.title.isEmpty ? AppLocalizations.of(context).app('sale.homeForSale') : listing.title,
                    style: AppFonts.cormorantGaramond(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF2C1113),
                      height: 1.2,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 14, color: Color(0xFF897270)),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          listing.compound.isEmpty
                              ? AppLocalizations.of(context).app('sale.northCoast')
                              : listing.compound,
                          style: AppFonts.manrope(fontSize: 12, color: AppColors.onSurfaceVariant),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _price(listing),
                        style: AppFonts.manrope(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (_enumText(listing.type).isNotEmpty)
                        _chip(_enumText(listing.type)),
                      if (listing.bedrooms > 0)
                        _chip(AppLocalizations.of(context).t('forSale.card.beds_other',
                            fallback: '${listing.bedrooms} bd',
                            params: {'n': '${listing.bedrooms}'})),
                      if (listing.bathrooms > 0)
                        _chip(AppLocalizations.of(context).t('forSale.card.baths_other',
                            fallback: '${listing.bathrooms} ba',
                            params: {'n': '${listing.bathrooms}'})),
                      if (listing.areaM2 > 0)
                        _chip(AppLocalizations.of(context).t('forSale.card.area',
                            fallback: '${listing.areaM2.round()} m²',
                            params: {'n': '${listing.areaM2.round()}'})),
                      if (_enumText(listing.finishing).isNotEmpty)
                        _chip(_enumText(listing.finishing)),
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

  Widget _chip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFD9CFC9)),
      ),
      child: Text(
        label,
        style: AppFonts.manrope(
          fontSize: 11,
          color: AppColors.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.activeFilters, required this.onPressed});

  final int activeFilters;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final active = activeFilters > 0;
    return PressScale(
      scale: 0.95,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(100),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: active ? AppColors.primary : Colors.white,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(
              color: active ? AppColors.primary : const Color(0xFFD9CFC9),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.tune,
                size: 15,
                color: active ? AppColors.onPrimary : AppColors.primary,
              ),
              const SizedBox(width: 6),
              Text(
                active
                    ? '${AppLocalizations.of(context).t('common.filters', fallback: 'Filters')} ($activeFilters)'
                    : AppLocalizations.of(context).t('common.filters', fallback: 'Filters'),
                style: AppFonts.manrope(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: active ? AppColors.onPrimary : AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetChip extends StatelessWidget {
  const _SheetChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      scale: 0.94,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.white,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(
              color: selected ? AppColors.primary : const Color(0xFFD9CFC9),
            ),
          ),
          child: Text(
            label,
            style: AppFonts.manrope(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected ? AppColors.onPrimary : AppColors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
