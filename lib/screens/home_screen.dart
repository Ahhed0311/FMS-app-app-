import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/session.dart';
import '../ui/widgets.dart';
import 'driver/driver_attendance_module.dart';
import 'my_requests_screen.dart';
import 'vehicle/vehicle_attendance_module.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.session});

  final Session session;

  Future<void> _signOut(BuildContext context) async {
    final ok = await confirmDialog(
      context,
      title: 'Sign out?',
      message: 'You will need your email and password to sign in again.',
      confirmLabel: 'Sign out',
    );
    if (ok) await session.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = session.user;
    final host = Uri.tryParse(session.baseUrl)?.host ?? session.baseUrl;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConfig.appName),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => _signOut(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Hello, ${user?.name ?? ''}', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
            [if (user?.role != null) user!.role!, host].join(' · '),
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          if (session.canDrivers)
            _ModuleCard(
              icon: Icons.badge_outlined,
              title: 'Driver Attendance',
              subtitle: session.isStationMaster
                  ? 'Mark today, send earlier days and changes for approval'
                  : 'Mark, view, edit and review monthly driver attendance',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => DriverAttendanceModule(session: session)),
              ),
            ),
          if (session.canVehicles)
            _ModuleCard(
              icon: Icons.local_shipping_outlined,
              title: 'Vehicle Attendance',
              subtitle: session.isStationMaster
                  ? 'Mark today, send earlier days and changes for approval'
                  : 'Mark, view, edit and review monthly vehicle attendance',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => VehicleAttendanceModule(session: session)),
              ),
            ),
          if (session.isStationMaster && (session.canDrivers || session.canVehicles))
            _ModuleCard(
              icon: Icons.outbox_outlined,
              title: 'My Requests',
              subtitle: 'Attendance and changes sent to the admin, and what was decided',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => MyRequestsScreen(session: session)),
              ),
            ),
          if (!session.canDrivers && !session.canVehicles)
            const EmptyPanel(
              icon: Icons.lock_outline,
              message: 'Your role has no access to Driver or Vehicle Attendance. Ask your administrator.',
            ),
        ],
      ),
    );
  }
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: scheme.primaryContainer,
                child: Icon(icon, size: 30, color: scheme.onPrimaryContainer),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
