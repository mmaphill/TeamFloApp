import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:team_flo_app/models/gym_model.dart';

void main() {
  group('GymModel branding', () {
    test('a branded gym uses its own color', () {
      final gym = GymModel.fromMap('test', {
        'plan': GymPlans.branded,
        'primaryColor': '#1E88E5',
      });
      expect(gym.primaryColorValue, const Color(0xFF1E88E5));
    });

    test('a community gym hides its own color', () {
      final gym = GymModel.fromMap('test', {
        'plan': GymPlans.community,
        'primaryColor': '#1E88E5',
      });
      expect(gym.primaryColorValue, isNull);
    });

    test('a branded gym shows its own logo', () {
      final gym = GymModel.fromMap('test', {
        'plan': GymPlans.branded,
        'logoUrl': 'https://example.com/logo.png',
      });
      expect(gym.brandLogoUrl, 'https://example.com/logo.png');
    });

    test('an academy gym with a logo should be null', () {
      final gym = GymModel.fromMap('test', {
        'plan': GymPlans.academy,
        'logoUrl': 'NoLogo.png',
      });
      expect(gym.brandLogoUrl, isNull);
    });
  });
}
