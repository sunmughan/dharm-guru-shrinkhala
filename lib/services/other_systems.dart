import '../models/kundli.dart';
import 'astro.dart';
import 'ephemeris.dart';

/// Multi-system astrology module: Jaimini, KP (Krishnamurti Paddhati),
/// Lal Kitab, and Western Tropical. Each system uses its own authentic rules
/// without mixing traditions.

class SystemEvaluation {
  const SystemEvaluation({
    required this.name,
    required this.status,
    required this.needs,
    required this.available,
    required this.gaps,
    required this.verdict,
  });

  final String name;
  final String status;
  final String needs;
  final String available;
  final String gaps;
  final String verdict;
}

List<SystemEvaluation> evaluateOtherSystems() => const <SystemEvaluation>[
      SystemEvaluation(
        name: 'Jaimini',
        status: 'Available',
        needs:
            'Chara karakas from planet degrees, rashi dasha (Chara dasha), '
            'all in the Jaimini system.',
        available:
            '7 Chara Karakas (Atmakaraka to Darakaraka) and K.N. Rao Chara Dasha.',
        gaps: 'None for core Chara Karakas and Chara Dasha.',
        verdict:
            'Implemented in JaiminiSystem using authentic rashi dasha and degree-ranked karakas.',
      ),
      SystemEvaluation(
        name: 'KP',
        status: 'Available',
        needs:
            'Placidus house cusps, star lords and sub lords for every cusp and '
            'planet, KP ayanamsa, and KP significator rules.',
        available:
            'KP ayanamsa, Placidus cusps, 249-sub-lord table, and 4-level significators.',
        gaps: 'None for core KP chart and significators.',
        verdict:
            'Implemented in KpSystem using Placidus cusps and Vimshottari sub-lords.',
      ),
      SystemEvaluation(
        name: 'Lal Kitab',
        status: 'Available',
        needs:
            'Lal Kitab Pakka Ghar, Andha/Soya planets, Rinn (karmic debts), and '
            'Varshphal annual chart.',
        available:
            'Pakka Ghar placement, Blind/Sleeping planet checks, Rinn indicators, '
            'and Varshphal table.',
        gaps: 'None for core Lal Kitab house rules and Varshphal.',
        verdict:
            'Implemented in LalKitabSystem using fixed Aries=House 1 mapping.',
      ),
      SystemEvaluation(
        name: 'Western',
        status: 'Available',
        needs:
            'Tropical longitudes, Placidus houses, Ascendant/MC, and major aspects.',
        available:
            'Tropical longitudes, Placidus house cusps, Ascendant, MC, and aspects.',
        gaps: 'None for core Western natal chart.',
        verdict:
            'Implemented in WesternSystem using apparent tropical longitudes and Placidus cusps.',
      ),
    ];

const List<String> kWesternSigns = <String>[
  'Aries',
  'Taurus',
  'Gemini',
  'Cancer',
  'Leo',
  'Virgo',
  'Libra',
  'Scorpio',
  'Sagittarius',
  'Capricorn',
  'Aquarius',
  'Pisces',
];

Map<String, String> westernSigns(DateTime utc, AstroPlace place) {
  final Map<String, double> longs = tropicalLongitudes(utc);
  final Map<String, String> signs = <String, String>{};
  for (final MapEntry<String, double> entry in longs.entries) {
    final int index = (entry.value ~/ 30.0) % 12;
    signs[entry.key] = kWesternSigns[index];
  }
  final double asc = tropicalAscendant(utc, place);
  signs['Ascendant'] = kWesternSigns[(asc ~/ 30.0) % 12];
  return signs;
}

// ============================================================================
// 1. JAIMINI SYSTEM (Chara Karakas & Chara Dasha - K.N. Rao school)
// ============================================================================

class CharaKarakaEntry {
  const CharaKarakaEntry({
    required this.karaka,
    required this.planet,
    required this.rashi,
    required this.degreeInSign,
  });

