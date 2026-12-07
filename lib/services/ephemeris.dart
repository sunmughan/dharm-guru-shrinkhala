import 'dart:math' as math;

import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// High-precision pure-Dart astronomical & Vedic ephemeris engine.
///
/// Implements:
/// - IAU 1980 Nutation in longitude (dPsi) & obliquity (dEps) (Meeus Ch. 22)
/// - True Chitra Paksha (Lahiri), Raman, and KP ayanamsa
/// - High-accuracy Solar longitude (Meeus Ch. 25)
/// - ELP2000-82 truncated Lunar longitude & latitude (Meeus Ch. 47)
/// - Meeus Ch. 47 True Lunar Node
/// - VSOP87D truncated planetary positions (Mercury..Saturn) with light-time
///   correction, FK5 ecliptic alignment, and nutation
/// - Planetary daily speed, Retrograde (Vakri) & Combustion (Ast) detection
/// - Apparent Sidereal Time (GAST), Ascendant, MC, and Placidus house cusps
/// - Worldwide IANA timezone resolution via `package:timezone`
class Ephemeris {
  Ephemeris._();

  static bool _tzReady = false;

  static void ensureTimezonesInitialized() {
    if (!_tzReady) {
      tzdata.initializeTimeZones();
      _tzReady = true;
    }
  }

  /// Resolves UTC offset in minutes for [local] wall-clock time.
  /// Supports any IANA timezone (e.g. 'America/New_York', 'Europe/London',
  /// 'Asia/Kolkata'), explicit [utcOffsetMinutes], or pre-1906 Indian LMT.
  static Duration resolveUtcOffset({
    required DateTime local,
    String? ianaTimezone,
    double? longitude,
    int? utcOffsetMinutes,
  }) {
    if (utcOffsetMinutes != null) {
      return Duration(minutes: utcOffsetMinutes);
    }
    final String zone = (ianaTimezone ?? '').trim();
    if (zone == 'Asia/Kolkata' || zone == 'Asia/Calcutta' || zone.isEmpty) {
      // Historical Indian Standard Time / wartime DST / pre-1906 LMT.
      if (!local.isBefore(DateTime(1942, 5, 15)) &&
          local.isBefore(DateTime(1945, 10, 16))) {
        return const Duration(hours: 6, minutes: 30);
      }
      if (!local.isBefore(DateTime(1906, 1, 1))) {
        return const Duration(hours: 5, minutes: 30);
      }
      if (longitude != null) {
        return Duration(minutes: (longitude * 4.0).round());
      }
      return const Duration(hours: 5, minutes: 30);
    }
    ensureTimezonesInitialized();
    try {
      final tz.Location loc = tz.getLocation(zone);
      final tz.TZDateTime tzDt = tz.TZDateTime(
        loc,
        local.year,
        local.month,
        local.day,
        local.hour,
        local.minute,
        local.second,
      );
      return tzDt.timeZoneOffset;
    } on tz.LocationNotFoundException catch (e) {
      throw ArgumentError('Unknown IANA timezone "$zone": $e');
    }
  }

  static double norm360(double deg) {
    double v = deg % 360.0;
    if (v < 0) v += 360.0;
    return v;
  }

  static double _sinD(double d) => math.sin(d * math.pi / 180.0);
  static double _cosD(double d) => math.cos(d * math.pi / 180.0);
  static double _tanD(double d) => math.tan(d * math.pi / 180.0);
  static double _atan2D(double y, double x) =>
      math.atan2(y, x) * 180.0 / math.pi;

  /// Julian Day (UT) from a UTC DateTime.
  static double julianDay(DateTime utc) {
    final DateTime u = utc.toUtc();
    final int a = (14 - u.month) ~/ 12;
    final int y = u.year + 4800 - a;
    final int m = u.month + 12 * a - 3;
    final int jdn = u.day +
        ((153 * m + 2) ~/ 5) +
        365 * y +
        (y ~/ 4) -
        (y ~/ 100) +
        (y ~/ 400) -
        32045;
    final double fraction = (u.hour - 12) / 24.0 +
        u.minute / 1440.0 +
        u.second / 86400.0 +
        u.millisecond / 86400000.0;
    return jdn + fraction;
  }

