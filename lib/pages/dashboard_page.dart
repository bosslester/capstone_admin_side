import 'package:flutter/material.dart';
import '../../services/monitoring_service.dart';

class DashboardPage extends StatelessWidget {
  DashboardPage({super.key});

  final MonitoringService _monitoringService = MonitoringService();

  @override
  Widget build(BuildContext context) {
    // No Scaffold/AppBar here—Shell already provides the top bar.
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 720;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatCard(
                title: 'Total Users',
                icon: Icons.people,
                stream: _monitoringService.getTotalUsersCount(),
                color: Colors.blue,
              ),
              const SizedBox(height: 16),
              isWide
                  ? Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            title: 'Workers',
                            icon: Icons.engineering,
                            stream: _monitoringService.getWorkersCount(),
                            color: Colors.green,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _StatCard(
                            title: 'Homeowners',
                            icon: Icons.home,
                            stream: _monitoringService.getHomeownersCount(),
                            color: Colors.orange,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _StatCard(
                          title: 'Workers',
                          icon: Icons.engineering,
                          stream: _monitoringService.getWorkersCount(),
                          color: Colors.green,
                        ),
                        const SizedBox(height: 16),
                        _StatCard(
                          title: 'Homeowners',
                          icon: Icons.home,
                          stream: _monitoringService.getHomeownersCount(),
                          color: Colors.orange,
                        ),
                      ],
                    ),
            ],
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.icon,
    required this.stream,
    required this.color,
  });

  final String title;
  final IconData icon;
  final Stream<int> stream;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(icon, size: 40, color: color),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            StreamBuilder<int>(
              stream: stream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return Text(
                    'Error',
                    style: TextStyle(color: cs.error, fontWeight: FontWeight.w600),
                  );
                }
                final value = snapshot.data ?? 0;
                return Text(
                  '$value',
                  style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