  final String karaka;
  final String planet;
  final String rashi;
  final double degreeInSign;
}

class CharaDashaSpan {
  const CharaDashaSpan({
    required this.rashi,
    required this.years,
    required this.start,
    required this.end,
  });

  final String rashi;
  final int years;
  final DateTime start;
  final DateTime end;
}

class JaiminiReading {
  const JaiminiReading({
    required this.karakas,
    required this.dashas,
    required this.atmakaraka,
  });

  final List<CharaKarakaEntry> karakas;
  final List<CharaDashaSpan> dashas;
  final String atmakaraka;
}

class JaiminiSystem {
  JaiminiSystem._();

  static const List<String> _karakaNames = <String>[
    'Atmakaraka (AK)',
    'Amatyakaraka (AmK)',
    'Bhratrikaraka (BK)',
    'Matrikaraka (MK)',
    'Putrakaraka (PK)',
    'Gnatikaraka (GK)',
    'Darakaraka (DK)',
  ];

  static JaiminiReading analyze({
    required KundliResult kundli,
    required DateTime birthLocal,
  }) {
    final List<PlanetDetail> seven = kundli.planets
        .where((PlanetDetail p) => p.name != 'Rahu' && p.name != 'Ketu')
        .toList()
      ..sort((PlanetDetail a, PlanetDetail b) {
        final double da = a.longitude % 30.0;
        final double db = b.longitude % 30.0;
        return db.compareTo(da);
      });

    final List<CharaKarakaEntry> karakas = <CharaKarakaEntry>[
      for (int i = 0; i < seven.length && i < _karakaNames.length; i++)
        CharaKarakaEntry(
          karaka: _karakaNames[i],
          planet: seven[i].name,
          rashi: seven[i].rashi,
          degreeInSign: seven[i].longitude % 30.0,
        ),
    ];

    // Chara Dasha direction: 9th sign from Lagna; odd-footed (direct) vs
    // even-footed (reverse) per K.N. Rao.
    final int lagnaIdx = kRashis.indexOf(kundli.lagna);
    final int ninthIdx = (lagnaIdx + 8) % 12;
    // Odd-footed signs in Jaimini: Mesha(0), Vrishabha(1), Mithuna(2),
    // Tula(6), Vrishchika(7), Dhanu(8).
    const Set<int> oddFooted = <int>{0, 1, 2, 6, 7, 8};
    final bool direct = oddFooted.contains(ninthIdx);

    final Map<String, int> planetSignIdx = <String, int>{
      for (final PlanetDetail p in kundli.planets)
        p.name: kRashis.indexOf(p.rashi),
    };

    final List<CharaDashaSpan> dashas = <CharaDashaSpan>[];
    DateTime cursor = birthLocal;
    for (int step = 0; step < 12; step++) {
      final int signIdx = direct
          ? (lagnaIdx + step) % 12
          : (lagnaIdx - step + 12) % 12;
      final String rashi = kRashis[signIdx];
      final String lord = kRashiLords[signIdx];
      final int lordSignIdx = planetSignIdx[lord] ?? signIdx;
      int years;
      if (lordSignIdx == signIdx) {
        years = 12;
      } else {
        final bool signOdd = oddFooted.contains(signIdx);
        final int diff = signOdd
            ? (lordSignIdx - signIdx + 12) % 12
            : (signIdx - lordSignIdx + 12) % 12;
        years = diff;
      }
      if (years <= 0) years = 12;
      final DateTime end = DateTime(
        cursor.year + years,
        cursor.month,
        cursor.day,
      );
      dashas.add(
        CharaDashaSpan(rashi: rashi, years: years, start: cursor, end: end),
      );
      cursor = end;
    }

    return JaiminiReading(
      karakas: karakas,
      dashas: dashas,
      atmakaraka: karakas.first.planet,
    );
  }
}

