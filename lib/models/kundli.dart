/// Kundli data types. Every value here comes from the real
/// engine in lib/services/astro.dart, calculated from birth
/// date, time and place. No fixed chart is stored anywhere.
class BirthDetails {
  const BirthDetails({
    required this.name,
    required this.dateOfBirth,
    required this.timeOfBirth,
    required this.placeOfBirth,
    required this.rashi,
    required this.nakshatra,
    required this.tithiAtBirth,
    this.latitude,
    this.longitude,
  });

  final String name;
  final String dateOfBirth;
  final String timeOfBirth;
  final String placeOfBirth;
  final String rashi;
  final String nakshatra;
  final String tithiAtBirth;

  /// Exact coordinates from place autocomplete, when the place
  /// was picked from suggestions. Null means the engine falls
  /// back to the city list for the place text.
  final double? latitude;
  final double? longitude;

  Map<String, Object?> toJson() => <String, Object?>{
    'name': name,
    'dateOfBirth': dateOfBirth,
    'timeOfBirth': timeOfBirth,
    'placeOfBirth': placeOfBirth,
    'rashi': rashi,
    'nakshatra': nakshatra,
    'tithiAtBirth': tithiAtBirth,
    'latitude': latitude,
    'longitude': longitude,
  };

  static BirthDetails fromJson(Map<String, dynamic> json) => BirthDetails(
    name: json['name'] as String? ?? '',
    dateOfBirth: json['dateOfBirth'] as String? ?? '',
    timeOfBirth: json['timeOfBirth'] as String? ?? '',
    placeOfBirth: json['placeOfBirth'] as String? ?? '',
    rashi: json['rashi'] as String? ?? '',
    nakshatra: json['nakshatra'] as String? ?? '',
    tithiAtBirth: json['tithiAtBirth'] as String? ?? '',
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
  );
}

class PlanetDetail {
  const PlanetDetail({
    required this.name,
    required this.rashi,
    required this.bhava,
    required this.degree,
    required this.swami,
    required this.note,
    required this.longitude,
    this.nakshatra = '',
    this.pada = 1,
    this.speedDegPerDay = 0.0,
    this.isRetrograde = false,
    this.isCombust = false,
  });

  final String name;
  final String rashi;
  final String bhava;
  final String degree;
  final String swami;
  final String note;

  /// Sidereal longitude in degrees, 0 to 360. The rashi and
  /// degree strings above are views of this one number, so
  /// divisional charts and dignity never re parse text.
  final double longitude;

  final String nakshatra;
  final int pada;
  final double speedDegPerDay;
  final bool isRetrograde;
  final bool isCombust;

  Map<String, Object?> toJson() => <String, Object?>{
    'name': name,
    'rashi': rashi,
    'bhava': bhava,
    'degree': degree,
    'swami': swami,
    'note': note,
    'longitude': longitude,
    'nakshatra': nakshatra,
    'pada': pada,
    'speedDegPerDay': speedDegPerDay,
    'isRetrograde': isRetrograde,
    'isCombust': isCombust,
  };

  static PlanetDetail fromJson(Map<String, dynamic> json) => PlanetDetail(
    name: json['name'] as String? ?? '',
    rashi: json['rashi'] as String? ?? '',
    bhava: json['bhava'] as String? ?? '',
    degree: json['degree'] as String? ?? '',
    swami: json['swami'] as String? ?? '',
    note: json['note'] as String? ?? '',
    longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
    nakshatra: json['nakshatra'] as String? ?? '',
    pada: (json['pada'] as num?)?.toInt() ?? 1,
    speedDegPerDay: (json['speedDegPerDay'] as num?)?.toDouble() ?? 0.0,
    isRetrograde: json['isRetrograde'] as bool? ?? false,
    isCombust: json['isCombust'] as bool? ?? false,
  );
}

/// Planet abbreviations used in the chart and the planet list,
/// in the same order as the planet details table.
const Map<String, String> kPlanetAbbreviations = <String, String>{
  'Sun': 'Su',
  'Moon': 'Mo',
  'Mars': 'Ma',
  'Mercury': 'Me',
  'Jupiter': 'Ju',
  'Venus': 'Ve',
  'Saturn': 'Sa',
  'Rahu': 'Ra',
  'Ketu': 'Ke',
};
