import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../auth/data/auth_repository.dart';
import '../../data/sale_listings_repository.dart';
import '../../../../l10n/app_localizations.dart';

/// Publish a home for sale, mirroring the web's New Sale Listing form.
class NewSaleListingScreen extends StatefulWidget {
  const NewSaleListingScreen({super.key, this.repository});

  final SaleListingsRepository? repository;

  @override
  State<NewSaleListingScreen> createState() => _NewSaleListingScreenState();
}

class _NewSaleListingScreenState extends State<NewSaleListingScreen> {
  static const List<List<String>> _types = [
    ['VILLA', 'Villa'],
    ['TWIN_HOUSE', 'Twin house'],
    ['TOWNHOUSE', 'Townhouse'],
    ['CHALET', 'Chalet'],
    ['APARTMENT', 'Apartment'],
    ['PENTHOUSE', 'Penthouse'],
    ['DUPLEX', 'Duplex'],
    ['STUDIO', 'Studio'],
    ['CABIN', 'Cabin'],
    ['LAND', 'Land'],
  ];
  static const List<List<String>> _finishingOptions = [
    ['CORE_SHELL', 'Core and shell'],
    ['SEMI_FINISHED', 'Semi finished'],
    ['FULLY_FINISHED', 'Fully finished'],
    ['FURNISHED', 'Furnished'],
  ];
  static const List<List<String>> _delivery = [
    ['READY', 'Ready to move'],
    ['UNDER_CONSTRUCTION', 'Under construction'],
  ];
  static const List<List<String>> _payment = [
    ['CASH', 'Cash'],
    ['INSTALLMENTS', 'Installments'],
    ['CASH_OR_INSTALLMENTS', 'Cash or installments'],
  ];
  static const List<List<String>> _markets = [
    ['PRIMARY', 'Primary'],
    ['RESALE', 'Resale'],
  ];

  late final SaleListingsRepository _repository = widget.repository ?? SaleListingsRepository();

  final _title = TextEditingController();
  final _description = TextEditingController();
  final _compound = TextEditingController();
  final _area = TextEditingController();
  final _gardenArea = TextEditingController();
  final _bedrooms = TextEditingController();
  final _bathrooms = TextEditingController();
  final _price = TextEditingController();
  final _deliveryDate = TextEditingController();
  final _downPayment = TextEditingController();
  final _installmentYears = TextEditingController();
  final _mapsUrl = TextEditingController();

  String _type = 'VILLA';
  String _finishing = 'FULLY_FINISHED';
  String _deliveryStatus = 'READY';
  String _paymentMethod = 'CASH';
  String _market = 'PRIMARY';
  bool _priceOnRequest = false;
  final List<XFile> _photos = [];
  bool _submitting = false;

