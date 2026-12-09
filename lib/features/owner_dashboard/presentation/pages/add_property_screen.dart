import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/widgets/fade_in_up.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../home/data/compounds_repository.dart';
import '../../data/owner_repository.dart';
import '../../../../l10n/app_localizations.dart';

class AddPropertyScreen extends StatefulWidget {
  const AddPropertyScreen({
    Key? key,
    this.repository,
    this.compoundsRepository,
    this.property,
  }) : super(key: key);

  /// Let tests supply canned data instead of calling the API.
  final OwnerRepository? repository;
  final CompoundsRepository? compoundsRepository;

  /// The listing being edited, as the API returns it. Null when adding.
  final Map<String, dynamic>? property;

  @override
  State<AddPropertyScreen> createState() => _AddPropertyScreenState();
}

class _AddPropertyScreenState extends State<AddPropertyScreen> {
  int _currentStep = 1; // 1: Foundation, 2: Details, 3: Photos

  String? _idDocPath;
  String? _idDocName;
  String? _ownershipDocPath;
  String? _ownershipDocName;
  final List<XFile> _photos = [];
  final Set<String> _amenities = <String>{};

  static const List<List<String>> _amenityOptions = [
    ['pool', 'Private Pool'],
    ['beach', 'Beach Access'],
    ['wifi', 'High-speed Wi-Fi'],
    ['parking', 'Private Parking'],
    ['kitchen', 'Full Kitchen'],
    ['ac', 'Air Conditioning'],
    ['tv', 'Smart TV'],
    ['garden', 'Garden / Terrace'],
  ];

