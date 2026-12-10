import 'package:flutter_test/flutter_test.dart';
import 'package:serenessa_first_version/data/user_profile.dart';

void main() {
  group('UserProfile.fromFirestore', () {
    test('reads name, contacts and safe zones from a user document', () {
      final profile = UserProfile.fromFirestore({
        'name': 'Ayesha',
        'email': 'ayesha@example.com',
        'phone': '+923001234567',
        'emergencyContacts': ['+923001111111', '+923002222222'],
        'safeZones': ['Home', 'University'],
      });

      expect(profile.name, 'Ayesha');
      expect(profile.email, 'ayesha@example.com');
      expect(profile.phone, '+923001234567');
      expect(profile.emergencyContacts, ['+923001111111', '+923002222222']);
      expect(profile.safeZones, ['Home', 'University']);
      expect(profile.addressDisplay, 'Home');
    });

    test('uses empty lists when contacts and safe zones are missing', () {
      final profile = UserProfile.fromFirestore({'name': 'Ayesha'});

      expect(profile.emergencyContacts, isEmpty);
      expect(profile.safeZones, isEmpty);
      expect(profile.addressDisplay, 'Not Available');
    });
  });
}
