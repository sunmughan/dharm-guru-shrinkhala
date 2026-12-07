import '../models/kundli.dart';
import 'astro.dart';

/// Generated daily Vedic transit horoscope for any of the 12 Rashis.
class DailyHoroscopeReading {
  const DailyHoroscopeReading({
    required this.rashi,
    required this.date,
    required this.summary,
    required this.career,
    required this.money,
    required this.health,
    required this.love,
    required this.luckyNumber,
    required this.luckyColour,
    required this.moonTransitRashi,
    required this.moonHouse,
  });

  final String rashi;
  final String date;
  final String summary;
  final String career;
  final String money;
  final String health;
  final String love;
  final String luckyNumber;
  final String luckyColour;
  final String moonTransitRashi;
  final int moonHouse;
}

/// Computes a real daily horoscope for any Rashi using today's Vedic
/// planetary transits (Chandra Gochar house from the user's Rashi, Sun,
/// Jupiter, Saturn, and weekday lord). Works offline and without waiting for
/// admin panel publishing.
class DailyHoroscopeEngine {
  DailyHoroscopeEngine._();

  static const List<String> rashiList = <String>[
    'Mesha',
    'Vrishabha',
    'Mithuna',
    'Karka',
    'Simha',
    'Kanya',
    'Tula',
    'Vrishchika',
    'Dhanu',
    'Makara',
    'Kumbha',
    'Meena',
  ];

  static const List<String> _months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const Map<int, String> _weekdayLord = <int, String>{
    DateTime.monday: 'Moon',
    DateTime.tuesday: 'Mars',
    DateTime.wednesday: 'Mercury',
    DateTime.thursday: 'Jupiter',
    DateTime.friday: 'Venus',
    DateTime.saturday: 'Saturn',
    DateTime.sunday: 'Sun',
  };

  static const Map<int, String> _weekdayColour = <int, String>{
    DateTime.monday: 'Pearl White',
    DateTime.tuesday: 'Coral Red',
    DateTime.wednesday: 'Emerald Green',
    DateTime.thursday: 'Saffron Gold',
    DateTime.friday: 'Ivory Cream',
    DateTime.saturday: 'Deep Indigo',
    DateTime.sunday: 'Warm Amber',
  };

  static String formatDate(DateTime d) {
    final String day = d.day.toString().padLeft(2, '0');
    return '$day ${_months[d.month - 1]} ${d.year}';
  }

  /// Normalizes a Rashi name (case-insensitive) to one of the 12 canonical
  /// Sanskrit names, or returns null if unknown.
  static String? normalizeRashi(String? raw) {
    if (raw == null) return null;
    final String clean = raw.trim().toLowerCase();
    for (final String r in rashiList) {
      if (r.toLowerCase() == clean) return r;
    }
    return null;
  }

  /// Computes today's transit chart once for [asOf].
  static KundliResult todayTransit([DateTime? asOf]) {
    final DateTime d = asOf ?? DateTime.now();
    return KundliCalculator.calculate(
      birthLocal: DateTime(d.year, d.month, d.day, 6, 0),
      placeText: 'New Delhi, India',
      timeKnown: true,
    );
  }

  /// Generates a complete daily horoscope for [rashi] on [asOf].
  static DailyHoroscopeReading forRashi({
    required String rashi,
    DateTime? asOf,
  }) {
    final DateTime now = asOf ?? DateTime.now();
    final KundliResult transit = todayTransit(now);
    final String canonicalRashi =
        normalizeRashi(rashi) ?? transit.moonRashi;

    final int rashiIdx = rashiList.indexOf(canonicalRashi);
    final int moonIdx = rashiList.indexOf(transit.moonRashi);
    final int moonHouse = ((moonIdx - rashiIdx) % 12 + 12) % 12 + 1;

    String jupiter = 'Vrishabha';
    String saturn = 'Kumbha';
    for (final PlanetDetail p in transit.planets) {
      if (p.name == 'Jupiter') jupiter = p.rashi;
      if (p.name == 'Saturn') saturn = p.rashi;
    }

    final String dayLord = _weekdayLord[now.weekday] ?? 'Sun';
    final String colour = _weekdayColour[now.weekday] ?? 'Saffron Gold';
    final int luckyNum = ((rashiIdx + moonHouse + now.day) % 9) + 1;

    final _HouseGuidance g = _guidanceForHouse(
      moonHouse,
      canonicalRashi,
      transit.moonRashi,
      dayLord,
      jupiter,
      saturn,
    );

    return DailyHoroscopeReading(
      rashi: canonicalRashi,
      date: formatDate(now),
      summary: g.summary,
      career: g.career,
      money: g.money,
      health: g.health,
      love: g.love,
      luckyNumber: '$luckyNum',
      luckyColour: colour,
      moonTransitRashi: transit.moonRashi,
      moonHouse: moonHouse,
    );
  }

