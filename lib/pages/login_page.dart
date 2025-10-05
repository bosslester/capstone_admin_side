import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'signup_page.dart'; // 👈 import signup page

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  String? _error;
  bool _busy = false;

  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Card(
            margin: const EdgeInsets.symmetric(horizontal: 24),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 8),
                  Text('Log in', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _email,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(
                            _obscure ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    onSubmitted: (_) => _busy ? null : _onLogin(),
                  ),
                  const SizedBox(height: 12),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(_error!, style: TextStyle(color: cs.error)),
                    ),
                  FilledButton(
                    onPressed: _busy ? null : _onLogin,
                    child: _busy
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Log in'),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: _busy ? null : _onForgotPassword,
                      child: const Text('Forgot Password?'),
                    ),
                  ),
                  const Divider(height: 32),
                  TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SignUpPage()),
                      );
                    },
                    child: const Text("Don't have an account? Sign up"),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // 🔹 LOGIN
  Future<void> _onLogin() async {
    setState(() {
      _error = null;
      _busy = true;
    });

    try {
      final email = _email.text.trim();
      final pass = _password.text;

      if (email.isEmpty || pass.isEmpty) {
        _setError('Please enter email and password.');
        return;
      }

      final cred =
          await _auth.signInWithEmailAndPassword(email: email, password: pass);
      final uid = cred.user?.uid;
      if (uid == null) {
        _setError('Authentication failed. Try again.');
        return;
      }

      // Check role in Firestore
      final snap = await _db.collection('user').doc(uid).get();
      final role = (snap.data()?['role'] ?? '').toString().toLowerCase();
      if (role != 'admin') {
        await _auth.signOut();
        _setError('This console is for admins only.');
        return;
      }

      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed('/home');
    } on FirebaseAuthException catch (e) {
      _setError(_authError(e));
    } catch (e) {
      _setError('Unexpected error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // 🔹 RESET PASSWORD
  Future<void> _onForgotPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      _setError('Enter your email to reset your password.');
      return;
    }
    setState(() => _busy = true);
    try {
      await _auth.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password reset email sent.')),
      );
    } on FirebaseAuthException catch (e) {
      _setError(_authError(e));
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

  String _authError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Invalid email address.';
      case 'user-disabled':
        return 'This account is disabled.';
      case 'user-not-found':
        return 'No user found with this email.';
      case 'wrong-password':
        return 'Incorrect password.';
      case 'network-request-failed':
        return 'Network error. Please try again.';
      default:
        return e.message ?? e.code;
    }
  }
}