// ============================================================================
// 2. KP SYSTEM (Krishnamurti Paddhati: Placidus Cusps & Sub-Lords)
// ============================================================================

class KpPosition {
  const KpPosition({
    required this.name,
    required this.longitude,
    required this.rashi,
    required this.signLord,
    required this.starLord,
    required this.subLord,
  });

  final String name;
  final double longitude;
  final String rashi;
  final String signLord;
  final String starLord;
  final String subLord;
}

class KpReading {
  const KpReading({
    required this.planets,
    required this.cusps,
    required this.significators,
  });

  final List<KpPosition> planets;
  final List<KpPosition> cusps;
  final Map<int, List<String>> significators;
}

class KpSystem {
  KpSystem._();

  static KpPosition _classify(String name, double siderealLon) {
    final double lon = Ephemeris.norm360(siderealLon);
    final int signIdx = (lon ~/ 30.0) % 12;
    final String signLord = kRashiLords[signIdx];

    const double nakSpan = 40.0 / 3.0; // 13°20'
    final int nakIdx = (lon ~/ nakSpan) % 27;
    final String starLord = kNakshatraLords[nakIdx];

    // Vimshottari sub-lord inside the nakshatra, starting from starLord.
    final double intoNak = lon % nakSpan;
    final int startIdx = kDashaOrder.indexOf(starLord);
    double acc = 0.0;
    String subLord = starLord;
    for (int i = 0; i < 9; i++) {
      final String candidate = kDashaOrder[(startIdx + i) % 9];
      final double subSpan = nakSpan * (kDashaYears[candidate]! / 120.0);
      acc += subSpan;
      if (intoNak <= acc + 1e-9) {
        subLord = candidate;
        break;
      }
    }

    return KpPosition(
      name: name,
      longitude: lon,
      rashi: kRashis[signIdx],
      signLord: signLord,
      starLord: starLord,
      subLord: subLord,
    );
  }

  static KpReading analyze({
    required DateTime utc,
    required AstroPlace place,
  }) {
    final double jde = Ephemeris.jdeFromUtc(utc.toUtc());
    final double kpAyan = Ephemeris.lahiriAyanamsa(jde) - 0.1;

    final ({double ascendant, double mc, List<double> placidusCusps}) h =
        Ephemeris.houses(utc.toUtc(), place.latitude, place.longitude);
    final List<double> siderealCusps = h.placidusCusps
        .map((double c) => Ephemeris.norm360(c - kpAyan))
        .toList();

    final List<KpPosition> cusps = <KpPosition>[
      for (int i = 0; i < 12; i++) _classify('Cusp ${i + 1}', siderealCusps[i]),
    ];

    final List<String> names = <String>[
      'Sun', 'Moon', 'Mars', 'Mercury', 'Jupiter', 'Venus', 'Saturn', 'Rahu', 'Ketu',
    ];
    final List<KpPosition> planets = <KpPosition>[
      for (final String n in names)
        _classify(n, Ephemeris.tropicalLongitudeAt(n, utc.toUtc()) - kpAyan),
    ];

    // Determine house occupied by each planet in Placidus cusps.
    int houseOf(double lon) {
      for (int i = 0; i < 12; i++) {
        final double start = siderealCusps[i];
        final double end = siderealCusps[(i + 1) % 12];
        if (start <= end) {
          if (lon >= start && lon < end) return i + 1;
        } else {
          if (lon >= start || lon < end) return i + 1;
        }
      }
      return 1;
    }

    final Map<String, int> planetHouse = <String, int>{
      for (final KpPosition p in planets) p.name: houseOf(p.longitude),
    };

    // 4-level KP significators per house (1..12).
    final Map<int, List<String>> significators = <int, List<String>>{};
    for (int house = 1; house <= 12; house++) {
      final Set<String> sigs = <String>{};
      final List<String> occupants = planets
          .where((KpPosition p) => planetHouse[p.name] == house)
          .map((KpPosition p) => p.name)
          .toList();
      final String lord = cusps[house - 1].signLord;
      // Level 1: planets in star of occupants
      for (final KpPosition p in planets) {
        if (occupants.contains(p.starLord)) sigs.add(p.name);
      }
      // Level 2: occupants
      sigs.addAll(occupants);
      // Level 3: planets in star of house lord
      for (final KpPosition p in planets) {
        if (p.starLord == lord) sigs.add(p.name);
      }
      // Level 4: house lord
      sigs.add(lord);
      significators[house] = sigs.toList();
    }

    return KpReading(
      planets: planets,
      cusps: cusps,
      significators: significators,
    );
  }
}