  @override
  void dispose() {
    for (final controller in [
      _title,
      _description,
      _compound,
      _area,
      _gardenArea,
      _bedrooms,
      _bathrooms,
      _price,
      _deliveryDate,
      _downPayment,
      _installmentYears,
      _mapsUrl,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  num? _number(TextEditingController controller) => num.tryParse(controller.text.trim());

  Future<void> _pickPhotos() async {
    final picked = await ImagePicker().pickMultiImage();
    if (picked.isEmpty) return;
    setState(() {
      _photos.addAll(picked);
      if (_photos.length > 30) _photos.removeRange(30, _photos.length);
    });
  }

  String? _validate() {
    if (_title.text.trim().isEmpty) return AppLocalizations.of(context).app('saleForm.errTitle');
    if (_description.text.trim().isEmpty) return AppLocalizations.of(context).app('saleForm.errDescription');
    if ((_number(_area) ?? 0) <= 0) return AppLocalizations.of(context).app('saleForm.errArea');
    if ((_number(_bedrooms) ?? 0) <= 0) return AppLocalizations.of(context).app('saleForm.errBedrooms');
    if ((_number(_bathrooms) ?? 0) <= 0) return AppLocalizations.of(context).app('saleForm.errBathrooms');
    if (!_priceOnRequest && (_number(_price) ?? 0) <= 0) {
      return AppLocalizations.of(context).app('saleForm.errPrice');
    }
    if (_photos.length < 3) return AppLocalizations.of(context).app('saleForm.errPhotos');
    return null;
  }

  Future<void> _submit() async {
    final problem = _validate();
    if (problem != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(problem)));
      return;
    }
    setState(() => _submitting = true);
    try {
      await _repository.create(
        title: _title.text,
        description: _description.text,
        type: _type,
        market: _market,
        finishing: _finishing,
        deliveryStatus: _deliveryStatus,
        paymentMethod: _paymentMethod,
        areaM2: _number(_area)!,
        bedrooms: _number(_bedrooms)!,
        bathrooms: _number(_bathrooms)!,
        priceOnRequest: _priceOnRequest,
        price: _number(_price),
        gardenAreaM2: _number(_gardenArea),
        compound: _compound.text,
        deliveryDate: _deliveryDate.text,
        downPaymentPercent: _number(_downPayment),
        installmentYears: _number(_installmentYears),
        googleMapsUrl: _mapsUrl.text,
        photoPaths: _photos.map((photo) => photo.path).toList(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).app('saleForm.submitted'))),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is AuthException ? error.message : AppLocalizations.of(context).app('saleForm.publishFailed'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(
          AppLocalizations.of(context).app('saleForm.title'),
          style: AppFonts.cormorantGaramond(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.outlineVariant.withOpacity(0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(text: AppLocalizations.of(context).app('saleForm.titlePrefix'), style: AppFonts.cormorantGaramond(fontSize: 26, color: AppColors.primary)),
                      TextSpan(text: 'for sale.', style: AppFonts.cormorantGaramond(fontSize: 26, color: AppColors.primary, fontStyle: FontStyle.italic)),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppLocalizations.of(context).app('saleForm.descriptionHint'),
                  style: AppFonts.manrope(fontSize: 13, color: AppColors.onSurfaceVariant),
                ),
                const SizedBox(height: 20),
                _field(AppLocalizations.of(context).app('saleForm.titleField'), 'Chalet 12, Marassi', _title),
                const SizedBox(height: 16),
                _field(AppLocalizations.of(context).app('saleForm.compound'), 'Marassi', _compound),
                const SizedBox(height: 16),
                _dropdown(AppLocalizations.of(context).app('saleForm.propertyType'), _types, _type, (value) => setState(() => _type = value)),
                const SizedBox(height: 16),
                _dropdown('MARKET', _markets, _market, (value) => setState(() => _market = value)),
                const SizedBox(height: 16),
                _field(AppLocalizations.of(context).app('saleForm.area'), '145', _area, number: true),
                const SizedBox(height: 16),
                _field(AppLocalizations.of(context).app('saleForm.gardenArea'), '40', _gardenArea, number: true),
                const SizedBox(height: 16),
                _field(AppLocalizations.of(context).app('saleForm.bedrooms'), '3', _bedrooms, number: true),
                const SizedBox(height: 16),
                _field(AppLocalizations.of(context).app('saleForm.bathrooms'), '2', _bathrooms, number: true),
                const SizedBox(height: 16),
                _dropdown(AppLocalizations.of(context).app('saleForm.finishing'), _finishingOptions, _finishing, (value) => setState(() => _finishing = value)),
                const SizedBox(height: 16),
                _dropdown(AppLocalizations.of(context).app('saleForm.delivery'), _delivery, _deliveryStatus, (value) => setState(() => _deliveryStatus = value)),
                if (_deliveryStatus != 'READY') ...[
                  const SizedBox(height: 16),
                  _field(AppLocalizations.of(context).app('saleForm.deliveryDate'), 'YYYY-MM', _deliveryDate),
                ],
                const SizedBox(height: 16),
                _dropdown(AppLocalizations.of(context).app('saleForm.payment'), _payment, _paymentMethod, (value) => setState(() => _paymentMethod = value)),
                if (_paymentMethod != 'CASH') ...[
                  const SizedBox(height: 16),
                  _field(AppLocalizations.of(context).app('saleForm.downPayment'), '10', _downPayment, number: true),
                  const SizedBox(height: 16),
                  _field(AppLocalizations.of(context).app('saleForm.installmentYears'), '7', _installmentYears, number: true),
                ],
                const SizedBox(height: 16),
                _field(AppLocalizations.of(context).app('saleForm.price'), '12500000', _price, number: true, enabled: !_priceOnRequest),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Checkbox(
                      value: _priceOnRequest,
                      activeColor: AppColors.primary,
                      onChanged: (value) => setState(() => _priceOnRequest = value ?? false),
                    ),
                    Text(
                      AppLocalizations.of(context).app('sale.priceOnRequest'),
                      style: AppFonts.manrope(fontSize: 12, color: AppColors.onSurfaceVariant),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _field(AppLocalizations.of(context).app('saleForm.mapsLink'), 'https://maps.app.goo.gl/…', _mapsUrl),
                const SizedBox(height: 16),
                Text(
                  AppLocalizations.of(context).app('saleForm.description'),
                  style: AppFonts.manrope(
                    fontSize: 10,
                    letterSpacing: 1.2,
                    color: AppColors.outline,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _description,
                  maxLines: 5,
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(context).app('saleForm.descriptionHint'),
                    hintStyle: AppFonts.manrope(fontSize: 13, color: AppColors.outline),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.outlineVariant),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.primary),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                InkWell(
                  onTap: _pickPhotos,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.outlineVariant),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          _photos.isEmpty ? Icons.add_photo_alternate_outlined : Icons.check_circle_outline,
                          color: AppColors.primary,
                          size: 28,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _photos.isEmpty
                              ? AppLocalizations.of(context).app('saleForm.addPhotos')
                              : '${_photos.length} photo${_photos.length == 1 ? '' : 's'} ready to upload',
                          style: AppFonts.manrope(fontSize: 12, color: AppColors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _photos.isEmpty
                              ? AppLocalizations.of(context).app('saleForm.browseFiles')
                              : AppLocalizations.of(context).app('saleForm.addMorePhotos'),
                          style: AppFonts.manrope(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.0,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppLocalizations.of(context).app('saleForm.photoNote'),
                  style: AppFonts.manrope(fontSize: 10, color: AppColors.outline, letterSpacing: 0.5),
                ),
                if (_photos.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < _photos.length; i++)
                        InputChip(
                          label: Text(
                            _photos[i].name,
                            style: AppFonts.manrope(fontSize: 11),
                            overflow: TextOverflow.ellipsis,
                          ),
                          onDeleted: () => setState(() => _photos.removeAt(i)),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: _submitting ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.onPrimary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
              ),
              child: Text(
                _submitting ? AppLocalizations.of(context).app('saleForm.publishing') : AppLocalizations.of(context).app('saleForm.submit'),
                style: AppFonts.manrope(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(
    String label,
    String hint,
    TextEditingController controller, {
    bool number = false,
    bool enabled = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppFonts.manrope(
            fontSize: 10,
            letterSpacing: 1.2,
            color: AppColors.outline,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          enabled: enabled,
          keyboardType: number ? TextInputType.number : TextInputType.text,
          style: AppFonts.manrope(fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: AppFonts.manrope(fontSize: 13, color: AppColors.outline),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.outlineVariant),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.primary),
            ),
          ),
        ),
      ],
    );
  }

  Widget _dropdown(
    String label,
    List<List<String>> options,
    String value,
    ValueChanged<String> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppFonts.manrope(
            fontSize: 10,
            letterSpacing: 1.2,
            color: AppColors.outline,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: value,
          isExpanded: true,
          style: AppFonts.manrope(fontSize: 14, color: AppColors.onSurface),
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.outlineVariant),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.primary),
            ),
          ),
          items: [
            for (final option in options)
              DropdownMenuItem(
                  value: option[0],
                  child: Text(AppLocalizations.of(context).app('sale.enum.${option[1]}'))),
          ],
          onChanged: (next) {
            if (next != null) onChanged(next);
          },
        ),
      ],
    );
  }
}