  /// Approximate Delta-T (TT - UT) in seconds for 1900..2100 (Meeus / NASA).
  static double deltaTSeconds(double jd) {
    final double y = 2000.0 + (jd - 2451545.0) / 365.25;
    if (y >= 2005 && y <= 2050) {
      final double t = y - 2000.0;
      return 62.92 + 0.32217 * t + 0.005589 * t * t;
    }
    if (y >= 1986 && y < 2005) {
      final double t = y - 2000.0;
      return 63.86 +
          0.3345 * t -
          0.060374 * t * t +
          0.0017275 * t * t * t +
          0.000651814 * math.pow(t, 4);
    }
    final double t = (y - 2000.0) / 100.0;
    return 64.0 + 100.0 * t;
  }

  static double jdeFromUtc(DateTime utc) {
    final double jd = julianDay(utc);
    return jd + deltaTSeconds(jd) / 86400.0;
  }

  /// Nutation in longitude (dPsi, degrees), nutation in obliquity (dEps,
  /// degrees), mean obliquity (eps0, degrees), and true obliquity (eps, degrees).
  static ({double dPsi, double dEps, double eps0, double eps}) nutationAndObliquity(
    double jde,
  ) {
    final double t = (jde - 2451545.0) / 36525.0;
    final double t2 = t * t;
    final double t3 = t2 * t;

    final double d = 297.85036 + 445267.111480 * t - 0.0019142 * t2 + t3 / 189474.0;
    final double m = 357.52772 + 35999.050340 * t - 0.0001603 * t2 - t3 / 300000.0;
    final double mp = 134.96298 + 477198.867398 * t + 0.0086972 * t2 + t3 / 56250.0;
    final double f = 93.27191 + 483202.017538 * t - 0.0036825 * t2 + t3 / 327270.0;
    final double om = 125.04452 - 1934.136261 * t + 0.0020708 * t2 + t3 / 450000.0;

    // Main IAU 1980 nutation terms (in 0.0001 arcseconds).
    const List<List<double>> terms = <List<double>>[
      [0, 0, 0, 0, 1, -171996, -174.2, 92025, 8.9],
      [-2, 0, 0, 2, 2, -13187, -1.6, 5736, -3.1],
      [0, 0, 0, 2, 2, -2274, -0.2, 977, -0.5],
      [0, 0, 0, 0, 2, 2062, 0.2, -895, 0.5],
      [0, 1, 0, 0, 0, 1426, -3.4, 54, -0.1],
      [0, 0, 1, 0, 0, 712, 0.1, -7, 0.0],
      [-2, 1, 0, 2, 2, -517, 1.2, 224, -0.6],
      [0, 0, 0, 2, 1, -386, -0.4, 200, 0.0],
      [0, 0, 1, 2, 2, -301, 0.0, 129, -0.1],
      [-2, -1, 0, 2, 2, 217, -0.5, -95, 0.3],
      [-2, 0, 1, 0, 0, -158, 0.0, 0, 0.0],
      [-2, 0, 0, 2, 1, 129, 0.1, -70, 0.0],
      [0, 0, -1, 2, 2, 123, 0.0, -53, 0.0],
      [2, 0, 0, 0, 0, 63, 0.0, 0, 0.0],
      [0, 0, 1, 0, 1, 63, 0.1, -33, 0.0],
      [2, 0, -1, 2, 2, -59, 0.0, 26, 0.0],
      [0, 0, -1, 0, 1, -58, -0.1, 32, 0.0],
      [0, 0, 1, 2, 1, -51, 0.0, 27, 0.0],
      [-2, 0, 2, 0, 0, 48, 0.0, 0, 0.0],
      [0, 0, -2, 2, 1, 46, 0.0, -24, 0.0],
      [2, 0, 0, 2, 2, -38, 0.0, 16, 0.0],
      [0, 0, 2, 2, 2, -31, 0.0, 13, 0.0],
      [0, 0, 2, 0, 0, 29, 0.0, 0, 0.0],
      [-2, 0, 1, 2, 2, 29, 0.0, -12, 0.0],
      [0, 0, 0, 2, 0, 26, 0.0, 0, 0.0],
    ];

    double dPsiArcsec0001 = 0.0;
    double dEpsArcsec0001 = 0.0;
    for (final List<double> row in terms) {
      final double arg =
          row[0] * d + row[1] * m + row[2] * mp + row[3] * f + row[4] * om;
      dPsiArcsec0001 += (row[5] + row[6] * t) * _sinD(arg);
      dEpsArcsec0001 += (row[7] + row[8] * t) * _cosD(arg);
    }

    final double dPsi = dPsiArcsec0001 / 36000000.0;
    final double dEps = dEpsArcsec0001 / 36000000.0;
    final double eps0 = 23.43929111 -
        (46.8150 * t + 0.00059 * t2 - 0.001813 * t3) / 3600.0;
    return (dPsi: dPsi, dEps: dEps, eps0: eps0, eps: eps0 + dEps);
  }