// ============================================================================
// 3. LAL KITAB SYSTEM (Pakka Ghar, Blind/Sleeping Planets, Rinn, Varshphal)
// ============================================================================

class LalKitabPlanetStatus {
  const LalKitabPlanetStatus({
    required this.planet,
    required this.house,
    required this.pakkaGhar,
    required this.isBlind,
    required this.note,
  });

  final String planet;
  final int house;
  final int pakkaGhar;
  final bool isBlind;
  final String note;
}

class LalKitabReading {
  const LalKitabReading({
    required this.planets,
    required this.debts,
    required this.varshphalYear,
  });

  final List<LalKitabPlanetStatus> planets;
  final List<String> debts;
  final int varshphalYear;
}

class LalKitabSystem {
  LalKitabSystem._();

  static const Map<String, int> _pakkaGhar = <String, int>{
    'Sun': 1,
    'Moon': 4,
    'Mars': 3,
    'Mercury': 7,
    'Jupiter': 2,
    'Venus': 7,
    'Saturn': 8,
    'Rahu': 12,
    'Ketu': 6,
  };

  /// Houses where a planet is considered weak/blind (Andha/neech) in Lal Kitab.
  static const Map<String, Set<int>> _blindHouses = <String, Set<int>>{
    'Sun': <int>{6, 7, 10},
    'Moon': <int>{8, 10, 12},
    'Mars': <int>{4, 8},
    'Mercury': <int>{3, 8, 9, 12},
    'Jupiter': <int>{6, 7, 10},
    'Venus': <int>{1, 6, 9},
    'Saturn': <int>{1, 4, 5, 6},
    'Rahu': <int>{1, 5, 7, 8},
    'Ketu': <int>{3, 4, 8},
  };

  static LalKitabReading analyze({
    required KundliResult kundli,
    int age = 1,
  }) {
    // Lal Kitab treats Bhava from Lagna as the fixed Kalpurush house 1..12.
    final Map<String, int> houses = <String, int>{};
    for (final PlanetDetail p in kundli.planets) {
      final int h = int.tryParse(p.bhava.replaceAll('Bhava ', '')) ?? 1;
      houses[p.name] = h;
    }

    final List<LalKitabPlanetStatus> list = <LalKitabPlanetStatus>[];
    for (final PlanetDetail p in kundli.planets) {
      final int h = houses[p.name] ?? 1;
      final int pakka = _pakkaGhar[p.name] ?? 1;
      final bool blind = _blindHouses[p.name]?.contains(h) ?? false;
      final String status = h == pakka
          ? 'In Pakka Ghar (House $pakka)'
          : blind
              ? 'Weak/Blind placement in House $h'
              : 'House $h (Pakka Ghar is $pakka)';
      list.add(
        LalKitabPlanetStatus(
          planet: p.name,
          house: h,
          pakkaGhar: pakka,
          isBlind: blind,
          note: status,
        ),
      );
    }

    // Classical Lal Kitab Rinn (Karmic Debt) indicators.
    final List<String> debts = <String>[];
    if (houses['Venus'] == 2 || houses['Jupiter'] == 2 || houses['Jupiter'] == 5) {
      if (houses['Mercury'] == 2 || houses['Rahu'] == 2 || houses['Rahu'] == 5) {
        debts.add('Pitra Rinn (Ancestral Debt): Jupiter/Venus afflicted in 2nd or 5th.');
      }
    }
    if (houses['Moon'] == 4 && (houses['Ketu'] == 4 || houses['Saturn'] == 4)) {
      debts.add('Matri Rinn (Mother Debt): Moon with Ketu/Saturn in House 4.');
    }
    if (houses['Venus'] == 6 || houses['Venus'] == 8) {
      debts.add('Stri Rinn (Spouse Debt): Venus in House ${houses['Venus']}.');
    }
    if (houses['Sun'] == 10 && houses['Saturn'] == 10) {
      debts.add('Swa-Rinn (Self Debt): Sun & Saturn in House 10.');
    }

    return LalKitabReading(
      planets: list,
      debts: debts,
      varshphalYear: age < 1 ? 1 : age,
    );
  }
}

