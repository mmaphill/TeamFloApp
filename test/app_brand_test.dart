import 'package:flutter_test/flutter_test.dart';
import 'package:team_flo_app/config/app_brand.dart';

void main() {
  group('AppBrand Testing', () {
    test('the Team Flo app allows Team Flo members', () {
      expect(AppBrand.teamFlo.allowsGym('teamflo'), isTrue);
    });

    test('the Team Flo app refuses other gyms', () {
      expect(AppBrand.teamFlo.allowsGym('trial-gym-1'), isFalse);
    });

    test('the Matside app allows any gym', () {
      expect(AppBrand.matside.allowsGym('trial-gym-1'), isTrue);
    });
  });
}
