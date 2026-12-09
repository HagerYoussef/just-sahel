class Property {
  final String? id;
  final String title;
  final String location;
  final String price;
  final String imageUrl;
  final String description;
  final List<String> amenities;
  final List<String> photos;
  final int? bedrooms;
  final int? bathrooms;
  final int? maxGuests;
  final String? type;

  Property({
    this.id,
    required this.title,
    required this.location,
    required this.price,
    required this.imageUrl,
    required this.description,
    required this.amenities,
    this.photos = const [],
    this.bedrooms,
    this.bathrooms,
    this.maxGuests,
    this.type,
  });
}
