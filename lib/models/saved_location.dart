class SavedLocation {
  final String id;
  final String name;
  final String country;
  final double lat;
  final double lon;

  SavedLocation({
    String? id,
    required this.name,
    this.country = '',
    required this.lat,
    required this.lon,
  }) : id = (id != null && id.trim().isNotEmpty)
            ? id.trim()
            : buildId(lat, lon);

  /// Deterministic coordinate-based ID (rounded to ~110m) so same-named cities
  /// in different countries never collide, while re-adding the exact same spot
  /// deduplicates cleanly.
  static String buildId(double lat, double lon) =>
      'loc_${lat.toStringAsFixed(3)}_${lon.toStringAsFixed(3)}';

  String get displayName {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) {
      return country.trim().isNotEmpty ? '$trimmed, ${country.trim()}' : trimmed;
    }
    final latDir = lat >= 0 ? 'N' : 'S';
    final lonDir = lon >= 0 ? 'E' : 'W';
    return '${lat.abs().toStringAsFixed(2)}°$latDir, ${lon.abs().toStringAsFixed(2)}°$lonDir';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'country': country,
        'lat': lat,
        'lon': lon,
      };

  factory SavedLocation.fromJson(Map<String, dynamic> json) {
    final lat = (json['lat'] as num).toDouble();
    final lon = (json['lon'] as num).toDouble();
    final rawId = (json['id'] ?? '').toString().trim();
    final rawName = (json['name'] ?? '').toString().trim();
    final rawCountry = (json['country'] ?? '').toString().trim();

    return SavedLocation(
      id: rawId.isNotEmpty ? rawId : buildId(lat, lon),
      name: rawName,
      country: rawCountry,
      lat: lat,
      lon: lon,
    );
  }
}
