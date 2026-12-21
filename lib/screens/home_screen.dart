import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/session.dart';
import '../ui/theme.dart';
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
    final today = session.today;

    return Scaffold(
      backgroundColor: Brand.background,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          RedBand(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 60),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const BrandLogo(width: 110),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Sign out',
                      style: IconButton.styleFrom(backgroundColor: const Color(0x2EFFFFFF)),
                      icon: const Icon(Icons.logout, color: Colors.white),
                      onPressed: () => _signOut(context),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Text(
                  'Hello, ${user?.name ?? ''}',
                  style: theme.textTheme.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  [if (user?.role != null) user!.role!, host].join(' · '),
                  style: theme.textTheme.bodyMedium?.copyWith(color: Brand.onRedMuted),
                ),
              ],
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -40),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TodayCard(today: today, stationMaster: session.isStationMaster),
                  if (session.canDrivers || session.canVehicles)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
                      child: Text(
                        'MODULES',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: Brand.muted,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  if (session.canDrivers)
                    _ModuleCard(
                      icon: Icons.badge_outlined,
                      tint: Brand.redSoft,
                      iconColor: Brand.red,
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
                      tint: Brand.blueSoft,
                      iconColor: Brand.blue,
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
                      tint: Brand.amberSoft,
                      iconColor: Brand.amber,
                      title: 'My Requests',
                      subtitle: 'Attendance and changes sent to the admin, and what was decided',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => MyRequestsScreen(session: session)),
                      ),
                    ),
                  if (!session.canDrivers && !session.canVehicles)
                    const Padding(
                      padding: EdgeInsets.only(top: 16),
                      child: EmptyPanel(
                        icon: Icons.lock_outline,
                        message: 'Your role has no access to Driver or Vehicle Attendance. Ask your administrator.',
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// White card under the red band: today's attendance day.
class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.today, required this.stationMaster});

  final DateTime today;
  final bool stationMaster;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: Brand.redSoft, borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.event_available_outlined, color: Brand.red),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Today', style: theme.textTheme.bodySmall?.copyWith(color: Brand.muted)),
                  const SizedBox(height: 2),
                  Text(
                    '${weekdayName(today)}, ${displayDate(today)}',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: Brand.ink),
                  ),
                  if (stationMaster) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Today is saved straight away. Earlier days go to the admin.',
                      style: theme.textTheme.bodySmall?.copyWith(color: Brand.muted),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({
    required this.icon,
    required this.tint,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color tint;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(16)),
                child: Icon(icon, size: 26, color: iconColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: Brand.ink),
                    ),
                    const SizedBox(height: 3),
                    Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: Brand.muted)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Color(0xFF98A2B3)),
            ],
          ),
        ),
      ),
    );
  }
}
