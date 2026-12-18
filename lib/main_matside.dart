import 'config/app_brand.dart';
import 'firebase_options_matside.dart' as matside_firebase;
import 'main.dart';

/// Matside BJJ (com.matside.bjj)
/// flutter run --flavor matside -t lib/main_matside.dart
void main() => bootstrap(
    AppBrand.matside, matside_firebase.DefaultFirebaseOptions.currentPlatform);
