class LocationData {
  final String name;
  final String? country;
  final String? admin1;
  final double latitude;
  final double longitude;

  LocationData({
    required this.name,
    this.country,
    this.admin1,
    required this.latitude,
    required this.longitude,
  });

  factory LocationData.fromGeoJson(Map<String, dynamic> json) {
    return LocationData(
      name: json['name']?.toString() ?? 'Unknown',
      country: json['country']?.toString(),
      admin1: json['admin1']?.toString(),
      latitude: (json['latitude'] is num)
          ? (json['latitude'] as num).toDouble()
          : double.tryParse(json['latitude']?.toString() ?? '') ?? 0,
      longitude: (json['longitude'] is num)
          ? (json['longitude'] as num).toDouble()
          : double.tryParse(json['longitude']?.toString() ?? '') ?? 0,
    );
  }

  factory LocationData.fromJson(Map<String, dynamic> json) {
    return LocationData(
      name: json['name']?.toString() ?? 'Unknown',
      country: json['country']?.toString(),
      admin1: json['admin1']?.toString(),
      latitude: (json['latitude'] is num)
          ? (json['latitude'] as num).toDouble()
          : double.tryParse(json['latitude']?.toString() ?? '') ?? 0,
      longitude: (json['longitude'] is num)
          ? (json['longitude'] as num).toDouble()
          : double.tryParse(json['longitude']?.toString() ?? '') ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'country': country,
      'admin1': admin1,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  String get displayName {
    final parts = <String>[];
    parts.add(name);
    if (admin1 != null && admin1!.isNotEmpty) parts.add(admin1!);
    if (country != null && country!.isNotEmpty) parts.add(country!);
    return parts.join(', ');
  }
}
