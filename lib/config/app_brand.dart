import 'package:flutter/material.dart';

/// The app this build is: its name, default logo and default colors.
///
/// Two layers of branding:
///   1. A gym's own logo and color (from Firestore, branded gyms only)
///   2. This app brand, used whenever the gym hasn't set its own
///
/// Milestone 3 (flavors) will set [current] differently for each app.
class AppBrand {
  final String appName;
  final String logoAsset;
  final Color primary;

  /// A softer shade of [primary] for small accents on dark backgrounds.
  final Color primaryLight;

  /// A branded app (Team Flo BJJ) belongs to one gym; Matside (null) serves all others
  final String? gymId;

  const AppBrand({
    required this.appName,
    required this.logoAsset,
    required this.primary,
    required this.primaryLight,
    this.gymId,
  });

  /// Team Flo BJJ: the branded example
  static const AppBrand teamFlo = AppBrand(
    appName: 'Team Flo BJJ',
    logoAsset: 'lib/assets/images/TeamFlo.png',
    primary: Color(0xFFEA2327),
    primaryLight: Color(0xFFFFB2B3),
    gymId: 'teamflo',
  );

  /// Matside: the generic app. Placeholder logo and colors for now
  static const AppBrand matside = AppBrand(
    appName: 'Matside BJJ',
    logoAsset: 'lib/assets/images/Matside.png',
    primary: Color(0xFF06279C),
    primaryLight: Color(0xFF8699DB),
  );

  /// True if this app may show [userGymId]. an app with no gymId allows every gym.
  bool allowsGym(String? userGymId) => gymId == null || gymId == userGymId;

  /// The brand this build uses. Set at startup (Milestone 3).
  static AppBrand current = AppBrand.teamFlo;
}
