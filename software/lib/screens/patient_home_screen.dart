import 'dart:async';
import '../services/device_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/monitoring_service.dart';
import '../models/monitoring_session.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import 'my_doctor_screen.dart';
import 'my_caregivers_screen.dart';

class _PatientPalette {
  static const blue = Color(0xFF496F94);
  static const mist = Color(0xFFE4ECF3);
}

class PatientHomeScreen extends StatefulWidget {
  const PatientHomeScreen({super.key});

  @override
  State<PatientHomeScreen> createState() => _PatientHomeScreenState();
}

class _PatientHomeScreenState extends State<PatientHomeScreen> {
  int _selectedIndex = 0;
  final DeviceService _deviceService = DeviceService();
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _deviceSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _eventSub;
  Timer? _heartbeat;
  String? _deviceId;
  Map<String, dynamic>? _deviceData;
  List<QueryDocumentSnapshot<Map<String, dynamic>>>? _events;
  bool _deviceLoading = true;
  bool _deviceError = false;
  bool _eventError = false;
  bool _cached = true;

  bool get _online =>
      !_cached && !_deviceError && _deviceService.isDeviceOnline(_deviceData);
  String get _connection => _deviceLoading
      ? 'Loading...'
      : _deviceError
      ? 'Unavailable'
      : _deviceId == null
      ? 'Not assigned'
      : _online
      ? 'Connected'
      : 'Not connected';

  Future<void> _loadDevice() async {
    try {
      final id = await _deviceService.getAssignedDeviceId();
      if (!mounted) return;
      setState(() {
        _deviceId = id;
        _deviceLoading = id != null;
      });
      if (id == null) return;
      _deviceSub = FirebaseFirestore.instance
          .collection('devices')
          .doc(id)
          .snapshots(includeMetadataChanges: true)
          .listen(
            (snapshot) {
              if (!mounted) return;
              setState(() {
                _deviceData = snapshot.data();
                _cached = snapshot.metadata.isFromCache;
                _deviceLoading = false;
                _deviceError = false;
              });
            },
            onError: (Object error) {
              if (mounted)
                setState(() {
                  _deviceError = true;
                  _deviceLoading = false;
                  _deviceData = null;
                });
            },
          );
      _eventSub = _deviceService
          .watchEvents(id)
          .listen(
            (snapshot) {
              if (mounted)
                setState(() {
                  _events = snapshot.docs;
                  _eventError = false;
                });
            },
            onError: (Object error) {
              if (mounted)
                setState(() {
                  _eventError = true;
                  _events = null;
                });
            },
          );
    } catch (_) {
      if (mounted)
        setState(() {
          _deviceError = true;
          _deviceLoading = false;
        });
    }
  }

  @override
  void dispose() {
    _heartbeat?.cancel();
    _deviceSub?.cancel();
    _eventSub?.cancel();
    super.dispose();
  }

  late final Future<Map<String, dynamic>?> _profileFuture;

  final MonitoringService _monitoringService = MonitoringService();

  static const _titles = [
    'Overview',
    'Sessions',
    'Device',
    'My Doctor',
    'My Caregivers',
    'Profile',
  ];

