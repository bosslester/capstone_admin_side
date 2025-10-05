import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class HomeownersPage extends StatefulWidget {
  const HomeownersPage({super.key});

  @override
  State<HomeownersPage> createState() => _HomeownersPageState();
}

class _HomeownersPageState extends State<HomeownersPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // 🔍 Search Bar
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'Search homeowner',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _query = ''),
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor: Colors.grey[100],
            ),
          ),
          const SizedBox(height: 16),

          // 📋 Homeowner List
          Expanded(
            child: Card(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('user') // ✅ singular collection
                    .where('role', isEqualTo: 'homeowner')
                    .where('approved', isEqualTo: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(child: Text('Error: ${snapshot.error}'));
                  }

                  final docs = snapshot.data?.docs ?? [];
                  final q = _query.trim().toLowerCase();

                  final items = docs.map((d) => d.data()).where((data) {
                    if (q.isEmpty) return true;
                    final first = (data['firstName'] ?? '').toString();
                    final last = (data['lastName'] ?? '').toString();
                    final username = (data['username'] ?? '').toString();
                    final fullName = '$first $last'.trim();
                    return fullName.toLowerCase().contains(q) ||
                        username.toLowerCase().contains(q);
                  }).toList();

                  if (items.isEmpty) {
                    return const Center(child: Text('No homeowners found'));
                  }

                  return ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    padding: const EdgeInsets.all(12),
                    itemBuilder: (_, i) {
                      final data = items[i];
                      final first = (data['firstName'] ?? '').toString();
                      final last = (data['lastName'] ?? '').toString();
                      final username = (data['username'] ?? '').toString();
                      final email = (data['email'] ?? '').toString();
                      final fullName = ('$first $last').trim();

                      return Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 2,
                        child: ListTile(
                          leading: const CircleAvatar(
                            radius: 24,
                            child: Icon(Icons.person),
                          ),
                          title: Text(
                            fullName.isEmpty ? username : fullName,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          subtitle: Text('$username • $email'),
                          // Monitoring only: no delete/edit actions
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
}
