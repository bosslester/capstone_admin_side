import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  static final _auth = FirebaseAuth.instance;
  static final _db = FirebaseFirestore.instance;

  static Stream<User?> authState() => _auth.authStateChanges();

  static User? get currentUser => _auth.currentUser;

  static Future<void> signOut() => _auth.signOut();

  static Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.signInWithEmailAndPassword(email: email, password: password);
    await _ensureUserDoc(cred.user!);
    return cred;
  }

  static Future<UserCredential> registerWithEmail({
    required String email,
    required String password,
    required String role, // 'homeowner' | 'skilled'
    String? displayName,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(email: email, password: password);
    if (displayName != null && displayName.trim().isNotEmpty) {
      await cred.user!.updateDisplayName(displayName.trim());
    }
    await _ensureUserDoc(cred.user!, roleHint: role);
    return cred;
  }

  // Ensure /user/{uid} exists & has role
  static Future<void> _ensureUserDoc(User user, {String? roleHint}) async {
    final ref = _db.collection('user').doc(user.uid);
    final snap = await ref.get();
    if (!snap.exists) {
      await ref.set({
        'uid': user.uid,
        'email': user.email,
        'displayName': user.displayName ?? '',
        // default role from hint, else 'homeowner'
        'role': (roleHint == 'skilled' || roleHint == 'admin') ? roleHint : 'homeowner',
        'createdAt': FieldValue.serverTimestamp(),
        'photoUrl': user.photoURL ?? '',
      }, SetOptions(merge: true));
    } else if (roleHint != null && snap.data()?['role'] == null) {
      await ref.set({'role': roleHint}, SetOptions(merge: true));
    }
  }

  static Future<String?> fetchMyRole() async {
    final u = currentUser;
    if (u == null) return null;
    final doc = await _db.collection('user').doc(u.uid).get();
    return doc.data()?['role'] as String?;
  }
}
