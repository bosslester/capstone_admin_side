import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ApprovalPage extends StatefulWidget {
  const ApprovalPage({super.key});

  @override
  State<ApprovalPage> createState() => _ApprovalPageState();
}

class _ApprovalPageState extends State<ApprovalPage> {
  String _query = '';
  final _db = FirebaseFirestore.instance;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // 🔍 Search bar
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'Search pending users',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _query = ''),
                    ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),

          // 🕒 Pending list
          Expanded(
            child: Card(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _db
                    .collection('user') // ✅ singular collection
                    .where('approved', isEqualTo: false)
                    .orderBy('createdAt', descending: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(child: Text('Error: ${snapshot.error}'));
                  }

                  final docs = snapshot.data?.docs ?? [];
                  final q = _query.trim().toLowerCase();

                  final filtered = docs.where((d) {
                    final data = d.data();
                    final first = (data['firstName'] ?? '').toString();
                    final last  = (data['lastName']  ?? '').toString();
                    final full  = '$first $last'.trim().toLowerCase();
                    final username = (data['username'] ?? '').toString().toLowerCase();
                    return q.isEmpty || full.contains(q) || username.contains(q);
                  }).toList();

                  if (filtered.isEmpty) {
                    return const Center(child: Text('No pending approvals'));
                  }

                  return ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final doc  = filtered[i];
                      final data = doc.data();
                      final uid  = doc.id;

                      final first = (data['firstName'] ?? '').toString();
                      final last  = (data['lastName']  ?? '').toString();
                      final role  = (data['role']      ?? '').toString().toLowerCase();
                      final username = (data['username'] ?? '').toString();
                      final email    = (data['email']    ?? '').toString();
                      final fullName = ('$first $last').trim();
                      final roleCap  = role.isEmpty ? 'User' : (role[0].toUpperCase() + role.substring(1));

                      return ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.person)),
                        title: Text(
                          fullName.isEmpty ? username : '$fullName • $roleCap',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        subtitle: Text('$username • $email'),
                        trailing: Wrap(
                          spacing: 8,
                          children: [
                            TextButton.icon(
                              onPressed: () => _approveUser(uid: uid, data: data),
                              icon: const Icon(Icons.check_circle, color: Colors.green),
                              label: const Text('Approve'),
                            ),
                            TextButton.icon(
                              onPressed: () => _rejectUser(uid: uid),
                              icon: const Icon(Icons.cancel, color: Colors.red),
                              label: const Text('Reject'),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- actions ---

  Future<void> _approveUser({
    required String uid,
    required Map<String, dynamic> data,
  }) async {
    try {
      // 1) mark approved
      await _db.collection('user').doc(uid).set(
        {'approved': true, 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );

      // 2) write public mirror based on role
      final role = (data['role'] ?? '').toString().toLowerCase();
      final fullName =
          '${(data['firstName'] ?? '').toString()} ${(data['lastName'] ?? '').toString()}'.trim();
      final username = (data['username'] ?? '').toString();
      final email = (data['email'] ?? '').toString();
      final phone = (data['phone'] ?? '').toString();

      final pub = (role == 'worker' || role == 'skilled') ? 'sw_public' : 'ho_public';

      await _db.collection(pub).doc(uid).set({
        'uid': uid,
        'name': fullName.isEmpty ? username : fullName,
        'username': username,
        'email': email,
        'phone': phone,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User approved.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Approve failed: $e')),
      );
    }
  }

  Future<void> _rejectUser({required String uid}) async {
    try {
      // read role to know which mirror to clean
      final snap = await _db.collection('user').doc(uid).get();
      final role = (snap.data()?['role'] ?? '').toString().toLowerCase();

      // delete user doc
      await _db.collection('user').doc(uid).delete();

      // clean mirrors defensively
      if (role == 'worker' || role == 'skilled') {
        await _db.collection('sw_public').doc(uid).delete().catchError((_) {});
      } else {
        await _db.collection('ho_public').doc(uid).delete().catchError((_) {});
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User rejected and removed.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reject failed: $e')),
      );
    }
  }
}

