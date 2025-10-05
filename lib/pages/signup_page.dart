import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _user = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  final _phone = TextEditingController();

  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _user.dispose();
    _email.dispose();
    _pass.dispose();
    _confirm.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Card(
            margin: const EdgeInsets.symmetric(horizontal: 24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    Text(
                      'Sign Up',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _field('First Name', _first),
                        _field('Last Name', _last),
                        _field('Username', _user),
                        _field('Email Address', _email, icon: Icons.email_outlined),
                        _field('Password', _pass, obscure: true, icon: Icons.lock_outline),
                        _field('Confirm Password', _confirm, obscure: true, icon: Icons.lock_reset),
                        _field('Phone Number', _phone, icon: Icons.phone_outlined),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_error != null)
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _busy ? null : _onCreateAccount,
                      child: _busy
                          ? const SizedBox(
                              height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Create Account'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _busy ? null : () => Navigator.of(context).pop(),
                      child: const Text('Back to Login'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(String label, TextEditingController c, {bool obscure = false, IconData? icon}) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 230, maxWidth: 520),
      child: TextField(
        controller: c,
        obscureText: obscure,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: icon != null ? Icon(icon) : null,
        ),
      ),
    );
  }

  Future<void> _onCreateAccount() async {
    setState(() {
      _error = null;
    });

    final first = _first.text.trim();
    final last = _last.text.trim();
    final username = _user.text.trim();
    final email = _email.text.trim();
    final pass = _pass.text;
    final confirm = _confirm.text;
    var phone = _phone.text.trim();

    if (first.isEmpty || last.isEmpty || username.isEmpty || email.isEmpty || phone.isEmpty) {
      return _setError('Please fill in all required fields.');
    }
    if (pass.length < 6) {
      return _setError('Password must be at least 6 characters.');
    }
    if (pass != confirm) {
      return _setError('Passwords do not match.');
    }

    phone = _normalizePhone(phone);

    final emailOk = RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(email);
    if (!emailOk) {
      return _setError('Please enter a valid email address.');
    }

    setState(() => _busy = true);
    try {
      // Ensure username uniqueness
      final existing = await _db
          .collection('user') // ✅ match Firestore rules
          .where('username', isEqualTo: username)
          .limit(1)
          .get();
      if (existing.docs.isNotEmpty) {
        return _setError('That username is already taken. Please choose another.');
      }

      // Create auth account
      final cred = await _auth.createUserWithEmailAndPassword(email: email, password: pass);

      // Force refresh auth state so request.auth != null in Firestore rules
      await cred.user!.reload();
      final uid = _auth.currentUser!.uid;

      // Set displayName (optional)
      await cred.user!.updateDisplayName('$first $last');

      // ✅ Write profile (no merge!)
      await _db.collection('user').doc(uid).set({
        'uid': uid,
        'firstName': first,
        'lastName': last,
        'username': username,
        'email': email,
        'phone': phone,
        'role': 'admin', // 👈 all new accounts are admin
        'approved': true,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      await showDialog(
        context: context,
        builder: (_) => const AlertDialog(
          title: Text('Account Created'),
          content: Text(
            'Your account was created successfully. You can now sign in.',
          ),
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(); // back to Login
    } on FirebaseAuthException catch (e) {
      _setError(_authErrorMessage(e));
    } catch (e) {
      _setError('Unexpected error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _setError(String msg) {
    setState(() {
      _error = msg;
      _busy = false;
    });
  }

  String _normalizePhone(String raw) {
    var p = raw.replaceAll(RegExp(r'\s+'), '');
    if (RegExp(r'^09\d{9}$').hasMatch(p)) {
      p = '+63${p.substring(1)}';
    }
    return p;
  }

  String _authErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'That email is already in use.';
      case 'invalid-email':
        return 'The email address is invalid.';
      case 'weak-password':
        return 'Please use a stronger password.';
      case 'operation-not-allowed':
        return 'Email/password sign-in is not enabled for this project.';
      case 'network-request-failed':
        return 'Network error. Please check your connection and try again.';
      default:
        return 'Auth error: ${e.message ?? e.code}';
    }
  }
}
