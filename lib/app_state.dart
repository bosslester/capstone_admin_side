import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

enum Role { worker, homeowner }

String roleLabel(Role r) => r == Role.worker ? 'Worker' : 'Homeowner';

Role _roleFromStr(String? s) {
  switch ((s ?? '').toLowerCase()) {
    case 'worker':
    case 'skilled':
      return Role.worker;
    case 'homeowner':
    default:
      return Role.homeowner;
  }
}

String _roleToStr(Role r) => r == Role.worker ? 'worker' : 'homeowner';

class Person {
  // 🔹 Keep your shape; add optional id for Firestore doc id (uid)
  String? id;
  String firstName;
  String lastName;
  String username;
  String email;
  String phone;
  Role role;
  bool approved;

  Person({
    this.id,
    required this.firstName,
    required this.lastName,
    required this.username,
    required this.email,
    required this.phone,
    required this.role,
    this.approved = false,
  });

  String get fullName => '$firstName $lastName';

  factory Person.fromMap(Map<String, dynamic> m, {String? id}) {
    return Person(
      id: id,
      firstName: (m['firstName'] ?? '').toString(),
      lastName: (m['lastName'] ?? '').toString(),
      username: (m['username'] ?? '').toString(),
      email: (m['email'] ?? '').toString(),
      phone: (m['phone'] ?? '').toString(),
      role: _roleFromStr(m['role']?.toString()),
      approved: (m['approved'] ?? false) == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'firstName': firstName,
      'lastName': lastName,
      'username': username,
      'email': email,
      'phone': phone,
      'role': _roleToStr(role),
      'approved': approved,
    };
  }
}

class ReportItem {
  final String title;
  final String details;
  final DateTime createdAt;

  ReportItem(this.title, this.details, this.createdAt);

  factory ReportItem.fromMap(Map<String, dynamic> m) => ReportItem(
        (m['title'] ?? '').toString(),
        (m['details'] ?? '').toString(),
        ((m['createdAt'] as Timestamp?)?.toDate()) ?? DateTime.now(),
      );

  Map<String, dynamic> toMap() => {
        'title': title,
        'details': details,
        'createdAt': Timestamp.fromDate(createdAt),
      };
}

class AdminProfile {
  String firstName = 'Loren';
  String lastName = 'Ipsum';
  String username = 'admin';
  String email = 'admin@fixit.com';
  String address = 'LoremIpsum city';
  String phone = '09123456789';
}

class AppState extends ChangeNotifier {
  AppState() {
    _bindAuth();
    _bindCollections();
  }

  final AdminProfile admin = AdminProfile();

  // 🔒 Firebase handles session; keep this for your UI checks
  bool get isLoggedIn => FirebaseAuth.instance.currentUser != null;

  // In case your main shows a splash until listeners are ready
  bool _ready = false;
  bool get isReady => _ready;

  // Data stores kept compatible with your UI
  final List<Person> _workers = [];
  final List<Person> _homeowners = [];
  final List<Person> _pending = [];
  final List<ReportItem> _reports = [];

  List<Person> get workers => List.unmodifiable(_workers);
  List<Person> get homeowners => List.unmodifiable(_homeowners);
  List<Person> get pending => List.unmodifiable(_pending);
  List<ReportItem> get reports => List.unmodifiable(_reports);

  int get totalWorkers => _workers.length;
  int get totalHomeowners => _homeowners.length;

  // Subscriptions
  StreamSubscription<User?>? _authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _workersSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _homeownersSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _pendingSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _reportsSub;

  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  void _bindAuth() {
    _authSub = _auth.authStateChanges().listen((_) {
      // When auth changes, we’re already listening to collections globally.
      // Just notify and mark ready on first event.
      _ready = true;
      notifyListeners();
    });
  }

  void _bindCollections() {
    // Workers (approved == true, role == worker|skilled)
    _workersSub = _db
        .collection('user')
        .where('approved', isEqualTo: true)
        .where('role', whereIn: ['worker', 'skilled'])
        .snapshots()
        .listen((snap) {
      _workers
        ..clear()
        ..addAll(snap.docs.map((d) => Person.fromMap(d.data(), id: d.id)));
      notifyListeners();
    });

    // Homeowners (approved == true, role == homeowner)
    _homeownersSub = _db
        .collection('user')
        .where('approved', isEqualTo: true)
        .where('role', isEqualTo: 'homeowner')
        .snapshots()
        .listen((snap) {
          _homeowners
            ..clear()
            ..addAll(snap.docs.map((d) => Person.fromMap(d.data(), id: d.id)));
          notifyListeners();
        });

    // Pending (approved == false)
    _pendingSub = _db
        .collection('user')
        .where('approved', isEqualTo: false)
        .snapshots()
        .listen((snap) {
          _pending
            ..clear()
            ..addAll(snap.docs.map((d) => Person.fromMap(d.data(), id: d.id)));
          notifyListeners();
        });

    // Optional: reports list for admin dashboard
    _reportsSub = _db
        .collection('reports')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .listen((snap) {
          _reports
            ..clear()
            ..addAll(snap.docs.map((d) => ReportItem.fromMap(d.data())));
          notifyListeners();
        });
  }

  // ---------- AUTH ----------
  Future<bool> login(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> logout() async {
    await _auth.signOut();
    notifyListeners();
  }

  // ---------- ADMIN ACTIONS ----------
  // Approve: flip approved=true, and create/update a public mirror doc
  Future<void> approve(Person p) async {
    if (p.id == null) return;
    final uid = p.id!;
    await _db.collection('user').doc(uid).set({'approved': true}, SetOptions(merge: true));

    // Create/update public mirror depending on role
    final pub = (p.role == Role.worker) ? 'sw_public' : 'ho_public';
    await _db.collection(pub).doc(uid).set({
      'uid': uid,
      'name': '${p.firstName} ${p.lastName}'.trim(),
      'username': p.username,
      'email': p.email,
      'phone': p.phone,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    // Local list will auto-update via snapshot listener
  }

  // Reject: just delete the user doc (or mark a flag if you prefer)
  Future<void> reject(Person p) async {
    if (p.id == null) return;
    await _db.collection('user').doc(p.id).delete();
    // Mirrors (if any) cleaned up defensively
    await _db.collection('sw_public').doc(p.id).delete().catchError((_) {});
    await _db.collection('ho_public').doc(p.id).delete().catchError((_) {});
  }

  // Delete: remove worker user + mirror
  Future<void> deleteWorker(Person p) async {
    if (p.id == null) return;
    await _db.collection('user').doc(p.id).delete();
    await _db.collection('sw_public').doc(p.id).delete().catchError((_) {});
  }

  // Delete: remove homeowner user + mirror
  Future<void> deleteHomeowner(Person p) async {
    if (p.id == null) return;
    await _db.collection('user').doc(p.id).delete();
    await _db.collection('ho_public').doc(p.id).delete().catchError((_) {});
  }

  // Update admin profile (local only unless you want to persist it)
  void updateAdmin({
    required String first,
    required String last,
    required String user,
    required String addr,
    required String mail,
    required String phone,
  }) {
    admin.firstName = first;
    admin.lastName = last;
    admin.username = user;
    admin.address = addr;
    admin.email = mail;
    admin.phone = phone;
    notifyListeners();
  }

  // ---------- CLEANUP ----------
  @override
  void dispose() {
    _authSub?.cancel();
    _workersSub?.cancel();
    _homeownersSub?.cancel();
    _pendingSub?.cancel();
    _reportsSub?.cancel();
    super.dispose();
  }

  void start() {}
}

// Keep your singleton as before
final appState = AppState();

