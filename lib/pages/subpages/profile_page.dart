import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../app_state.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, required this.onEdit});
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final a = appState.admin; // fallback values for labels
    final auth = FirebaseAuth.instance;
    final db = FirebaseFirestore.instance;

    final user = auth.currentUser;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CircleAvatar(
                      radius: 36,
                      child: Icon(Icons.person, size: 36),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: DefaultTextStyle(
                        style: Theme.of(context).textTheme.bodyMedium!,
                        child: user == null
                            ? const _AnonProfile()
                            : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                                stream: db.collection('user').doc(user.uid).snapshots(),
                                builder: (context, snap) {
                                  if (snap.connectionState == ConnectionState.waiting &&
                                      !snap.hasData) {
                                    return const Padding(
                                      padding: EdgeInsets.symmetric(vertical: 8),
                                      child: SizedBox(
                                        height: 24,
                                        width: 24,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      ),
                                    );
                                  }

                                  final data = snap.data?.data() ?? {};
                                  // Pull values with safe fallbacks to your local AdminProfile
                                  final firstName = (data['firstName'] ?? a.firstName).toString();
                                  final lastName  = (data['lastName']  ?? a.lastName ).toString();
                                  final email     = (data['email']     ?? a.email    ).toString();
                                  final username  = (data['username']  ?? a.username ).toString();
                                  final phone     = (data['phone']     ?? a.phone    ).toString();
                                  final address   = (data['address']   ?? a.address  ).toString();
                                  final role      = (data['role']      ?? 'admin').toString();
                                  final approved  = (data['approved']  ?? true) == true;

                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Admin',
                                        style: Theme.of(context).textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: 8),
                                      Text('First Name: $firstName'),
                                      Text('Last Name: $lastName'),
                                      Text('Email Address: $email'),
                                      Text('Username: $username'),
                                      Text('Phone Number: $phone'),
                                      Text('Address: $address'),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Chip(
                                            label: Text(role.isEmpty ? 'admin' : role),
                                          ),
                                          const SizedBox(width: 8),
                                          Chip(
                                            avatar: Icon(
                                              approved ? Icons.verified : Icons.hourglass_bottom,
                                              size: 16,
                                            ),
                                            label: Text(approved ? 'Approved' : 'Pending'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  );
                                },
                              ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    FilledButton(
                      onPressed: onEdit,
                      child: const Text('Edit Profile'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnonProfile extends StatelessWidget {
  const _AnonProfile();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        Text('Admin'),
        SizedBox(height: 8),
        Text('First Name: —'),
        Text('Last Name: —'),
        Text('Email Address: —'),
        Text('Username: —'),
        Text('Phone Number: —'),
        Text('Address: —'),
      ],
    );
  }
}