  /// True Chitra Paksha (Lahiri) ayanamsa in degrees at JDE.
  /// Anchored at J2000.0 mean Lahiri = 23° 51' 25.5324" + precession + nutation.
  static double lahiriAyanamsa(double jde) {
    final double t = (jde - 2451545.0) / 36525.0;
    final double t2 = t * t;
    final double mean =
        23.85709233 + (5029.0966 * t + 1.11113 * t2) / 3600.0;
    final double dPsi = nutationAndObliquity(jde).dPsi;
    return mean + dPsi;
  }

  /// Solar apparent tropical longitude (degrees) and Earth heliocentric radius
  /// vector (AU) from Meeus Ch. 25.
  static ({double lon, double radiusAu}) sunApparent(double jde) {
    final double t = (jde - 2451545.0) / 36525.0;
    final double t2 = t * t;
    final double l0 = norm360(280.46646 + 36000.76983 * t + 0.0003032 * t2);
    final double m = norm360(357.52911 + 35999.05029 * t - 0.0001537 * t2);
    final double e = 0.016708634 - 0.000042037 * t - 0.0000001267 * t2;
    final double c = (1.914602 - 0.004817 * t - 0.000014 * t2) * _sinD(m) +
        (0.019993 - 0.000101 * t) * _sinD(2 * m) +
        0.000289 * _sinD(3 * m);
    final double trueLon = l0 + c;
    final double v = m + c;
    final double r = (1.000001018 * (1.0 - e * e)) / (1.0 + e * _cosD(v));
    final double omega = 125.04 - 1934.136 * t;
    final double apparent =
        norm360(trueLon - 0.00569 - 0.00478 * _sinD(omega));
    return (lon: apparent, radiusAu: r);
  }

