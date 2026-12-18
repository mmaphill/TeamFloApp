import 'config/app_brand.dart';
import 'firebase_options.dart';
import 'main.dart';

/// Team Flo BJJ (com.teamflobjj.app)
/// flutter run --flavor teamflo -t lib/main_teamflo.dart
void main() =>
    bootstrap(AppBrand.teamFlo, DefaultFirebaseOptions.currentPlatform);
