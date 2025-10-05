import 'dart:io' show File;
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../../app_state.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key, required this.onSaved});
  final VoidCallback onSaved;

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  // Seed with local admin; we’ll overwrite from Firestore in initState()
  late final _first = TextEditingController(text: appState.admin.firstName);
  late final _last = TextEditingController(text: appState.admin.lastName);
  late final _user = TextEditingController(text: appState.admin.username);
  late final _email = TextEditingController(text: appState.admin.email);
  late final _phone = TextEditingController(text: appState.admin.phone);
  late final _addr = TextEditingController(text: appState.admin.address);

  final _newPass = TextEditingController();
  final _confirm = TextEditingController();

  XFile? _picked; // holds the selected image
  ImageProvider? _preview; // for CircleAvatar preview

  bool _busy = false;
  String? _error;

  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;
  final _st = FirebaseStorage.instance;

  @override
  void initState() {
    super.initState();
    _hydrateFromFirestore();
  }

  Future<void> _hydrateFromFirestore() async {
    final u = _auth.currentUser;
    if (u == null) return;
    try {
      final snap = await _db.collection('user').doc(u.uid).get();
      final d = snap.data();
      if (d != null) {
        _first.text = (d['firstName'] ?? _first.text).toString();
        _last.text = (d['lastName'] ?? _last.text).toString();
        _user.text = (d['username'] ?? _user.text).toString();
        _email.text = (d['email'] ?? _email.text).toString();
        _phone.text = (d['phone'] ?? _phone.text).toString();
        _addr.text = (d['address'] ?? _addr.text).toString();
        final photoUrl = (d['photoUrl'] ?? '').toString();
        if (photoUrl.isNotEmpty) {
          setState(() => _preview = NetworkImage(photoUrl));
        }
      }
    } catch (_) {
      // keep silent; fields already have defaults
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final x =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (x != null) {
      setState(() {
        _picked = x;
        // Show preview even before upload
        if (kIsWeb) {
          // We'll still upload on Save; preview can be shown via MemoryImage if desired.
          _preview = null; // keep the avatar child icon for web until saved
        } else {
          _preview = FileImage(File(x.path));
        }
      });
    }
  }

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _user.dispose();
    _email.dispose();
    _phone.dispose();
    _addr.dispose();
    _newPass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Edit Profile',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 40,
                        backgroundImage: _picked != null
                            ? (kIsWeb
                                ? null // on web, we keep icon until saved (optional: MemoryImage preview)
                                : FileImage(File(_picked!.path)))
                            : _preview,
                        child: (_picked == null && _preview == null)
                            ? const Icon(Icons.person, size: 40)
                            : null,
                      ),
                      const SizedBox(width: 12),
                      TextButton.icon(
                        onPressed: _busy ? null : _pickImage,
                        icon: const Icon(Icons.upload),
                        label: const Text('Upload Photo'),
                      ),
                      const Spacer(),
                      if (_busy)
                        const Padding(
                          padding: EdgeInsets.only(right: 8.0),
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _field('First Name', _first),
                      _field('Last Name', _last),
                      _field('Email Address', _email,
                          icon: Icons.email_outlined),
                      _field('Username', _user),
                      _field('Password (new)', _newPass, obscure: true),
                      _field('Confirm Password', _confirm, obscure: true),
                      _field('Phone Number', _phone,
                          icon: Icons.phone_outlined),
                      _field('Address', _addr, icon: Icons.place_outlined),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  FilledButton(
                    onPressed: _busy ? null : _onSave,
                    child: const Text('Save Changes'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(String label, TextEditingController c,
      {bool obscure = false, IconData? icon}) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 250, maxWidth: 320),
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

  Future<void> _onSave() async {
    setState(() {
      _error = null;
      _busy = true;
    });

    final first = _first.text.trim();
    final last = _last.text.trim();
    final email = _email.text.trim();
    final usern = _user.text.trim();
    final phone = _normalizePhone(_phone.text.trim());
    final addr = _addr.text.trim();

    if (first.isEmpty || last.isEmpty || email.isEmpty || usern.isEmpty) {
      return _fail('Please fill in all required fields.');
    }
    if (_newPass.text.isNotEmpty && _newPass.text != _confirm.text) {
      return _fail('Passwords do not match.');
    }

    final u = _auth.currentUser;
    if (u == null) {
      return _fail('Not signed in.');
    }

    String? photoUrl;
    try {
      // 1) (optional) Upload image if picked
      if (_picked != null) {
        final ref = _st.ref().child('profile_photos/${u.uid}.jpg');
        if (kIsWeb) {
          final bytes = await _picked!.readAsBytes();
          await ref.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
        } else {
          await ref.putFile(
            File(_picked!.path),
            SettableMetadata(contentType: 'image/jpeg'),
          );
        }
        photoUrl = await ref.getDownloadURL();
        await u.updatePhotoURL(photoUrl);
      }

      // 2) (optional) Update auth email (with transparent reauth + retry)
      if (email.isNotEmpty && email != (u.email ?? '')) {
        final ok = await _tryUpdateEmailWithReauth(u, email);
        if (!ok) {
          // Don't abort the whole save, just show an error line
          _error ??= 'Email not updated.';
        }
      }

      // 3) (optional) Update password (with transparent reauth + retry)
      if (_newPass.text.isNotEmpty) {
        final ok = await _tryUpdatePasswordWithReauth(u, _newPass.text);
        if (!ok) {
          _error ??= 'Password not updated.';
        }
      }

      // 4) Update Firestore user doc
      await _db.collection('user').doc(u.uid).set({
        'uid': u.uid,
        'firstName': first,
        'lastName': last,
        'username': usern,
        'email': email,
        'phone': phone,
        'address': addr,
        if (photoUrl != null) 'photoUrl': photoUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // 5) Update displayName for nice cross-app name
      try {
        await u.updateDisplayName('$first $last');
      } catch (_) {}

      if (!mounted) return;
      // Also update the local admin cache so your ProfilePage shows it instantly
      appState.updateAdmin(
        first: first,
        last: last,
        user: usern,
        addr: addr,
        mail: email,
        phone: phone,
      );

      // Done
      widget.onSaved();
    } catch (e) {
      _fail('Save failed: $e');
      return;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---- Reauth helpers ----

  Future<bool> _tryUpdateEmailWithReauth(User u, String newEmail) async {
    try {
      await u.verifyBeforeUpdateEmail(newEmail);
      return true;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        final pwd = await _promptPassword(context,
            title: 'Reauthenticate',
            message: 'Enter your password to continue');
        if (pwd == null || pwd.isEmpty) return false;
        final ok = await _reauthenticate(u, pwd);
        if (!ok) return false;
        try {
          await u.verifyBeforeUpdateEmail(newEmail);
          return true;
        } on FirebaseAuthException catch (e2) {
          setState(() {
            _error =
                'Email not updated: ${e2.message ?? e2.code}. Please try again.';
          });
          return false;
        }
      } else {
        setState(() {
          _error = 'Email not updated: ${e.message ?? e.code}';
        });
        return false;
      }
    } catch (_) {
      setState(() {
        _error = 'Email not updated.';
      });
      return false;
    }
  }

  Future<bool> _tryUpdatePasswordWithReauth(User u, String newPassword) async {
    try {
      await u.updatePassword(newPassword);
      return true;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        final pwd = await _promptPassword(context,
            title: 'Reauthenticate',
            message: 'Enter your current password to set a new one');
        if (pwd == null || pwd.isEmpty) return false;
        final ok = await _reauthenticate(u, pwd);
        if (!ok) return false;
        try {
          await u.updatePassword(newPassword);
          return true;
        } on FirebaseAuthException catch (e2) {
          setState(() {
            _error =
                'Password not updated: ${e2.message ?? e2.code}. Please try again.';
          });
          return false;
        }
      } else {
        setState(() {
          _error = 'Password not updated: ${e.message ?? e.code}';
        });
        return false;
      }
    } catch (_) {
      setState(() {
        _error = 'Password not updated.';
      });
      return false;
    }
  }

  Future<bool> _reauthenticate(User user, String password) async {
    try {
      final email = user.email;
      if (email == null) return false;
      final cred =
          EmailAuthProvider.credential(email: email, password: password);
      await user.reauthenticateWithCredential(cred);
      return true;
    } on FirebaseAuthException catch (e) {
      setState(() {
        _error = 'Reauthentication failed: ${e.message ?? e.code}';
      });
      return false;
    } catch (_) {
      setState(() {
        _error = 'Reauthentication failed.';
      });
      return false;
    }
  }

  Future<String?> _promptPassword(BuildContext context,
      {required String title, required String message}) async {
    final c = TextEditingController();
    String? result;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message),
              const SizedBox(height: 12),
              TextField(
                controller: c,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  prefixIcon: Icon(Icons.lock_outline),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                result = null;
                Navigator.of(ctx).pop();
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                result = c.text;
                Navigator.of(ctx).pop();
              },
              child: const Text('Continue'),
            ),
          ],
        );
      },
    );
    c.dispose();
    return result;
  }

  void _fail(String msg) {
    setState(() {
      _busy = false;
      _error = msg;
    });
  }

  String _normalizePhone(String raw) {
    var p = raw.replaceAll(RegExp(r'\s+'), '');
    // Convert 09xxxxxxxxx → +639xxxxxxxxx
    if (RegExp(r'^09\d{9}$').hasMatch(p)) {
      p = '+63${p.substring(1)}';
    }
    return p;
  }
}