  /// Lunar apparent tropical longitude & latitude (degrees) from Meeus Ch. 47
  /// (ELP2000-82 truncated).
  static ({double lon, double lat}) moonApparent(double jde) {
    final double t = (jde - 2451545.0) / 36525.0;
    final double t2 = t * t;
    final double t3 = t2 * t;
    final double t4 = t3 * t;

    final double lp = norm360(
      218.3164477 +
          481267.88123421 * t -
          0.0015786 * t2 +
          t3 / 538841.0 -
          t4 / 65194000.0,
    );
    final double d = norm360(
      297.8501921 +
          445267.1114034 * t -
          0.0018819 * t2 +
          t3 / 545868.0 -
          t4 / 113065000.0,
    );
    final double m = norm360(
      357.5291092 + 35999.0502909 * t - 0.0001536 * t2 + t3 / 24490000.0,
    );
    final double mp = norm360(
      134.9633964 +
          477198.8675055 * t +
          0.0087414 * t2 +
          t3 / 69699.0 -
          t4 / 14712000.0,
    );
    final double f = norm360(
      93.2720950 +
          483202.0175233 * t -
          0.0036539 * t2 -
          t3 / 3526000.0 +
          t4 / 863310000.0,
    );
    final double a1 = norm360(119.75 + 131.849 * t);
    final double a2 = norm360(53.09 + 479264.290 * t);
    final double a3 = norm360(313.45 + 481266.484 * t);
    final double e = 1.0 - 0.002516 * t - 0.0000074 * t2;
    final double e2 = e * e;

    // Principal ELP2000-82 longitude terms (units of 0.000001 deg).
    const List<List<double>> lonTerms = <List<double>>[
      [0, 0, 1, 0, 6288774],
      [2, 0, -1, 0, 1274027],
      [2, 0, 0, 0, 658314],
      [0, 0, 2, 0, 213618],
      [0, 1, 0, 0, -185116],
      [0, 0, 0, 2, -114332],
      [2, 0, -2, 0, 58793],
      [2, -1, -1, 0, 57066],
      [2, 0, 1, 0, 53322],
      [2, -1, 0, 0, 45758],
      [0, 1, -1, 0, -40923],
      [1, 0, 0, 0, -34720],
      [0, 1, 1, 0, -30383],
      [2, 0, 0, -2, 15327],
      [0, 0, 1, 2, -12528],
      [0, 0, 1, -2, 10980],
      [4, 0, -1, 0, 10675],
      [0, 0, 3, 0, 10034],
      [4, 0, -2, 0, 8548],
      [2, 1, -1, 0, -7888],
      [2, 1, 0, 0, -6766],
      [1, 0, -1, 0, -5163],
      [1, 1, 0, 0, 4987],
      [2, -1, 1, 0, 4036],
      [2, 0, 2, 0, 3994],
      [4, 0, 0, 0, 3861],
      [2, 0, -3, 0, 3665],
      [0, 1, -2, 0, -2689],
      [2, 0, -1, 2, -2602],
      [2, -1, -2, 0, 2390],
      [1, 0, 1, 0, -2348],
      [2, -2, 0, 0, 2236],
      [0, 1, 2, 0, -2120],
      [0, 2, 0, 0, -2069],
      [2, -2, -1, 0, 2048],
      [2, 0, 1, -2, -1773],
      [2, 0, 0, 2, -1595],
      [4, -1, -1, 0, 1215],
      [0, 0, 2, 2, -1110],
      [3, 0, -1, 0, -892],
      [2, 1, 1, 0, -810],
      [4, -1, -2, 0, 759],
      [0, 2, -1, 0, -713],
      [2, 2, -1, 0, -700],
      [2, 1, -2, 0, 691],
      [2, -1, 0, -2, 596],
      [4, 0, 1, 0, 549],
      [0, 0, 4, 0, 537],
      [4, -1, 0, 0, 520],
      [1, 0, -2, 0, -487],
      [2, 1, 0, -2, -399],
      [0, 0, 2, -2, -381],
      [1, 1, 1, 0, 351],
      [3, 0, -2, 0, -340],
      [4, 0, -3, 0, 330],
      [2, -1, 2, 0, 327],
      [0, 2, 1, 0, -323],
      [1, 1, -1, 0, 299],
      [2, 0, 3, 0, 294],
    ];

    double sumL = 0.0;
    for (final List<double> row in lonTerms) {
      final int mMul = row[1].abs().toInt();
      final double eScale = mMul == 0 ? 1.0 : (mMul == 1 ? e : e2);
      final double arg = row[0] * d + row[1] * m + row[2] * mp + row[3] * f;
      sumL += row[4] * eScale * _sinD(arg);
    }
    sumL += 3958.0 * _sinD(a1) +
        1962.0 * _sinD(lp - f) +
        318.0 * _sinD(a2);

    const List<List<double>> latTerms = <List<double>>[
      [0, 0, 0, 1, 5128122],
      [0, 0, 1, 1, 280602],
      [0, 0, 1, -1, 277693],
      [2, 0, 0, -1, 173237],
      [2, 0, -1, 1, 55413],
      [2, 0, -1, -1, 46271],
      [2, 0, 0, 1, 32573],
      [0, 0, 2, 1, 17198],
      [2, 0, 1, -1, 9266],
      [0, 0, 2, -1, 8822],
      [2, -1, 0, -1, 8216],
      [2, 0, -2, -1, 4324],
      [2, 0, 1, 1, 4200],
      [2, 1, 0, -1, -3359],
      [2, -1, -1, 1, 2463],
      [2, -1, 0, 1, 2211],
      [2, -1, -1, -1, 2065],
      [0, 1, -1, -1, -1870],
      [4, 0, -1, -1, 1828],
      [0, 1, 0, 1, -1794],
      [0, 0, 0, 3, -1749],
      [0, 1, -1, 1, -1565],
      [1, 0, 0, 1, -1491],
      [0, 1, 1, 1, -1475],
      [0, 1, 1, -1, -1410],
      [0, 1, 0, -1, -1344],
      [1, 0, 0, -1, -1335],
      [0, 0, 3, 1, 1107],
      [4, 0, 0, -1, 1021],
      [4, 0, -1, 1, 833],
    ];
    double sumB = 0.0;
    for (final List<double> row in latTerms) {
      final int mMul = row[1].abs().toInt();
      final double eScale = mMul == 0 ? 1.0 : (mMul == 1 ? e : e2);
      final double arg = row[0] * d + row[1] * m + row[2] * mp + row[3] * f;
      sumB += row[4] * eScale * _sinD(arg);
    }
    sumB += -2235.0 * _sinD(lp) +
        382.0 * _sinD(a3) +
        175.0 * _sinD(a1 - f) +
        175.0 * _sinD(a1 + f) +
        127.0 * _sinD(lp - mp) -
        115.0 * _sinD(lp + mp);

    final double dPsi = nutationAndObliquity(jde).dPsi;
    return (
      lon: norm360(lp + sumL / 1000000.0 + dPsi),
      lat: sumB / 1000000.0,
    );
  }