  static const _icons = [
    Icons.home_outlined,
    Icons.bar_chart_rounded,
    Icons.watch_outlined,
    Icons.medical_services_outlined,
    Icons.people_outline_rounded,
    Icons.person_outline_rounded,
  ];

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
    _loadDevice();
    _heartbeat = Timer.periodic(const Duration(seconds: 2), (_) {
      if (mounted) setState(() {});
    });
  }

  Future<Map<String, dynamic>?> _loadProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    return snapshot.data();
  }

  Future<void> _signOut() async {
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _profileFuture,
      builder: (context, snapshot) {
        final profile = snapshot.data;
        final rawName = profile?['fullName'];

        final name = rawName is String && rawName.trim().isNotEmpty
            ? rawName.trim()
            : 'Patient';

        final email = FirebaseAuth.instance.currentUser?.email ?? '';

        return LayoutBuilder(
          builder: (context, constraints) {
            final desktop = constraints.maxWidth >= 850;

            return Theme(
              data: Theme.of(context).copyWith(
                colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: _PatientPalette.blue,
                  secondary: _PatientPalette.blue,
                ),
                textButtonTheme: TextButtonThemeData(
                  style: TextButton.styleFrom(
                    foregroundColor: _PatientPalette.blue,
                  ),
                ),
                textTheme: GoogleFonts.plusJakartaSansTextTheme(
                  Theme.of(context).textTheme,
                ),
              ),
              child: Scaffold(
                backgroundColor: const Color(0xFFF5F1EB),
                body: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFFFFCF7),
                        Color(0xFFF0E9E0),
                        Color(0xFFE4ECF3),
                      ],
                    ),
                  ),
                  child: CustomPaint(
                    painter: const _DashboardBackgroundPainter(),
                    child: SafeArea(
                      child: Row(
                        children: [
                          if (desktop)
                            _DesktopSidebar(
                              selectedIndex: _selectedIndex,
                              name: name,
                              email: email,
                              onSelect: (index) {
                                setState(() => _selectedIndex = index);
                              },
                              onSignOut: _signOut,
                            ),
                          Expanded(
                            child: Column(
                              children: [
                                if (_selectedIndex != 0 || desktop)
                                  _TopBar(
                                    title: _titles[_selectedIndex],
                                    desktop: desktop,
                                    onSignOut: _signOut,
                                  ),
                                Expanded(
                                  child: SingleChildScrollView(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: desktop ? 36 : 18,
                                      vertical: desktop ? 24 : 16,
                                    ),
                                    child: Center(
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 1120,
                                        ),
                                        child: _buildPage(
                                          name: name,
                                          email: email,
                                          profile: profile,
                                          profileLoading:
                                              snapshot.connectionState ==
                                              ConnectionState.waiting,
                                          profileError: snapshot.hasError,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                bottomNavigationBar: desktop
                    ? null
                    : SafeArea(
                        child: Container(
                          margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(40),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x15345471),
                                blurRadius: 18,
                                offset: Offset(0, 5),
                              ),
                            ],
                          ),
                          child: Row(
                            children: List.generate(_titles.length - 1, (
                              index,
                            ) {
                              final selected = index == _selectedIndex;
                              return Expanded(
                                flex: selected ? 2 : 1,
                                child: Tooltip(
                                  message: _titles[index],
                                  child: Material(
                                    color: selected
                                        ? _PatientPalette.blue
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(30),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(30),
                                      onTap: () => setState(
                                        () => _selectedIndex = index,
                                      ),
                                      child: SizedBox(
                                        height: 48,
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              _icons[index],
                                              size: 22,
                                              color: selected
                                                  ? Colors.white
                                                  : AppColors.midnight,
                                            ),
                                            if (selected)
                                              Text(
                                                index == 0
                                                    ? 'Home'
                                                    : _titles[index],
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                      ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPage({
    required String name,
    required String email,
    required Map<String, dynamic>? profile,
    required bool profileLoading,
    required bool profileError,
  }) {
    switch (_selectedIndex) {
      case 0:
        return _OverviewPage(
          connection: _connection,
          eventCount: _events?.length,
          name: name,
          onOpenDoctor: () => setState(() => _selectedIndex = 3),
          onOpenProfile: () => setState(() => _selectedIndex = 5),
          monitoringService: _monitoringService,
          onOpenSessions: () {
            setState(() => _selectedIndex = 1);
          },
          onOpenDevice: () {
            setState(() => _selectedIndex = 2);
          },
        );
      case 1:
        return _SessionsPage(monitoringService: _monitoringService);
      case 2:
        return _DevicePage(
          connection: _connection,
          online: _online,
          data: _deviceData,
          events: _events,
          eventError: _eventError,
          assigned: _deviceId != null,
        );
      case 3:
        return const MyDoctorScreen();
      case 4:
        return const MyCaregiversScreen();
      case 5:
        return _ProfilePage(
          name: name,
          email: email,
          profile: profile,
          loading: profileLoading,
          hasError: profileError,
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _DesktopSidebar extends StatelessWidget {
  final int selectedIndex;
  final String name;
  final String email;
  final ValueChanged<int> onSelect;
  final VoidCallback onSignOut;

  const _DesktopSidebar({
    required this.selectedIndex,
    required this.name,
    required this.email,
    required this.onSelect,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    const labels = [
      'Overview',
      'Sessions',
      'Device',
      'My Doctor',
      'My Caregivers',
      'Profile',
    ];
    const icons = [
      Icons.home_outlined,
      Icons.bar_chart_rounded,
      Icons.watch_outlined,
      Icons.medical_services_outlined,
      Icons.people_outline_rounded,
      Icons.person_outline_rounded,
    ];

    return Container(
      width: 252,
      margin: const EdgeInsets.fromLTRB(14, 14, 0, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 30, 20, 38),
              child: Row(
                children: [
                  Icon(
                    Icons.monitor_heart_outlined,
                    color: Color(0xFF496F94),
                    size: 30,
                  ),
                  SizedBox(width: 11),
                  Text(
                    'GaitSense',
                    style: TextStyle(
                      color: AppColors.midnight,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 25),
              child: Text(
                'PATIENT WORKSPACE',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                  letterSpacing: 1.7,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.zero,
                itemCount: labels.length,
                itemBuilder: (context, index) {
                  final selected = index == selectedIndex;

                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 3,
                    ),
                    child: Material(
                      color: selected
                          ? _PatientPalette.mist
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => onSelect(index),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 15,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                icons[index],
                                size: 21,
                                color: selected
                                    ? _PatientPalette.blue
                                    : AppColors.textSecondary,
                              ),
                              const SizedBox(width: 14),
                              Text(
                                labels[index],
                                style: TextStyle(
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selected
                                      ? AppColors.midnight
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const Divider(color: Color(0xFFE4ECF3)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 15, 20, 8),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: _PatientPalette.mist,
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'P',
                      style: const TextStyle(
                        color: Color(0xFF496F94),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.midnight,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 8, 15, 24),
              child: TextButton.icon(
                onPressed: onSignOut,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Sign out'),
                style: TextButton.styleFrom(
                  foregroundColor: _PatientPalette.blue,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final String title;
  final bool desktop;
  final VoidCallback onSignOut;

  const _TopBar({
    required this.title,
    required this.desktop,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 70,
      padding: EdgeInsets.symmetric(horizontal: desktop ? 36 : 18),
      decoration: const BoxDecoration(color: Color(0xFFF5F1EB)),
      child: Row(
        children: [
          if (!desktop) ...[
            const Icon(
              Icons.monitor_heart_outlined,
              color: _PatientPalette.blue,
            ),
            const SizedBox(width: 10),
          ],
          Text(
            desktop ? title : 'GaitSense',
            style: const TextStyle(
              color: AppColors.midnight,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Spacer(),
          if (!desktop)
            IconButton(
              tooltip: 'Sign out',
              onPressed: onSignOut,
              icon: const Icon(Icons.logout_rounded),
            ),
          if (desktop)
            const Text(
              'PATIENT PORTAL',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
        ],
      ),
    );
  }
}

class _OverviewPage extends StatelessWidget {
  final String connection;
  final int? eventCount;
  final String name;
  final MonitoringService monitoringService;
  final VoidCallback onOpenSessions, onOpenDevice, onOpenDoctor, onOpenProfile;
  const _OverviewPage({
    required this.connection,
    required this.eventCount,
    required this.name,
    required this.monitoringService,
    required this.onOpenSessions,
    required this.onOpenDevice,
    required this.onOpenDoctor,
    required this.onOpenProfile,
  });

  @override
  Widget build(BuildContext context) {
    final metrics = Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: _CompactMetric(
              icon: Icons.directions_walk,
              value: eventCount == null
                  ? '—'
                  : eventCount == 50
                  ? '50+'
                  : '$eventCount',
              label: 'Recent events',
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: _CompactMetric(
              icon: Icons.calendar_today_outlined,
              value: '${monitoringService.totalSessions}',
              label: 'Sessions',
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: _CompactMetric(
              icon: Icons.schedule,
              value:
                  '${monitoringService.getSessions().fold<int>(0, (total, session) => total + session.endTime.difference(session.startTime).inSeconds) ~/ 60} min',
              label: 'Duration',
            ),
          ),
        ],
      ),
    );
    final actions = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Quick Actions'),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _QuickAction(
                icon: Icons.watch_outlined,
                label: 'My Device',
                onTap: onOpenDevice,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _QuickAction(
                icon: Icons.bar_chart_rounded,
                label: 'View Sessions',
                onTap: onOpenSessions,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _QuickAction(
                icon: Icons.medical_services_outlined,
                label: 'My Doctor',
                onTap: onOpenDoctor,
              ),
            ),
          ],
        ),
      ],
    );
    final overview = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: _SectionTitle('My Overview')),
            TextButton(
              onPressed: onOpenSessions,
              child: const Text(
                'See all',
                style: TextStyle(color: _PatientPalette.blue),
              ),
            ),
          ],
        ),
        _DeviceHero(onOpenDevice: onOpenDevice, connection: connection),
        const SizedBox(height: 8),
        metrics,
        const SizedBox(height: 18),
        actions,
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 23,
              backgroundColor: _PatientPalette.mist,
              child: Text(
                name[0].toUpperCase(),
                style: const TextStyle(
                  color: _PatientPalette.blue,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hello, ${name.split(' ').first}',
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.midnight,
                    ),
                  ),
                  const Text(
                    'Patient',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onOpenProfile,
              tooltip: 'Profile',
              icon: const Icon(Icons.person_outline),
            ),
            IconButton(
              onPressed: () => FirebaseAuth.instance.signOut(),
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout_rounded),
            ),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final recent = _RecentActivity(
              onOpenSessions: onOpenSessions,
              monitoringService: monitoringService,
            );
            if (constraints.maxWidth >= 740)
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: overview),
                  const SizedBox(width: 24),
                  Expanded(flex: 2, child: recent),
                ],
              );
            return Column(
              children: [overview, const SizedBox(height: 20), recent],
            );
          },
        ),
      ],
    );
  }
}

class _DeviceHero extends StatelessWidget {
  final VoidCallback onOpenDevice;
  final String connection;
  const _DeviceHero({required this.onOpenDevice, required this.connection});
  @override
  Widget build(BuildContext context) {
    return Material(
      color: _PatientPalette.blue,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenDevice,
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF23445F), Color(0xFF527CA0)],
            ),
          ),
          child: CustomPaint(
            painter: const _HeroWavePainter(),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              connection == 'Connected'
                                  ? Icons.link
                                  : Icons.link_off,
                              size: 16,
                              color: _PatientPalette.blue,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              connection,
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.midnight,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      const Icon(
                        Icons.arrow_outward_rounded,
                        color: Colors.white,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Monitoring\nYour Gait',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 23,
                                height: 1.15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Movement tracking with sensory cueing',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Device details →',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Image.asset(
                              'assets/images/wearable_refined.png',
                              height: 138,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stack) =>
                                  const Icon(
                                    Icons.watch_outlined,
                                    size: 85,
                                    color: Colors.white,
                                  ),
                            ),
                            const Text(
                              'Device concept',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroWavePainter extends CustomPainter {
  const _HeroWavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final glow = Paint()
      ..shader =
          const RadialGradient(
            colors: [Color(0x554ED5F5), Color(0x004ED5F5)],
          ).createShader(
            Rect.fromCircle(center: Offset(w * .77, h * .56), radius: w * .31),
          );
    canvas.drawRect(Offset.zero & size, glow);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .85;
    for (var i = 0; i < 12; i++) {
      final d = i * 2.4;
      line.color = Color.fromARGB(25 + i * 3, 174, 222, 245);
      final wave = Path()
        ..moveTo(-10, h * .91 + d)
        ..cubicTo(
          w * .18,
          h * .70 + d,
          w * .25,
          h * 1.04 + d,
          w * .48,
          h * .89 + d,
        )
        ..cubicTo(
          w * .72,
          h * .66 + d,
          w * .77,
          h * 1.08 + d,
          w + 10,
          h * .70 + d,
        );
      canvas.drawPath(wave, line);
    }
    for (var i = 0; i < 8; i++) {
      final d = i * 4.0;
      line.color = const Color(0x30C4E6FA);
      final curve = Path()
        ..moveTo(w * .45, h * .55 + d)
        ..cubicTo(w * .68, h * .35 + d, w * .83, h * .30 + d, w + 10, -20 + d);
      canvas.drawPath(curve, line);
    }
  }

  @override
  bool shouldRepaint(covariant _HeroWavePainter oldDelegate) => false;
}

class _CompactMetric extends StatelessWidget {
  final IconData icon;
  final String value, label;
  const _CompactMetric({
    required this.icon,
    required this.value,
    required this.label,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 3),
    decoration: BoxDecoration(
      color: _PatientPalette.mist,
      borderRadius: BorderRadius.circular(17),
    ),
    child: Column(
      children: [
        Icon(icon, color: _PatientPalette.blue, size: 21),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.midnight,
            ),
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.midnight),
        ),
      ],
    ),
  );
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: 94,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 29, color: _PatientPalette.blue),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.midnight,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _RecentActivity extends StatelessWidget {
  final VoidCallback onOpenSessions;
  final MonitoringService monitoringService;

  const _RecentActivity({
    required this.onOpenSessions,
    required this.monitoringService,
  });

  @override
  Widget build(BuildContext context) {
    final sessions = monitoringService.getRecentSessions();
    return _WhiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: _SectionTitle('Recent sessions')),
              TextButton(
                onPressed: onOpenSessions,
                child: const Text('View all'),
              ),
            ],
          ),
          if (sessions.isEmpty)
            const _EmptyState(
              icon: Icons.event_note_outlined,
              title: 'No sessions recorded',
              description:
                  'Monitoring sessions will appear here when wearable data is available.',
            )
          else
            for (final session in sessions) _SessionTile(session: session),
        ],
      ),
    );
  }
}

class _SessionsPage extends StatelessWidget {
  final MonitoringService monitoringService;

  const _SessionsPage({required this.monitoringService});

  @override
  Widget build(BuildContext context) {
    final sessions = monitoringService.getSessions();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Eyebrow('ACTIVITY HISTORY'),
        const SizedBox(height: 8),
        const _PageHeading(
          title: 'Monitoring sessions',
          subtitle: 'Review your monitoring session history.',
        ),
        const SizedBox(height: 24),
        _WhiteCard(
          child: sessions.isEmpty
              ? const _EmptyState(
                  icon: Icons.bar_chart_rounded,
                  title: 'No sessions available',
                  description:
                      'Monitoring sessions will appear here when wearable data is available.',
                )
              : Column(
                  children: [
                    for (final session in sessions)
                      _SessionTile(session: session),
                  ],
                ),
        ),
      ],
    );
  }
}

class _SessionTile extends StatelessWidget {
  final MonitoringSession session;

  const _SessionTile({required this.session});

  String _dateTime(BuildContext context, DateTime value) {
    final local = value.toLocal();
    final strings = MaterialLocalizations.of(context);
    return '${strings.formatMediumDate(local)} · ${strings.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
  }

  void _showDetails(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Session details'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Session ID: ${session.id}'),
              const SizedBox(height: 12),
              Text('Started: ${_dateTime(context, session.startTime)}'),
              const SizedBox(height: 12),
              Text('Ended: ${_dateTime(context, session.endTime)}'),
              const SizedBox(height: 12),
              Text('Duration: ${session.formattedDuration}'),
              const SizedBox(height: 12),
              Text('Movement events: ${session.movementEventCount}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(
              Icons.directions_walk_rounded,
              color: _PatientPalette.blue,
            ),
            title: Text(_dateTime(context, session.startTime)),
            subtitle: Text(
              '${session.formattedDuration} · ${session.movementEventCount} movement events',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _showDetails(context),
          ),
        ),
        const Divider(height: 1),
      ],
    );
  }
}

