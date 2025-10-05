import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _searchBox(),
          const SizedBox(height: 12),
          Expanded(
            child: Card(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('reports')
                    .orderBy('createdAt', descending: true)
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

                  final items = docs.where((d) {
                    if (q.isEmpty) return true;
                    final data = d.data();
                    final title = (data['title'] ?? '').toString().toLowerCase();
                    final details =
                        (data['details'] ?? '').toString().toLowerCase();
                    return title.contains(q) || details.contains(q);
                  }).toList();

                  if (items.isEmpty) {
                    return const Center(child: Text('No reports found'));
                  }

                  return ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, thickness: 0.5),
                    itemBuilder: (_, i) {
                      final data = items[i].data();

                      final title = (data['title'] ?? '').toString().trim();
                      final details = (data['details'] ?? '').toString().trim();

                      final ts = data['createdAt'];
                      final date = _safeToDate(ts);
                      final dateStr = date == null
                          ? ''
                          : '${date.year}-${_two(date.month)}-${_two(date.day)} '
                            '${_two(date.hour)}:${_two(date.minute)}';

                      return ListTile(
                        leading: const Icon(Icons.flag_outlined),
                        title: Text(
                          title.isEmpty ? '(No title)' : title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          details.isEmpty ? '(No details)' : details,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Text(
                          dateStr,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: Colors.grey[600]),
                        ),
                        isThreeLine: true,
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

  Widget _searchBox() {
    return TextField(
      onChanged: (value) => setState(() => _query = value),
      decoration: InputDecoration(
        hintText: 'Search reports',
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
        isDense: true,
      ),
    );
  }

  // ---- helpers ----
  String _two(int n) => n.toString().padLeft(2, '0');

  DateTime? _safeToDate(dynamic createdAt) {
    if (createdAt is Timestamp) return createdAt.toDate();
    if (createdAt is int) {
      // support epoch ms
      try {
        return DateTime.fromMillisecondsSinceEpoch(createdAt);
      } catch (_) {}
    }
    if (createdAt is String) {
      // support ISO strings
      try {
        return DateTime.tryParse(createdAt);
      } catch (_) {}
    }
    return null;
  }
}
