import 'package:dharm_guru_shrinkhala/services/astro.dart';
import 'package:dharm_guru_shrinkhala/services/other_systems.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime sampleLocal = DateTime(1998, 3, 14, 6, 25);
  final DateTime sampleUtc =
      DateTime.utc(1998, 3, 14, 6, 25).subtract(const Duration(hours: 5, minutes: 30));

  group('evaluateOtherSystems', () {
    test('four systems are all implemented and available', () {
      final List<SystemEvaluation> systems = evaluateOtherSystems();
      expect(
        systems.map((SystemEvaluation s) => s.name).toList(),
        <String>['Jaimini', 'KP', 'Lal Kitab', 'Western'],
      );
      for (final SystemEvaluation system in systems) {
        expect(system.status, 'Available');
        expect(system.needs, isNotEmpty);
        expect(system.available, isNotEmpty);
        expect(system.verdict, isNotEmpty);
      }
    });
  });

  group('westernSigns and WesternSystem', () {
    test('the sample birth has a tropical Pisces Sun and Libra Moon', () {
      final Map<String, String> signs = westernSigns(sampleUtc, kDefaultPlace);
      expect(signs['Sun'], 'Pisces');
      expect(signs['Moon'], 'Libra');
      expect(signs['Ascendant'], isNotEmpty);
      for (final String sign in signs.values) {
        expect(kWesternSigns.contains(sign), isTrue);
      }
    });

    test('WesternSystem computes 12 Placidus cusps, MC and aspects', () {
      final WesternReading reading =
          WesternSystem.analyze(utc: sampleUtc, place: kDefaultPlace);
      expect(reading.cuspSigns.length, 12);
      expect(reading.signs['Midheaven'], isNotEmpty);
      expect(reading.aspects, isNotEmpty);
    });
  });

  group('JaiminiSystem', () {
    test('computes 7 Chara Karakas and 12 Chara Dasha spans', () {
      final KundliResult kundli = KundliCalculator.calculate(
        birthLocal: sampleLocal,
        placeText: 'Jaipur',
      );
      final JaiminiReading reading =
          JaiminiSystem.analyze(kundli: kundli, birthLocal: sampleLocal);
      expect(reading.karakas.length, 7);
      expect(reading.karakas.first.karaka, startsWith('Atmakaraka'));
      expect(reading.dashas.length, 12);
      for (final CharaDashaSpan s in reading.dashas) {
        expect(s.years, inInclusiveRange(1, 12));
      }
    });
  });

  group('KpSystem', () {
    test('computes 12 Placidus cusps, sub-lords and significators', () {
      final KpReading reading =
          KpSystem.analyze(utc: sampleUtc, place: kDefaultPlace);
      expect(reading.cusps.length, 12);
      expect(reading.planets.length, 9);
      expect(reading.significators.length, 12);
      expect(reading.cusps.first.subLord, isNotEmpty);
      expect(reading.significators[7], isNotEmpty);
    });
  });

  group('LalKitabSystem', () {
    test('computes Pakka Ghar and planet house status', () {
      final KundliResult kundli = KundliCalculator.calculate(
        birthLocal: sampleLocal,
        placeText: 'Jaipur',
      );
      final LalKitabReading reading =
          LalKitabSystem.analyze(kundli: kundli, age: 28);
      expect(reading.planets.length, 9);
      expect(reading.varshphalYear, 28);
    });
  });
}