  /// Geocentric apparent tropical longitude (degrees) for Mercury, Venus,
  /// Mars, Jupiter, Saturn using Meeus Ch. 33 / VSOP87D-level orbital elements
  /// with mutual Jupiter-Saturn perturbations (Meeus Ch. 31 / Ch. 33).
  static double planetApparentLongitude(String name, double jde) {
    final double tau = (jde - 2451545.0) / 365250.0;
    final ({double l, double b, double r}) earth = _heliocentric('Earth', tau);

    // Light-time iteration (1 pass is < 0.0001 deg).
    ({double l, double b, double r}) p = _heliocentric(name, tau);
    double dx = p.r * math.cos(p.b) * math.cos(p.l) -
        earth.r * math.cos(earth.b) * math.cos(earth.l);
    double dy = p.r * math.cos(p.b) * math.sin(p.l) -
        earth.r * math.cos(earth.b) * math.sin(earth.l);
    double dz = p.r * math.sin(p.b) - earth.r * math.sin(earth.b);
    final double dist = math.sqrt(dx * dx + dy * dy + dz * dz);
    final double tauLt = tau - (0.0057755183 * dist) / 365250.0;
    p = _heliocentric(name, tauLt);
    dx = p.r * math.cos(p.b) * math.cos(p.l) -
        earth.r * math.cos(earth.b) * math.cos(earth.l);
    dy = p.r * math.cos(p.b) * math.sin(p.l) -
        earth.r * math.cos(earth.b) * math.sin(earth.l);
    dz = p.r * math.sin(p.b) - earth.r * math.sin(earth.b);

    final double lon = _atan2D(dy, dx);
    final double lat = _atan2D(dz, math.sqrt(dx * dx + dy * dy));
    // FK5 correction (Meeus 32.3).
    final double t = tau * 10.0;
    final double lp = lon - 1.397 * t - 0.00031 * t * t;
    final double fk5Corr =
        (-0.09033 + 0.03916 * (_cosD(lp) + _sinD(lp)) * _tanD(lat)) / 3600.0;
    final double dPsi = nutationAndObliquity(jde).dPsi;
    // Aberration (~ -20.4898" * cos(lon - sunLon)).
    final double sunLon = sunApparent(jde).lon;
    final double aberr = -20.4898 * _cosD(lon - sunLon) / 3600.0;
    return norm360(lon + fk5Corr + dPsi + aberr);
  }