  static _HouseGuidance _guidanceForHouse(
    int house,
    String rashi,
    String moonRashi,
    String dayLord,
    String jupiter,
    String saturn,
  ) {
    return switch (house) {
      1 => _HouseGuidance(
          summary:
              'Today the Moon transits your 1st house ($moonRashi) under $dayLord\'s weekday influence. Clarity, personal energy, and emotional balance favour fresh initiatives for $rashi.',
          career: 'Take lead on pending tasks; your confidence inspires peers.',
          money: 'Steady inflow; avoid impulse purchases before evening.',
          health: 'High vitality; stay hydrated and start with light pranayama.',
          love: 'Warmth and openness strengthen close bonds today.',
        ),
      2 => _HouseGuidance(
          summary:
              'Chandra Gochar in your 2nd house ($moonRashi) puts focus on family harmony, speech, and practical finances, supported by Jupiter in $jupiter.',
          career: 'Clear communication helps resolve work misunderstandings.',
          money: 'Good day to review savings and settle small dues.',
          health: 'Choose warm, sattvic meals and protect your throat.',
          love: 'Gentle words bring peace with family and partner.',
        ),
      3 => _HouseGuidance(
          summary:
              'The Moon moves through your 3rd house ($moonRashi) today. Courage, short journeys, and creative problem-solving shine for $rashi.',
          career: 'Productive day for calls, pitches, and teamwork.',
          money: 'Modest gains through networking or side efforts.',
          health: 'Brisk walking or shoulder stretches ease restlessness.',
          love: 'Reach out to siblings or a friend; a short chat lifts spirits.',
        ),
      4 => _HouseGuidance(
          summary:
              'With Moon in your 4th house ($moonRashi) and Saturn in $saturn, home peace and inner grounding matter most today for $rashi.',
          career: 'Work steadily behind the scenes; avoid office politics.',
          money: 'Household or property planning goes smoothly.',
          health: 'Rest well and keep evening screen time low.',
          love: 'Quality time at home nurtures emotional security.',
        ),
      5 => _HouseGuidance(
          summary:
              'A bright 5th-house Moon transit ($moonRashi) boosts intellect, intuition, and joy under $dayLord\'s influence.',
          career: 'Creative ideas and mentoring bring recognition.',
          money: 'Thoughtful planning beats speculative risks today.',
          health: 'Mental clarity is strong; light outdoor sunlight helps.',
          love: 'Playful affection and heartfelt appreciation flow easily.',
        ),
      6 => _HouseGuidance(
          summary:
              'Moon transits your 6th house ($moonRashi) today. Discipline and patience help $rashi overcome delays and finish tough chores.',
          career: 'Organize priorities; detail work earns respect.',
          money: 'Keep budgets tight and double-check invoices.',
          health: 'Stick to regular meal times and gentle digestion care.',
          love: 'Listen patiently rather than reacting to minor stress.',
        ),
      7 => _HouseGuidance(
          summary:
              'Chandra Gochar in your 7th house ($moonRashi) highlights partnerships, agreements, and mutual understanding for $rashi.',
          career: 'Collaborations and client meetings go in your favour.',
          money: 'Joint ventures or shared expenses look balanced.',
          health: 'Maintain posture and stay hydrated through the afternoon.',
          love: 'Harmony and thoughtful gestures deepen your connection.',
        ),
      8 => _HouseGuidance(
          summary:
              'Moon passes through your 8th house ($moonRashi) today. Go slow, reflect inwardly, and lean on Jupiter in $jupiter for steady wisdom.',
          career: 'Research and quiet preparation work better than rushing.',
          money: 'Hold off on major commitments; review terms carefully.',
          health: 'Prioritize calm breathing and adequate sleep.',
          love: 'Honest, calm reassurance clears unspoken worries.',
        ),
      9 => _HouseGuidance(
          summary:
              'An auspicious 9th-house Moon transit ($moonRashi) opens fortune, dharma, and learning under $dayLord\'s blessing for $rashi.',
          career: 'Guidance from seniors or mentors unlocks progress.',
          money: 'Long-term investments and ethical efforts stay favoured.',
          health: 'Morning meditation brings uplifting energy.',
          love: 'Shared values and spiritual warmth bring closeness.',
        ),
      10 => _HouseGuidance(
          summary:
              'With the Moon in your 10th house ($moonRashi) and Saturn in $saturn, career visibility and purposeful action peak today for $rashi.',
          career: 'Strong day for leadership, reviews, and visible milestones.',
          money: 'Hard work lays groundwork for upcoming rewards.',
          health: 'Balance ambition with short breaks to avoid fatigue.',
          love: 'Keep time aside for loved ones despite a busy schedule.',
        ),
      11 => _HouseGuidance(
          summary:
              'Chandra Gochar in your 11th house ($moonRashi) favours gains, friendships, and fulfilling goals for $rashi today.',
          career: 'Support from colleagues and networks accelerates tasks.',
          money: 'Positive signs for pending returns and steady income.',
          health: 'Social warmth boosts mood and overall energy.',
          love: 'Friendly ease and shared plans brighten the evening.',
        ),
      _ => _HouseGuidance(
          summary:
              'Moon transits your 12th house ($moonRashi) today. Rest, spiritual reflection, and letting go of clutter restore $rashi.',
          career: 'Wrap up loose ends quietly rather than starting new battles.',
          money: 'Watch discretionary spending; charitable giving brings peace.',
          health: 'Early rest and quiet reflection recharge your mind.',
          love: 'Compassion and quiet presence speak louder than words.',
        ),
    };
  }
}

class _HouseGuidance {
  const _HouseGuidance({
    required this.summary,
    required this.career,
    required this.money,
    required this.health,
    required this.love,
  });

  final String summary;
  final String career;
  final String money;
  final String health;
  final String love;
}