  Future<void> _pickVerificationDoc({required bool ownership}) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'pdf'],
    );
    if (file == null || file.path == null) return;
    setState(() {
      if (ownership) {
        _ownershipDocPath = file.path;
        _ownershipDocName = file.name;
      } else {
        _idDocPath = file.path;
        _idDocName = file.name;
      }
    });
  }

  Future<void> _pickPhotos() async {
    final picked = await ImagePicker().pickMultiImage();
    if (picked.isEmpty) return;
    setState(() {
      _photos.addAll(picked);
      if (_photos.length > 30) _photos.removeRange(30, _photos.length);
    });
  }
  String _selectedPropertyType = '';

  static const Map<String, String> _typeValues = {
    'Villa': 'VILLA',
    'Chalet': 'CHALET',
    'Beachfront Home': 'HOME',
    'Restaurant': 'RESTAURANT',
  };

  late final OwnerRepository _repository;
  late final CompoundsRepository _compoundsRepository;

  final TextEditingController _title = TextEditingController();
  final TextEditingController _description = TextEditingController();
  final TextEditingController _bedrooms = TextEditingController();
  final TextEditingController _bathrooms = TextEditingController();
  final TextEditingController _maxGuests = TextEditingController();
  final TextEditingController _basePrice = TextEditingController();
  final TextEditingController _mapsLink = TextEditingController();
  num? _lat;
  num? _lng;
  bool _resolvingMaps = false;

  List<String> _compounds = const [];
  String? _selectedCompound;
  bool _submitting = false;

  bool get _isEditing => widget.property != null;

  String _idOf(Map<String, dynamic> property) {
    final id = property['id'] ?? property['_id'];
    return id is String ? id : '';
  }

  static String _localizedValue(Object? value) {
    if (value is Map && value['en'] is String) return value['en'] as String;
    if (value is String) return value;
    return '';
  }

  static String _numberText(Object? value) {
    if (value is num) return '${value.round()}';
    return '';
  }

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? OwnerRepository();
    _compoundsRepository = widget.compoundsRepository ?? CompoundsRepository();
    final property = widget.property;
    if (property != null) {
      _title.text = _localizedValue(property['title']);
      _description.text = _localizedValue(property['description']);
      _bedrooms.text = _numberText(property['bedrooms']);
      _bathrooms.text = _numberText(property['bathrooms']);
      _maxGuests.text = _numberText(property['maxGuests']);
      _basePrice.text = _numberText(property['basePrice']);
      final mapsUrl = property['googleMapsUrl'];
      if (mapsUrl is String) _mapsLink.text = mapsUrl;
      if (property['lat'] is num) _lat = property['lat'] as num;
      if (property['lng'] is num) _lng = property['lng'] as num;
      final apiType = property['type'] is String ? property['type'] as String : '';
      _selectedPropertyType = _typeValues.entries
          .firstWhere((entry) => entry.value == apiType, orElse: () => const MapEntry('Villa', 'VILLA'))
          .key;
      final compound = _localizedValue(property['compound']);
      if (compound.isNotEmpty) _selectedCompound = compound;
      final amenities = property['amenities'];
      if (amenities is List) _amenities.addAll(amenities.whereType<String>());
    }
    _loadCompounds();
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _bedrooms.dispose();
    _bathrooms.dispose();
    _maxGuests.dispose();
    _basePrice.dispose();
    _mapsLink.dispose();
    _repository.dispose();
    _compoundsRepository.dispose();
    super.dispose();
  }

  Future<void> _loadCompounds() async {
    try {
      final compounds = await _compoundsRepository.fetch();
      if (!mounted) return;
      setState(() {
        _compounds = compounds.map((compound) => compound.name).toList();
        final selected = _selectedCompound;
        if (selected != null && selected.isNotEmpty && !_compounds.contains(selected)) {
          _compounds = [..._compounds, selected];
        }
      });
    } catch (_) {
      // The compound is optional; the form still works without the list.
    }
  }

  String? _validate() {
    if (_title.text.trim().isEmpty) return 'Give the property a title.';
    if (_selectedPropertyType.isEmpty) return 'Pick the property type.';
    if (_description.text.trim().isEmpty) return 'Add a short description.';
    final bedrooms = int.tryParse(_bedrooms.text.trim());
    final bathrooms = int.tryParse(_bathrooms.text.trim());
    final guests = int.tryParse(_maxGuests.text.trim());
    final price = num.tryParse(_basePrice.text.trim());
    if (bedrooms == null || bedrooms < 1) return 'Enter the number of bedrooms.';
    if (bathrooms == null || bathrooms < 1) return 'Enter the number of bathrooms.';
    if (guests == null || guests < 1) return 'Enter the maximum number of guests.';
    if (price == null || price < 1) return 'Enter the nightly price.';
    return null;
  }

  Future<void> _resolveMapsLink() async {
    final url = _mapsLink.text.trim();
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).app('owner.mapsFirst'))),
      );
      return;
    }
    setState(() => _resolvingMaps = true);
    try {
      final coords = await _repository.resolveMapsLink(url);
      if (!mounted) return;
      setState(() {
        _lat = coords?['lat'];
        _lng = coords?['lng'];
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            coords == null
                ? 'We could not read a location from that link.'
                : 'Pinned at ${coords['lat']}, ${coords['lng']}.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error is AuthException ? error.message : 'Could not read that link.')),
      );
    } finally {
      if (mounted) setState(() => _resolvingMaps = false);
    }
  }

  Future<void> _submit() async {
    final problem = _validate();
    if (problem != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(problem)));
      return;
    }
    setState(() => _submitting = true);
    try {
      final property = widget.property;
      if (property != null) {
        await _repository.updateProperty(
          id: _idOf(property),
          title: _title.text,
          description: _description.text,
          type: _typeValues[_selectedPropertyType] ?? 'VILLA',
          bedrooms: num.parse(_bedrooms.text.trim()),
          bathrooms: num.parse(_bathrooms.text.trim()),
          maxGuests: num.parse(_maxGuests.text.trim()),
          basePrice: num.parse(_basePrice.text.trim()),
          compound: _selectedCompound,
          googleMapsUrl: _mapsLink.text.trim().isEmpty ? null : _mapsLink.text.trim(),
          lat: _lat,
          lng: _lng,
          amenities: _amenities.toList(),
          photoPaths: _photos.map((photo) => photo.path).toList(),
          nationalIdDocPath: _idDocPath,
          ownershipDocPath: _ownershipDocPath,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).app('owner.listingUpdated'))),
        );
        Navigator.of(context).pop(true);
        return;
      }
      await _repository.createProperty(
        title: _title.text,
        description: _description.text,
        type: _typeValues[_selectedPropertyType] ?? 'VILLA',
        bedrooms: num.parse(_bedrooms.text.trim()),
        bathrooms: num.parse(_bathrooms.text.trim()),
        maxGuests: num.parse(_maxGuests.text.trim()),
        basePrice: num.parse(_basePrice.text.trim()),
        compound: _selectedCompound,
        googleMapsUrl: _mapsLink.text.trim().isEmpty ? null : _mapsLink.text.trim(),
        lat: _lat,
        lng: _lng,
        amenities: _amenities.toList(),
        photoPaths: _photos.map((photo) => photo.path).toList(),
        nationalIdDocPath: _idDocPath,
        ownershipDocPath: _ownershipDocPath,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).app('owner.listingSubmitted'))),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error is AuthException ? error.message : 'Could not submit the listing.')),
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
          'JustSahel',
          style: AppFonts.cormorantGaramond(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16, top: 10, bottom: 10),
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
              },
              icon: Icon(Icons.close, size: 16, color: AppColors.outline),
              label: Text(AppLocalizations.of(context).app('owner.exitForm').toUpperCase(), style: AppFonts.manrope(fontSize: 12, color: AppColors.outline, fontWeight: FontWeight.bold)),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                side: const BorderSide(color: AppColors.outlineVariant),
              ),
            ),
          )
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).app('owner.submitSanctuary').toUpperCase(),
                    style: AppFonts.manrope(fontSize: 10, letterSpacing: 1.5, color: AppColors.outline),
                  ),
                  const SizedBox(height: 4),
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: 'List your ',
                          style: AppFonts.cormorantGaramond(fontSize: 32, color: AppColors.primary),
                        ),
                        TextSpan(
                          text: 'next sanctuary.',
                          style: AppFonts.cormorantGaramond(fontSize: 32, color: AppColors.primary, fontStyle: FontStyle.italic),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Four quiet steps to bring a new estate into the Just Sahel collection. Submissions are reviewed within two business days.',
                    style: AppFonts.manrope(fontSize: 14, color: AppColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 24),
                  FadeInUp(delay: 60, child: _buildStepper()),
                  const SizedBox(height: 24),
                  FadeInUp(delay: 140, child: _buildStepContent()),
                ],
              ),
            ),
          ),
          _buildBottomNavigation(),
        ],
      ),
    );
  }

  Widget _buildStepper() {
    return Container(
      padding: EdgeInsets.all(16),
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
              Text(AppLocalizations.of(context).app('owner.stepOf', params: {'n': '$_currentStep'}).toUpperCase(), style: AppFonts.manrope(fontSize: 10, letterSpacing: 1.2, color: AppColors.outline, fontWeight: FontWeight.bold)),
              Text(AppLocalizations.of(context).app('owner.stepIdentity').toUpperCase(), style: AppFonts.manrope(fontSize: 10, letterSpacing: 1.2, color: AppColors.outline, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildStepIndicator(1, 'FOUNDATION'),
              Expanded(child: Divider(color: AppColors.outlineVariant, thickness: 1)),
              _buildStepIndicator(2, 'DETAILS'),
              Expanded(child: Divider(color: AppColors.outlineVariant, thickness: 1)),
              _buildStepIndicator(3, 'PHOTOS'),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildStepIndicator(int stepNumber, String title) {
    bool isActive = _currentStep == stepNumber;
    bool isCompleted = _currentStep > stepNumber;
    
    Color bgColor = isActive ? AppColors.primary : (isCompleted ? AppColors.primary.withOpacity(0.1) : AppColors.surfaceContainerHigh);
    Color textColor = isActive ? AppColors.white : (isCompleted ? AppColors.primary : AppColors.outline);
    
    return Column(
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: bgColor,
          child: isCompleted 
            ? const Icon(Icons.check, size: 16, color: AppColors.primary)
            : Text('$stepNumber', style: AppFonts.manrope(fontSize: 12, fontWeight: FontWeight.bold, color: textColor)),
        ),
        const SizedBox(height: 8),
        Text(title, style: AppFonts.manrope(fontSize: 9, letterSpacing: 0.5, fontWeight: FontWeight.bold, color: isActive || isCompleted ? AppColors.primary : AppColors.outline)),
      ],
    );
  }

  Widget _buildStepContent() {
    final headers = [
      ['STEP 01 - FOUNDATION', 'Verify your ', 'ownership.'],
      ['STEP 02 - THE STORY', 'Describe the ', 'property.'],
      ['STEP 03 - THE GALLERY', 'Show the ', 'place.'],
    ];
    final header = headers[_currentStep - 1];
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineVariant.withOpacity(0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(header[0], style: AppFonts.manrope(fontSize: 10, letterSpacing: 1.2, color: AppColors.outline, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(text: header[1], style: AppFonts.cormorantGaramond(fontSize: 28, color: AppColors.primary)),
                TextSpan(text: header[2], style: AppFonts.cormorantGaramond(fontSize: 28, color: AppColors.primary, fontStyle: FontStyle.italic)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _currentStep == 1
                ? 'Every Just Sahel listing is hand-verified. Upload clean copies of your ID and proof of ownership, then introduce the property.'
                : _currentStep == 2
                    ? 'Pin the property on the map and tell guests what makes this place worth the trip.'
                    : 'Add at least 3 photos of the property. The first one becomes the cover guests see first.',
            style: AppFonts.manrope(fontSize: 13, color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          if (_currentStep == 1) ...[
            _buildUploadSection(
              'NATIONAL ID',
              'A clear photo of both sides — names, photo and number must be legible.',
              'PNG, JPG OR PDF • UP TO 10 MB EACH',
              chosenName: _idDocName,
              onTap: () => _pickVerificationDoc(ownership: false),
            ),
            const SizedBox(height: 16),
            _buildUploadSection(
              'OWNERSHIP DOCUMENT',
              'Title deed, utility contract, or notarized lease showing you as the rightful owner.',
              '',
              chosenName: _ownershipDocName,
              onTap: () => _pickVerificationDoc(ownership: true),
            ),
            const SizedBox(height: 24),
            _buildTextField('PROPERTY TITLE', 'Villa Sauce on the dune', 'The name guests will see — keep it short and evocative.', controller: _title),
            const SizedBox(height: 16),
            _buildDropdownField('COMPOUND', 'Select the compound', 'Choose the gated community the property sits inside.'),
            const SizedBox(height: 16),
            _buildTextField('BEDROOMS', '2', 'How many bedrooms the property has.', controller: _bedrooms, keyboardType: TextInputType.number),
            const SizedBox(height: 16),
            _buildTextField('BATHROOMS', '2', 'How many bathrooms the property has.', controller: _bathrooms, keyboardType: TextInputType.number),
            const SizedBox(height: 16),
            _buildTextField('MAX GUESTS', '5', 'The most guests you will host at once.', controller: _maxGuests, keyboardType: TextInputType.number),
            const SizedBox(height: 16),
            _buildTextField('NIGHTLY PRICE (EGP)', '2500', 'Your base price per night. The guest-facing price is set by the platform.', controller: _basePrice, keyboardType: TextInputType.number),
            SizedBox(height: 24),
            Text(AppLocalizations.of(context).app('owner.propertyType').toUpperCase(), style: AppFonts.manrope(fontSize: 10, letterSpacing: 1.2, color: AppColors.outline, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.1,
              children: [
                _buildPropertyTypeCard('Villa', 'Standalone estate, usually with a private pool.', Icons.home_work_outlined),
                _buildPropertyTypeCard('Chalet', 'Compact retreat inside a private compound.', Icons.holiday_village_outlined),
                _buildPropertyTypeCard('Beachfront Home', 'Family home with direct on-beach access.', Icons.beach_access_outlined),
                _buildPropertyTypeCard('Restaurant', 'Eatery or beach club open for bookings.', Icons.restaurant_outlined),
              ],
            ),
            SizedBox(height: 8),
            Text(AppLocalizations.of(context).app('owner.propertyTypeHint'), style: AppFonts.manrope(fontSize: 11, color: AppColors.outline)),
            SizedBox(height: 24),
            Text(AppLocalizations.of(context).app('owner.amenities').toUpperCase(), style: AppFonts.manrope(fontSize: 10, letterSpacing: 1.2, color: AppColors.outline, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in _amenityOptions)
                  FilterChip(
                    label: Text(option[1], style: AppFonts.manrope(fontSize: 11)),
                    selected: _amenities.contains(option[0]),
                    onSelected: (selected) => setState(() {
                      if (selected) {
                        _amenities.add(option[0]);
                      } else {
                        _amenities.remove(option[0]);
                      }
                    }),
                    selectedColor: AppColors.surfaceContainerHigh,
                    checkmarkColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.outlineVariant),
                  ),
              ],
            ),
          ] else if (_currentStep == 2) ...[
            _buildTextField(
              'GOOGLE MAPS LINK',
              'https://maps.app.goo.gl/…',
              'Open the property in Google Maps, tap Share, copy the link and paste it here.',
              controller: _mapsLink,
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _resolvingMaps ? null : _resolveMapsLink,
                icon: const Icon(Icons.pin_drop_outlined, size: 16),
                label: Text(
                  _resolvingMaps ? 'READING LINK...' : 'CHECK LOCATION',
                  style: AppFonts.manrope(fontSize: 11, fontWeight: FontWeight.bold),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.outlineVariant),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
              ),
            ),
            const SizedBox(height: 24),
            _buildTextArea('STORY & DESCRIPTION', 'Describe the architecture, the views, the rituals — the moments only this place can give a guest.', 'Aim for 50-80 words. Speak to atmosphere and detail rather than amenities.', controller: _description),
          ] else ...[
            _buildUploadSection(
              'PROPERTY PHOTOS',
              _photos.isEmpty
                  ? 'No photos added yet. You need at least 3.'
                  : '${_photos.length} photo${_photos.length == 1 ? '' : 's'} ready to upload.',
              'JPG OR PNG • AT LEAST 3, UP TO 30',
              chosenName: _photos.isEmpty ? null : _photos.first.name,
              onTap: _pickPhotos,
              actionLabel: _photos.isEmpty ? AppLocalizations.of(context).app('saleForm.browseFiles').toUpperCase() : 'ADD MORE PHOTOS',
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
        ],
      ),
    );
  }

  Widget _buildUploadSection(
    String title,
    String subtitle,
    String hint, {
    String? chosenName,
    VoidCallback? onTap,
    String actionLabel = 'BROWSE FILES',
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppFonts.manrope(fontSize: 10, letterSpacing: 1.2, color: AppColors.outline, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        InkWell(
          onTap: onTap,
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
                  chosenName == null ? Icons.upload_file_outlined : Icons.check_circle_outline,
                  color: AppColors.primary,
                  size: 28,
                ),
                SizedBox(height: 12),
                Text(
                  chosenName ?? AppLocalizations.of(context).app('owner.dropFile'),
                  style: AppFonts.manrope(fontSize: 12, color: AppColors.onSurfaceVariant),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Text(actionLabel, style: AppFonts.manrope(fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.0, color: AppColors.primary)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(subtitle, style: AppFonts.manrope(fontSize: 11, color: AppColors.onSurfaceVariant)),
        if (hint.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(hint, style: AppFonts.manrope(fontSize: 10, color: AppColors.outline, letterSpacing: 0.5)),
        ]
      ],
    );
  }

  Widget _buildTextField(
    String label,
    String hint,
    String helper, {
    TextEditingController? controller,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppFonts.manrope(fontSize: 10, letterSpacing: 1.2, color: AppColors.outline, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: AppFonts.manrope(fontSize: 14, color: AppColors.outline),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.outlineVariant),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.primary),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(helper, style: AppFonts.manrope(fontSize: 11, color: AppColors.outline)),
      ],
    );
  }

  Widget _buildDropdownField(String label, String hint, String helper) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppFonts.manrope(fontSize: 10, letterSpacing: 1.2, color: AppColors.outline, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: _selectedCompound,
              hint: Text(hint, style: AppFonts.manrope(fontSize: 14, color: AppColors.outline)),
              icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.outline),
              items: [
                for (final compound in _compounds)
                  DropdownMenuItem(
                    value: compound,
                    child: Text(compound, style: AppFonts.manrope(fontSize: 14, color: AppColors.onSurface)),
                  ),
              ],
              onChanged: (value) => setState(() => _selectedCompound = value),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(helper, style: AppFonts.manrope(fontSize: 11, color: AppColors.outline)),
      ],
    );
  }

  Widget _buildPropertyTypeCard(String title, String subtitle, IconData icon) {
    bool isSelected = _selectedPropertyType == title;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedPropertyType = title;
        });
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary.withOpacity(0.05) : AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? AppColors.primary : AppColors.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: isSelected ? AppColors.primary : AppColors.outline, size: 24),
            const Spacer(),
            Text(title, style: AppFonts.manrope(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.onSurface)),
            const SizedBox(height: 4),
            Text(subtitle, style: AppFonts.manrope(fontSize: 10, color: AppColors.onSurfaceVariant), maxLines: 3, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }

  Widget _buildTextArea(String label, String hint, String helper, {TextEditingController? controller}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppFonts.manrope(fontSize: 10, letterSpacing: 1.2, color: AppColors.outline, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          maxLines: 4,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: AppFonts.manrope(fontSize: 14, color: AppColors.outline),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.outlineVariant),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.primary),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(helper, style: AppFonts.manrope(fontSize: 11, color: AppColors.outline)),
      ],
    );
  }

  Widget _buildBottomNavigation() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.outlineVariant.withOpacity(0.5))),
      ),
      child: SafeArea(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            OutlinedButton.icon(
              onPressed: () {
                if (_currentStep > 1) {
                  setState(() => _currentStep--);
                } else {
                  Navigator.of(context).pop();
                }
              },
              icon: Icon(Icons.arrow_back, size: 16),
              label: Text(AppLocalizations.of(context).app('owner.back').toUpperCase(), style: AppFonts.manrope(fontSize: 12, fontWeight: FontWeight.bold)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.outline,
                side: const BorderSide(color: AppColors.outlineVariant),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
            ),
            ElevatedButton(
              onPressed: _submitting
                  ? null
                  : () {
                      if (_currentStep < 3) {
                        setState(() => _currentStep++);
                      } else {
                        _submit();
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: Row(
                children: [
                  Text(
                    _submitting
                        ? 'SUBMITTING...'
                        : (_currentStep < 3
                            ? 'CONTINUE'
                            : (_isEditing ? 'SAVE CHANGES' : 'SUBMIT LISTING')),
                    style: AppFonts.manrope(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward, size: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
