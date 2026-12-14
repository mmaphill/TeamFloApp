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
  final Color primaryLight;

  const AppBrand({
    required this.appName,
    required this.logoAsset,
    required this.primary,
    /// A softer shade of [primary] for small accents on dark backgrounds.
    required this.primaryLight,
  });

  /// Team Flo BJJ: the branded example
  static const AppBrand teamFlo = AppBrand(
    appName: 'Team Flo BJJ',
    logoAsset: 'lib/assets/images/TeamFlo.png',
    primary: Color(0xFFEA2327),
    primaryLight: Color(0xFFFFB2B3),
  );

  /// Matside: the generic app. Placeholder logo and colors for now
  static const AppBrand matside = AppBrand(
    appName: 'Matside BJJ',
    logoAsset: 'lib/assets/images/Matside.png',
    primary: Color(0xFF06279C),
    primaryLight: Color(0xFF8699DB),
  );

  /// The brand this build uses. Set at startup (Milestone 3).
  static AppBrand current = AppBrand.teamFlo;
}