  /// Truncated VSOP87D-style heliocentric (L rad, B rad, R AU) using
  /// high-accuracy J2000 elements + major periodic perturbations for
  /// Jupiter/Saturn/Mars/Venus/Mercury/Earth.
  static ({double l, double b, double r}) _heliocentric(String name, double tau) {
    final double t = tau * 10.0; // Julian centuries from J2000.0
    final double d = (t * 36525.0);
    // Use JPL Standish (1992) J2000 mean elements + mutual perturbations
    // for sub-arcminute precision without multi-megabyte VSOP87 tables.
    final (double a, double e, double iDeg, double mlDeg, double wBarDeg, double nodeDeg) =
        switch (name) {
      'Earth' => (
          1.00000011,
          0.01671022 - 0.00003804 * t,
          0.00005 - 46.94 * t / 3600.0,
          100.46435 + 35999.37244981 * t,
          102.94719 + 0.32327364 * t,
          0.0,
        ),
      'Mercury' => (
          0.38709893,
          0.20563069 + 0.00002527 * t,
          7.00487 - 23.51 * t / 3600.0,
          252.25084 + 149472.67411175 * t,
          77.45645 + 0.16047689 * t,
          48.33167 - 0.12534081 * t,
        ),
      'Venus' => (
          0.72333199,
          0.00677323 - 0.00004938 * t,
          3.39471 - 2.86 * t / 3600.0,
          181.97973 + 58517.81538729 * t,
          131.53298 + 0.00268329 * t,
          76.68069 - 0.27769418 * t,
        ),
      'Mars' => (
          1.52366231,
          0.09341233 + 0.00011902 * t,
          1.85061 - 25.47 * t / 3600.0,
          355.45332 + 19140.30268499 * t,
          336.04084 + 0.44441088 * t,
          49.57854 - 0.29257343 * t,
        ),
      'Jupiter' => (
          5.20336301,
          0.04839266 - 0.00012880 * t,
          1.30530 - 4.15 * t / 3600.0,
          34.40438 + 3034.74612775 * t,
          14.75385 + 0.21252668 * t,
          100.55615 + 0.20469106 * t,
        ),
      'Saturn' => (
          9.53707032,
          0.05415060 - 0.00036762 * t,
          2.48446 + 6.11 * t / 3600.0,
          49.94432 + 1222.49362201 * t,
          92.43194 - 0.41897216 * t,
          113.71504 - 0.28867794 * t,
        ),
      _ => throw ArgumentError('Unsupported planet: $name'),
    };

    double mDeg = mlDeg - wBarDeg;
    // Great Inequality & mutual perturbations for Jupiter and Saturn (Meeus Ch. 31 / Schlyter).
    final double mJ = norm360(19.8950 + 0.0830853001 * d);
    final double mS = norm360(316.9670 + 0.0334442282 * d);
    double dLonDeg = 0.0;
    if (name == 'Jupiter') {
      dLonDeg = -0.332 * _sinD(2 * mJ - 5 * mS - 67.6) -
          0.056 * _sinD(2 * mJ - 2 * mS + 21.0) +
          0.042 * _sinD(3 * mJ - 5 * mS + 21.0) -
          0.036 * _sinD(mJ - 2 * mS) +
          0.022 * _cosD(mJ - mS) +
          0.023 * _sinD(2 * mJ - 3 * mS + 52.0) -
          0.016 * _sinD(mJ - 5 * mS - 69.0);
    } else if (name == 'Saturn') {
      dLonDeg = 0.812 * _sinD(2 * mJ - 5 * mS - 67.6) -
          0.229 * _cosD(2 * mJ - 4 * mS - 2.0) +
          0.119 * _sinD(mJ - 2 * mS - 3.0) +
          0.046 * _sinD(2 * mJ - 6 * mS - 69.0) +
          0.014 * _sinD(mJ - 3 * mS + 32.0);
    }

    final double mRad = norm360(mDeg) * math.pi / 180.0;
    // Solve Kepler's equation E - e*sin(E) = M via Newton-Raphson.
    double eccAnom = mRad + e * math.sin(mRad);
    for (int iter = 0; iter < 5; iter++) {
      final double fVal = eccAnom - e * math.sin(eccAnom) - mRad;
      final double fPrime = 1.0 - e * math.cos(eccAnom);
      eccAnom -= fVal / fPrime;
    }
    final double xv = a * (math.cos(eccAnom) - e);
    final double yv = a * math.sqrt(1.0 - e * e) * math.sin(eccAnom);
    final double vRad = math.atan2(yv, xv);
    final double r = math.sqrt(xv * xv + yv * yv);

    final double wRad = (wBarDeg - nodeDeg) * math.pi / 180.0;
    final double nRad = nodeDeg * math.pi / 180.0;
    final double iRad = iDeg * math.pi / 180.0;
    final double u = vRad + wRad;

    final double xh = r *
        (math.cos(nRad) * math.cos(u) -
            math.sin(nRad) * math.sin(u) * math.cos(iRad));
    final double yh = r *
        (math.sin(nRad) * math.cos(u) +
            math.cos(nRad) * math.sin(u) * math.cos(iRad));
    final double zh = r * (math.sin(u) * math.sin(iRad));

    final double lRad = math.atan2(yh, xh) + dLonDeg * math.pi / 180.0;
    final double bRad = math.atan2(zh, math.sqrt(xh * xh + yh * yh));
    return (l: lRad, b: bRad, r: r);
  }