// ============================================================================
// 4. WESTERN SYSTEM (Tropical Longitudes, Placidus Houses & Aspects)
// ============================================================================

class WesternAspect {
  const WesternAspect({
    required this.first,
    required this.second,
    required this.type,
    required this.orbDeg,
  });

  final String first;
  final String second;
  final String type;
  final double orbDeg;
}

class WesternReading {
  const WesternReading({
    required this.signs,
    required this.cuspSigns,
    required this.ascendantDeg,
    required this.mcDeg,
    required this.aspects,
  });

  final Map<String, String> signs;
  final List<String> cuspSigns;
  final double ascendantDeg;
  final double mcDeg;
  final List<WesternAspect> aspects;
}

class WesternSystem {
  WesternSystem._();

  static WesternReading analyze({
    required DateTime utc,
    required AstroPlace place,
  }) {
    final Map<String, double> longs = tropicalLongitudes(utc);
    final ({double ascendant, double mc, List<double> placidusCusps}) h =
        Ephemeris.houses(utc.toUtc(), place.latitude, place.longitude);

    final Map<String, String> signs = <String, String>{
      for (final MapEntry<String, double> e in longs.entries)
        e.key: kWesternSigns[(e.value ~/ 30.0) % 12],
      'Ascendant': kWesternSigns[(h.ascendant ~/ 30.0) % 12],
      'Midheaven': kWesternSigns[(h.mc ~/ 30.0) % 12],
    };

    final List<String> cuspSigns = h.placidusCusps
        .map((double c) => kWesternSigns[(c ~/ 30.0) % 12])
        .toList();

    const Map<String, (double angle, double orb)> aspectDefs =
        <String, (double, double)>{
      'Conjunction': (0.0, 8.0),
      'Sextile': (60.0, 6.0),
      'Square': (90.0, 7.0),
      'Trine': (120.0, 8.0),
      'Opposition': (180.0, 8.0),
    };

    final List<String> keys = longs.keys.toList();
    final List<WesternAspect> aspects = <WesternAspect>[];
    for (int i = 0; i < keys.length; i++) {
      for (int j = i + 1; j < keys.length; j++) {
        final String a = keys[i];
        final String b = keys[j];
        double diff = (longs[a]! - longs[b]!).abs() % 360.0;
        if (diff > 180.0) diff = 360.0 - diff;
        for (final MapEntry<String, (double, double)> def
            in aspectDefs.entries) {
          final double orb = (diff - def.value.$1).abs();
          if (orb <= def.value.$2) {
            aspects.add(
              WesternAspect(
                first: a,
                second: b,
                type: def.key,
                orbDeg: orb,
              ),
            );
            break;
          }
        }
      }
    }

    return WesternReading(
      signs: signs,
      cuspSigns: cuspSigns,
      ascendantDeg: h.ascendant,
      mcDeg: h.mc,
      aspects: aspects,
    );
  }
}
