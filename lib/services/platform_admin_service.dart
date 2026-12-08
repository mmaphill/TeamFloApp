import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../utils/log.dart';

/// A platform admin has a document at platformAdmins/{their uid}, created
/// by hand in the Firebase console. The Firestore rule only lets you check
/// your OWN entry.
///
/// This only decides whether the app SHOWS the gym setup screen. The real
/// protection is on the server: the createGym Cloud Function
class PlatformAdminService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// true if the signed-in user is a platform admin, false otherwise.
  ///
  /// Never throws: if anything goes wrong (offline, not signed in, rules),
  /// the answer is false. "Not an admin" is the safe default.
  Future<bool> isPlatformAdmin() async {
    final User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return false;
    final String uid = currentUser.uid;
    try {
      final docSnapshot =
          await _firestore.collection('platformAdmins').doc(uid).get();
      return docSnapshot.exists;
    } catch (e) {
      log('Could not check platform admin: $e');
      return false;
    }
  }
}