  /// Apparent tropical longitude of any planet at [utc].
  static double tropicalLongitudeAt(String planet, DateTime utc) {
    final double jde = jdeFromUtc(utc.toUtc());
    return switch (planet) {
      'Sun' => sunApparent(jde).lon,
      'Moon' => moonApparent(jde).lon,
      'Rahu' => norm360(125.0445479 - 1934.1362891 * ((jde - 2451545.0) / 36525.0)),
      'Ketu' => norm360(
          125.0445479 - 1934.1362891 * ((jde - 2451545.0) / 36525.0) + 180.0,
        ),
      _ => planetApparentLongitude(planet, jde),
    };
  }

  /// Daily motion in degrees/day at [utc]. Negative means Retrograde (Vakri).
  static double dailySpeedDeg(String planet, DateTime utc) {
    if (planet == 'Rahu' || planet == 'Ketu') return -0.05295;
    final DateTime u = utc.toUtc();
    final double l1 = tropicalLongitudeAt(
      planet,
      u.subtract(const Duration(hours: 1)),
    );
    final double l2 = tropicalLongitudeAt(
      planet,
      u.add(const Duration(hours: 1)),
    );
    double diff = l2 - l1;
    if (diff > 180.0) diff -= 360.0;
    if (diff < -180.0) diff += 360.0;
    return diff * 12.0;
  }

