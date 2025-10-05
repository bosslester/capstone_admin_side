import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/monitoring_service.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final _monitoringService = MonitoringService();
  final _auth = FirebaseAuth.instance;

  bool _isAdmin = false;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _checkAdminStatus();
  }

  Future<void> _checkAdminStatus() async {
    setState(() => _refreshing = true);
    final isAdmin = await _monitoringService.isAdmin();
    if (!mounted) return;
    setState(() {
      _isAdmin = isAdmin;
      _refreshing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;

    // No Scaffold here—Shell provides the chrome (top bar, etc.)
    return RefreshIndicator(
      onRefresh: _checkAdminStatus,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_isAdmin) _buildAdminBanner(),

            // Welcome message
            if ((user?.displayName ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: Text(
                  'Welcome, ${user!.displayName!}',
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),

            // Stats (kept same visuals)
            _buildStatCard(
              title: 'Total Users',
              icon: Icons.people,
              stream: _monitoringService.getTotalUsersCount(),
              color: Colors.blue,
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, c) {
                final wide = c.maxWidth >= 720;
                final children = [
                  Expanded(
                    child: _buildStatCard(
                      title: 'Workers',
                      icon: Icons.engineering,
                      stream: _monitoringService.getWorkersCount(),
                      color: Colors.green,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildStatCard(
                      title: 'Homeowners',
                      icon: Icons.home,
                      stream: _monitoringService.getHomeownersCount(),
                      color: Colors.orange,
                    ),
                  ),
                ];
                return wide
                    ? Row(children: children)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          children[0],
                          const SizedBox(height: 16),
                          children[2],
                        ],
                      );
              },
            ),
            const SizedBox(height: 24),

            // Last Updated
            Text(
              'Last updated: ${DateTime.now().toString().substring(0, 16)}'
              '${_refreshing ? "  • refreshing…" : ""}',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  // --- UI pieces (same look, tidied error/loading states) ---

  Widget _buildAdminBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.blue.shade100),
      ),
      child: Row(
        children: [
          Icon(Icons.admin_panel_settings, color: Colors.blue.shade700),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Admin Dashboard',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.blue.shade900,
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required String title,
    required IconData icon,
    required Stream<int> stream,
    required Color color,
  }) {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, color: color),
              const SizedBox(width: 8),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
            ]),
            const SizedBox(height: 12),
            StreamBuilder<int>(
              stream: stream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Tooltip(
                    message: 'Error: ${snapshot.error}',
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline,
                            color: Colors.red, size: 16),
                        const SizedBox(width: 4),
                        Text(
                          'Error',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(color: Colors.red),
                        ),
                      ],
                    ),
                  );
                }

                final count = snapshot.data ?? 0;
                return FittedBox(
                  child: Text(
                    count.toString().padLeft(2, '0'),
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                          color: color,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
