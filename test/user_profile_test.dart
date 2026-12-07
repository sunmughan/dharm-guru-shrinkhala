import 'package:dharm_guru_shrinkhala/services/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppUserProfile.fromMap', () {
    test('placeOfBirth counts as the birth place', () {
      final AppUserProfile profile = AppUserProfile.fromMap(<String, dynamic>{
        'name': 'Test User',
        'dateOfBirth': '2000-01-15',
        'placeOfBirth': 'Durg, Chhattisgarh, India',
      });
      expect(profile.isComplete, isTrue);
      expect(profile.birthCity, 'Durg, Chhattisgarh, India');
    });

    test('birthCity wins over placeOfBirth', () {
      final AppUserProfile profile = AppUserProfile.fromMap(<String, dynamic>{
        'name': 'Test User',
        'dateOfBirth': '2000-01-15',
        'birthCity': 'Raipur',
        'placeOfBirth': 'Durg, Chhattisgarh, India',
      });
      expect(profile.isComplete, isTrue);
      expect(profile.birthCity, 'Raipur');
    });

    test('no birth place at all stays incomplete', () {
      final AppUserProfile profile = AppUserProfile.fromMap(<String, dynamic>{
        'name': 'Test User',
        'dateOfBirth': '2000-01-15',
      });
      expect(profile.isComplete, isFalse);
    });
  });
}