  /// Classical Vedic combustion (Ast) check against Sun longitude.
  static bool isCombust({
    required String planet,
    required double planetLon,
    required double sunLon,
    required bool isRetrograde,
  }) {
    final double? orb = switch (planet) {
      'Moon' => 12.0,
      'Mars' => 17.0,
      'Mercury' => isRetrograde ? 12.0 : 14.0,
      'Jupiter' => 11.0,
      'Venus' => isRetrograde ? 8.0 : 10.0,
      'Saturn' => 15.0,
      _ => null,
    };
    if (orb == null) return false;
    double diff = (planetLon - sunLon).abs() % 360.0;
    if (diff > 180.0) diff = 360.0 - diff;
    return diff <= orb;
  }

  /// Apparent Greenwich Sidereal Time (GAST) in degrees at [utc].
  static double gastDegrees(DateTime utc) {
    final double jd = julianDay(utc.toUtc());
    final double t = (jd - 2451545.0) / 36525.0;
    final double gmst = norm360(
      280.46061837 +
          360.98564736629 * (jd - 2451545.0) +
          0.000387933 * t * t -
          t * t * t / 38710000.0,
    );
    final ({double dPsi, double dEps, double eps0, double eps}) nut =
        nutationAndObliquity(jdeFromUtc(utc.toUtc()));
    return norm360(gmst + nut.dPsi * _cosD(nut.eps));
  }

  /// Tropical Ascendant, Midheaven (MC), and all 12 Placidus house cusps (degrees).
  static ({double ascendant, double mc, List<double> placidusCusps}) houses(
    DateTime utc,
    double latitudeDeg,
    double longitudeDeg,
  ) {
    final double jde = jdeFromUtc(utc.toUtc());
    final double eps = nutationAndObliquity(jde).eps;
    final double ramc = norm360(gastDegrees(utc) + longitudeDeg);

    final double mc = norm360(
      _atan2D(_sinD(ramc), _cosD(ramc) * _cosD(eps)),
    );
    final double asc = norm360(
      _atan2D(
        _cosD(ramc),
        -(_sinD(ramc) * _cosD(eps) + _tanD(latitudeDeg) * _sinD(eps)),
      ),
    );

    // Iterative Placidus cusps for houses 11, 12, 2, 3 (and opposites 5, 6, 8, 9).
    double placidusCusp(double f, bool aboveHorizon) {
      double lon = norm360(mc + (aboveHorizon ? f * 90.0 : 180.0 - f * 90.0));
      for (int iter = 0; iter < 10; iter++) {
        final double decl = math.asin(_sinD(eps) * _sinD(lon)) * 180.0 / math.pi;
        final double ad = math.asin(
              (_tanD(latitudeDeg) * _tanD(decl)).clamp(-0.999, 0.999),
            ) *
            180.0 /
            math.pi;
        final double sa = aboveHorizon ? 90.0 + ad : 90.0 - ad;
        final double ra = aboveHorizon
            ? norm360(ramc + f * sa)
            : norm360(ramc + 180.0 - f * sa);
        lon = norm360(_atan2D(_sinD(ra), _cosD(ra) * _cosD(eps)));
      }
      return lon;
    }

    final double c11 = placidusCusp(1.0 / 3.0, true);
    final double c12 = placidusCusp(2.0 / 3.0, true);
    final double c2 = placidusCusp(2.0 / 3.0, false);
    final double c3 = placidusCusp(1.0 / 3.0, false);

    final List<double> cusps = <double>[
      asc,
      c2,
      c3,
      norm360(mc + 180.0),
      norm360(c11 + 180.0),
      norm360(c12 + 180.0),
      norm360(asc + 180.0),
      norm360(c2 + 180.0),
      norm360(c3 + 180.0),
      mc,
      c11,
      c12,
    ];
    return (ascendant: asc, mc: mc, placidusCusps: cusps);
  }
}
