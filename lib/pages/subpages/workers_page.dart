import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class WorkersPage extends StatefulWidget {
  const WorkersPage({super.key});

  @override
  State<WorkersPage> createState() => _WorkersPageState();
}

class _WorkersPageState extends State<WorkersPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _search(
            hint: 'Search worker',
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Card(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('user') // ✅ singular collection
                    .where('role', whereIn: ['worker', 'skilled']) // ✅ include both
                    .where('approved', isEqualTo: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(child: Text('Error: ${snapshot.error}'));
                  }
                  final docs = snapshot.data?.docs ?? [];

                  // Map docs to lightweight view model and apply local search filter
                  final items = docs.map((d) => d.data()).where((data) {
                    final q = _query.toLowerCase();
                    final first = (data['firstName'] ?? '').toString();
                    final last = (data['lastName'] ?? '').toString();
                    final fullName = '$first $last'.trim();
                    final username = (data['username'] ?? '').toString();
                    return q.isEmpty ||
                        fullName.toLowerCase().contains(q) ||
                        username.toLowerCase().contains(q);
                  }).toList();

                  if (items.isEmpty) {
                    return const Center(child: Text('No workers found'));
                  }

                  return ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final data = items[i];
                      final first = (data['firstName'] ?? '').toString();
                      final last = (data['lastName'] ?? '').toString();
                      final username = (data['username'] ?? '').toString();
                      final email = (data['email'] ?? '').toString();
                      final fullName = ('$first $last').trim();
                      return ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.person)),
                        title: Text(fullName.isEmpty ? username : fullName),
                        subtitle: Text('$username • $email'),
                        // Monitoring only: no delete/edit actions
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

  Widget _search({
    required String hint,
    required ValueChanged<String> onChanged,
  }) {
    return TextField(
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () => setState(() => _query = ''),
              ),
      ),
    );
  }
}
