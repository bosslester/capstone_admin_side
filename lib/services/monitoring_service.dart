import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:developer' as developer;

class MonitoringService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Collection name used in the rules we set
  static const String _usersCol = 'user';

  /// ---- Helpers ----
  Stream<int> _countStream(Query<Map<String, dynamic>> q) {
    // Real-time counts (doc length) for dashboards
    return q.snapshots().map((snap) => snap.docs.length);
  }

  Future<int?> _countOnce(Query<Map<String, dynamic>> q) async {
    // One-shot accurate count via Firestore aggregation (no real-time)
    try {
      final agg = await q.count().get();
      return agg.count;
    } catch (e) {
      developer.log('Aggregation count failed: $e');
      return 0;
    }
  }

  /// ---- Live counts (Streams) ----

  /// Total approved workers (role == 'worker' OR 'skilled')
  Stream<int> getWorkersCount() {
    final q = _firestore
        .collection(_usersCol)
        .where('approved', isEqualTo: true)
        .where('role', whereIn: ['worker', 'skilled']);
    return _countStream(q);
  }

  /// Total approved homeowners (role == 'homeowner')
  Stream<int> getHomeownersCount() {
    final q = _firestore
        .collection(_usersCol)
        .where('approved', isEqualTo: true)
        .where('role', isEqualTo: 'homeowner');
    return _countStream(q);
  }

  /// Total approved users (workers + homeowners)
  Stream<int> getTotalUsersCount() {
    final q = _firestore
        .collection(_usersCol)
        .where('approved', isEqualTo: true)
        .where('role', whereIn: ['worker', 'skilled', 'homeowner']);
    return _countStream(q);
  }

  /// ---- One-shot counts (optional) ----
  Future<int?> getWorkersCountOnce() {
    final q = _firestore
        .collection(_usersCol)
        .where('approved', isEqualTo: true)
        .where('role', whereIn: ['worker', 'skilled']);
    return _countOnce(q);
  }

  Future<int?> getHomeownersCountOnce() {
    final q = _firestore
        .collection(_usersCol)
        .where('approved', isEqualTo: true)
        .where('role', isEqualTo: 'homeowner');
    return _countOnce(q);
  }

  Future<int?> getTotalUsersCountOnce() {
    final q = _firestore
        .collection(_usersCol)
        .where('approved', isEqualTo: true)
        .where('role', whereIn: ['worker', 'skilled', 'homeowner']);
    return _countOnce(q);
  }

  /// ---- Admin check ----
  /// Returns true if current user has role == 'admin' in /user/{uid}
  Future<bool> isAdmin() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return false;

      final doc = await _firestore.collection(_usersCol).doc(user.uid).get();
      if (!doc.exists) return false;

      final data = doc.data();
      final role = (data?['role'] ?? '').toString().toLowerCase();
      return role == 'admin';
    } catch (e) {
      developer.log('Error checking admin status: $e');
      return false;
    }
  }
}