class _DevicePage extends StatelessWidget {
  final String connection;
  final bool online, eventError, assigned;
  final Map<String, dynamic>? data;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>>? events;
  const _DevicePage({
    required this.connection,
    required this.online,
    required this.data,
    required this.events,
    required this.eventError,
    required this.assigned,
  });

  String reading(String key, String unit) {
    final value = data?[key];
    return value is num ? '${value.toStringAsFixed(3)} $unit' : '—';
  }

  String dateLabel(BuildContext context, dynamic value) {
    if (value is! Timestamp) return '—';
    final date = value.toDate().toLocal();
    final loc = MaterialLocalizations.of(context);
    return '${loc.formatMediumDate(date)} · ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
  }

  @override
  Widget build(BuildContext context) {
    final low = data?['lowMotion'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Eyebrow('WEARABLE MANAGEMENT'),
        const SizedBox(height: 8),
        const _PageHeading(
          title: 'Your wearable',
          subtitle: 'View device connectivity and monitoring status.',
        ),
        const SizedBox(height: 24),
        _WhiteCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SectionTitle('Device connection'),
              const SizedBox(height: 24),
              _DetailRow(
                icon: online ? Icons.link : Icons.link_off_rounded,
                label: 'Connection',
                value: connection,
              ),
              const Divider(height: 32),
              _DetailRow(
                icon: Icons.sensors,
                label: 'Monitoring',
                value: !online || low is! bool
                    ? 'Unavailable'
                    : low
                    ? 'Low movement'
                    : 'Not low movement',
              ),
              const Divider(height: 32),
              _DetailRow(
                icon: Icons.schedule_outlined,
                label: 'Last seen',
                value: dateLabel(context, data?['lastSeen']),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _WhiteCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SectionTitle(
                online ? 'Latest readings' : 'Last received readings',
              ),
              const SizedBox(height: 20),
              _DetailRow(
                icon: Icons.sensors,
                label: 'Acceleration magnitude',
                value: reading('accelMagnitude', 'g'),
              ),
              const Divider(height: 32),
              _DetailRow(
                icon: Icons.rotate_right,
                label: 'Gyroscope magnitude',
                value: reading('gyroMagnitude', '°/s'),
              ),
              const Divider(height: 32),
              _DetailRow(
                icon: Icons.show_chart,
                label: 'Acceleration deviation',
                value: reading('accelStd', 'g'),
              ),
              const Divider(height: 32),
              _DetailRow(
                icon: Icons.show_chart,
                label: 'Gyroscope deviation',
                value: reading('gyroStd', '°/s'),
              ),
              const SizedBox(height: 16),
              const Text(
                'Experimental movement monitoring; not a clinical gait assessment.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _WhiteCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SectionTitle('Recent movement events'),
              const SizedBox(height: 12),
              if (eventError)
                const Text('Could not load events.')
              else if (!assigned)
                const Text('No wearable assigned or available.')
              else if (events == null)
                const LinearProgressIndicator()
              else if (events!.isEmpty)
                const Text('No movement events recorded.')
              else
                for (final event in events!)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.notifications_none,
                      color: _PatientPalette.blue,
                    ),
                    title: const Text('Low-movement cue'),
                    subtitle: Text(
                      'Uploaded: ${dateLabel(context, event.data()['timestamp'])}',
                    ),
                  ),
              const Text(
                'Showing up to 50 recent events. Times reflect upload time.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfilePage extends StatelessWidget {
  final String name;
  final String email;
  final Map<String, dynamic>? profile;
  final bool loading;
  final bool hasError;

  const _ProfilePage({
    required this.name,
    required this.email,
    required this.profile,
    required this.loading,
    required this.hasError,
  });

  @override
  Widget build(BuildContext context) {
    final role = profile?['role'];
    final createdAt = profile?['createdAt'];

    String joined = 'Unavailable';

    if (createdAt is Timestamp) {
      final date = createdAt.toDate();
      joined = '${date.day}/${date.month}/${date.year}';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Eyebrow('ACCOUNT DETAILS'),
        const SizedBox(height: 8),
        const _PageHeading(
          title: 'My profile',
          subtitle: 'Your GaitSense account information.',
        ),
        const SizedBox(height: 24),
        _WhiteCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: _PatientPalette.mist,
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'P',
                      style: const TextStyle(
                        color: _PatientPalette.blue,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: AppColors.midnight,
                          ),
                        ),
                        Text(
                          email,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              if (loading)
                const LinearProgressIndicator()
              else if (hasError)
                const Text(
                  'Could not load your profile details.',
                  style: TextStyle(color: AppColors.error),
                )
              else ...[
                _DetailRow(
                  icon: Icons.person_outline_rounded,
                  label: 'Full name',
                  value: name,
                ),
                const Divider(height: 32),
                _DetailRow(
                  icon: Icons.mail_outline_rounded,
                  label: 'Email',
                  value: email,
                ),
                const Divider(height: 32),
                _DetailRow(
                  icon: Icons.badge_outlined,
                  label: 'Account type',
                  value: role is String ? role : 'Patient',
                ),
                const Divider(height: 32),
                _DetailRow(
                  icon: Icons.calendar_today_outlined,
                  label: 'Joined',
                  value: joined,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: _PatientPalette.blue, size: 21),
        const SizedBox(width: 13),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: AppColors.midnight,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }
}

class _WhiteCard extends StatelessWidget {
  final Widget child;

  const _WhiteCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(23),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(17),
            decoration: const BoxDecoration(
              color: _PatientPalette.mist,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: _PatientPalette.blue, size: 27),
          ),
          const SizedBox(height: 15),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.midnight,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _Eyebrow extends StatelessWidget {
  final String text;

  const _Eyebrow(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: _PatientPalette.blue,
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.6,
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        color: AppColors.midnight,
        fontSize: 19,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _PageHeading extends StatelessWidget {
  final String title;
  final String subtitle;

  const _PageHeading({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.midnight,
            fontSize: 29,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(subtitle, style: const TextStyle(color: AppColors.textSecondary)),
      ],
    );
  }
}

// Decorative background only; does not represent sensor readings.
class _DashboardBackgroundPainter extends CustomPainter {
  const _DashboardBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final line = Paint()
      ..color = const Color(0x16496F94)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < 13; i++) {
      final d = i * 11.0;
      final path = Path()
        ..moveTo(w * .35, h + d)
        ..cubicTo(
          w * .68,
          h * .68 + d,
          w * .45,
          h * .48 + d,
          w + 30,
          h * .29 + d,
        );
      canvas.drawPath(path, line);
    }
    final word = TextPainter(
      text: TextSpan(
        style: TextStyle(
          color: const Color(0x10496F94),
          fontSize: (w * .20).clamp(48.0, 160.0).toDouble(),
          fontWeight: FontWeight.w800,
          letterSpacing: 5,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(w * .94, h * .94);
    canvas.rotate(-1.57079632679);
    word.paint(canvas, Offset(0, -word.height));
    canvas.restore();
    final motif = Paint()
      ..color = const Color(0x12496F94)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(Offset(w * .94, h * .18), 28.0 + i * 15, motif);
    }
    canvas.restore();
    word.dispose();
  }

  @override
  bool shouldRepaint(covariant _DashboardBackgroundPainter oldDelegate) =>
      false;
}
