import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_fonts/google_fonts.dart';

import '../services/doctor_link_service.dart';
import '../services/device_service.dart';

class _DoctorColors {
  static const midnight = Color(0xFF253440);
  static const teal = Color(0xFF496F94);
  static const tealLight = Color(0xFFE4ECF3);
  static const background = Color(0xFFF5F1EB);
  static const white = Color(0xFFFFFDFA);
  static const border = Color(0xFFE4E1DB);
  static const textSecondary = Color(0xFF647581);
  static const error = Color(0xFFB42318);
}

class DoctorDashboardScreen extends StatefulWidget {
  const DoctorDashboardScreen({super.key});

  @override
  State<DoctorDashboardScreen> createState() => _DoctorDashboardScreenState();
}

class _DoctorDashboardScreenState extends State<DoctorDashboardScreen> {
  int _index = 0;
  final _service = DoctorLinkService();
  late Stream<QuerySnapshot<Map<String, dynamic>>> _patients;
  late Stream<QuerySnapshot<Map<String, dynamic>>> _requests;
  String? _selectedPatient;
  String _tab = 'Overview';
  String _search = '';
  final Set<String> _busy = {};

  late Future<Map<String, dynamic>?> _profile;
  static const _labels = [
    'Overview',
    'My Patients',
    'Connection Requests',
    'Review Queue',
    'Settings',
  ];

  @override
  void initState() {
    super.initState();
    _profile = _loadProfile();
    _patients = _service.watchConnectedPatients();
    _requests = _service.watchIncomingRequests();
  }

  Future<Map<String, dynamic>?> _loadProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return (await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get())
        .data();
  }

  void _select(int index) => setState(() {
    _index = index;
    _selectedPatient = null;
    _tab = 'Overview';
  });
  Future<void> _signOut() async => FirebaseAuth.instance.signOut();

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Please use the GaitSense web portal for doctor access.',
              ),
              TextButton(onPressed: _signOut, child: const Text('Sign out')),
            ],
          ),
        ),
      );
    }
    return FutureBuilder<Map<String, dynamic>?>(
      future: _profile,
      builder: (context, snapshot) {
        final data = snapshot.data;
        final rawName = data?['fullName'];
        final name = rawName is String && rawName.trim().isNotEmpty
            ? rawName.trim()
            : 'Doctor';
        final email = FirebaseAuth.instance.currentUser?.email ?? '';
        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 900 || constraints.maxHeight < 540) {
              return Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.desktop_windows_outlined, size: 48),
                        const SizedBox(height: 16),
                        const Text(
                          'Open the doctor portal in a larger browser window.',
                          textAlign: TextAlign.center,
                        ),
                        TextButton(
                          onPressed: _signOut,
                          child: const Text('Sign out'),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }
            return Theme(
              data: Theme.of(context).copyWith(
                textTheme: GoogleFonts.plusJakartaSansTextTheme(Theme.of(context).textTheme),
                colorScheme: Theme.of(context).colorScheme.copyWith(primary: _DoctorColors.teal, onPrimary: Colors.white, surface: _DoctorColors.white),
                filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: _DoctorColors.teal, foregroundColor: Colors.white, shape: const StadiumBorder())),
                inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: _DoctorColors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: _DoctorColors.border))),
              ),
              child: Scaffold(
              backgroundColor: _DoctorColors.background,
              body: Container(
                decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFFCF7), Color(0xFFF0E9E0), Color(0xFFE4ECF3)])),
                child: CustomPaint(
                painter: const _DoctorBackgroundPainter(),
                child: Row(
                children: [
                  _DesktopSidebar(
                    selectedIndex: _index,
                    name: name,
                    email: email,
                    onSelect: _select,
                    onSignOut: _signOut,
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        _TopBar(
                          title: _labels[_index],
                          desktop: true,
                          onSignOut: _signOut,
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 28,
                              vertical: 30,
                            ),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1600,
                                ),
                                child: _page(name, email, snapshot),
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
            );
          },
        );
      },
    );
  }

  Widget _page(
    String name,
    String email,
    AsyncSnapshot<Map<String, dynamic>?> snapshot,
  ) {
    if (_index == 4) {
      switch (_index) {
        case 4:
          final data = snapshot.data;
          final created = data?['createdAt'];
          final date = created is Timestamp ? created.toDate().toLocal() : null;
          return _section('My profile', 'Your GaitSense account information.', [
            _DoctorCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const LinearProgressIndicator()
                  else if (snapshot.hasError || data == null) ...[
                    const Text(
                      'Could not load your profile.',
                      style: TextStyle(color: _DoctorColors.error),
                    ),
                    TextButton(
                      onPressed: () =>
                          setState(() => _profile = _loadProfile()),
                      child: const Text('Retry'),
                    ),
                  ] else ...[
                    _detail('Full name', name),
                    const Divider(height: 32),
                    _detail('Email', email),
                    const Divider(height: 32),
                    _detail(
                      'Account type',
                      data['role']?.toString() ?? 'Unavailable',
                    ),
                    const Divider(height: 32),
                    _detail(
                      'Joined',
                      date == null
                          ? 'Unavailable'
                          : '${date.day}/${date.month}/${date.year}',
                    ),
                  ],
                ],
              ),
            ),
          ]);
        default:
          return const SizedBox.shrink();
      }
    }
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _patients,
      builder: (context, patients) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _requests,
        builder: (context, requests) {
          if (patients.hasError || requests.hasError) {
            debugPrint('Doctor links: ${patients.error} ${requests.error}');
            return _section(
              'Connection data unavailable',
              'Unable to load patient connections.',
              [
                _DoctorCard(
                  child: TextButton(
                    onPressed: () => setState(() {
                      _patients = _service.watchConnectedPatients();
                      _requests = _service.watchIncomingRequests();
                    }),
                    child: const Text('Retry'),
                  ),
                ),
              ],
            );
          }
          if (!patients.hasData || !requests.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final accepted = patients.data!.docs;
          final pending = requests.data!.docs;
          if (_index == 1) {
            final selected = accepted
                .where((d) => d.id == _selectedPatient)
                .toList();
            if (_selectedPatient != null && selected.isNotEmpty) {
              return _patientWorkspace(
                selected.first.id,
                selected.first.data(),
              );
            }
            return _section(
              'My patients',
              'Open an individual patient workspace.',
              [
                TextField(
                  onChanged: (v) =>
                      setState(() => _search = v.trim().toLowerCase()),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search patient name',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                _DoctorCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PATIENT DIRECTORY',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _DoctorColors.textSecondary,
                        ),
                      ),
                      const Divider(height: 28),
                      if (accepted.isEmpty)
                        const _DoctorEmpty(
                          icon: Icons.people_outline,
                          title: 'No connected patients',
                          description:
                              'Accepted connection requests will appear here.',
                        ),
                      if (accepted.isNotEmpty &&
                          !accepted.any(
                            (d) =>
                                _name(d.data()).toLowerCase().contains(_search),
                          ))
                        const Text('No matching patients.'),
                      for (final d in accepted.where(
                        (d) => _name(d.data()).toLowerCase().contains(_search),
                      )) ...[
                        ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: _DoctorColors.tealLight,
                            child: Icon(
                              Icons.person_outline,
                              color: _DoctorColors.teal,
                            ),
                          ),
                          title: Text(_name(d.data())),
                          subtitle: const Text('Connected patient'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => setState(() {
                            _selectedPatient = d.id;
                            _tab = 'Overview';
                          }),
                        ),
                        const Divider(),
                      ],
                    ],
                  ),
                ),
              ],
            );
          }
          if (_index == 2) {
            return _section(
              'Connection requests',
              'Review incoming patient requests.',
              [
                if (pending.isEmpty)
                  const _DoctorCard(
                    child: _DoctorEmpty(
                      icon: Icons.person_add_alt_1_outlined,
                      title: 'No pending requests',
                      description:
                          'New patient requests will appear here automatically.',
                    ),
                  ),
                for (final d in pending) ...[
                  _DoctorCard(
                    child: Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: _DoctorColors.tealLight,
                          child: Icon(
                            Icons.person_outline,
                            color: _DoctorColors.teal,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _name(d.data()),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Text('Requested a doctor connection'),
                            ],
                          ),
                        ),
                        OutlinedButton(
                          onPressed: _busy.contains(d.id)
                              ? null
                              : () => _respond(d.id, false),
                          child: const Text('Decline'),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(88, 46),
                          ),
                          onPressed: _busy.contains(d.id)
                              ? null
                              : () => _respond(d.id, true),
                          child: const Text('Accept'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            );
          }
          if (_index == 3) {
            return _section(
              'Review queue',
              'Patient records awaiting clinical review.',
              [
                const _DoctorCard(
                  child: _DoctorEmpty(
                    icon: Icons.fact_check_outlined,
                    title: 'Review queue not available yet',
                    description:
                        'Session review will be enabled when session recording and review services are implemented.',
                  ),
                ),
              ],
            );
          }
          return _section(
            'Welcome back, $name',
            'Your clinical workspace at a glance.',
            [
              _DoctorHero(onOpen: () => _select(1)),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _DoctorMetric(
                      icon: Icons.people_outline,
                      label: 'Connected patients',
                      value: '${accepted.length}',
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _DoctorMetric(
                      icon: Icons.person_add_alt_1_outlined,
                      label: 'Pending requests',
                      value: '${pending.length}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _DoctorCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Requires your attention',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Divider(height: 28),
                    if (pending.isEmpty)
                      const Text('No pending connection requests.'),
                    for (final d in pending.take(5))
                      ListTile(
                        leading: const Icon(
                          Icons.person_add_alt_1_outlined,
                          color: _DoctorColors.teal,
                        ),
                        title: Text(_name(d.data())),
                        subtitle: const Text('New connection request'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _select(2),
                      ),
                    TextButton(
                      onPressed: () => _select(2),
                      child: const Text('View all requests'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _DoctorCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Patient directory',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Access individual monitoring records and clinical workspaces from My Patients.',
                    ),
                    TextButton(
                      onPressed: () => _select(1),
                      child: const Text('Open patient directory'),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _name(Map<String, dynamic> data) =>
      data['patientName']?.toString() ?? 'Patient';

  Future<void> _respond(String id, bool accept) async {
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      if (accept) {
        await _service.acceptRequest(id);
      } else {
        await _service.declineRequest(id);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(accept ? 'Request accepted.' : 'Request declined.'),
        ),
      );
    } catch (e) {
      debugPrint('Connection response: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to respond. The request may have changed.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Widget _patientWorkspace(String patientId, Map<String, dynamic> data) {
    const tabs = [
      'Overview',
      'Sessions',
      'Analytics',
      'Predictions',
      'Notes',
      'Feedback',
      'Reports',
    ];
    const descriptions = {
      'Overview':
          'Monitoring information will appear after wearable integration.',
      'Sessions': 'Patient-specific session records are not connected yet.',
      'Analytics':
          'Historical movement analysis requires recorded monitoring data.',
      'Predictions':
          'Experimental frequency estimates require sufficient validated historical data.',
      'Notes':
          'Private doctor notes will be enabled after secure note storage is implemented.',
      'Feedback':
          'Patient feedback will be enabled after secure messaging storage is implemented.',
      'Reports':
          'Report generation requires patient monitoring data and export services.',
    };
    return _section(_name(data), 'Individual patient workspace', [
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => setState(() => _selectedPatient = null),
          icon: const Icon(Icons.arrow_back),
          label: const Text('Back to patients'),
        ),
      ),
      _DoctorCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.verified_user_outlined, color: _DoctorColors.teal),
                SizedBox(width: 10),
                Text(
                  'Connection accepted',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tab in tabs)
                  ChoiceChip(
                    label: Text(tab),
                    selected: _tab == tab,
                    onSelected: (_) => setState(() => _tab = tab),
                  ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      if (_tab == 'Overview')
        _PatientMonitoring(key: ValueKey(patientId), patientId: patientId)
      else
        _DoctorCard(
          child: _DoctorEmpty(
            icon: Icons.folder_open_outlined,
            title: '$_tab — not available yet',
            description: descriptions[_tab]!,
          ),
        ),
    ]);
  }

  Widget _section(String title, String subtitle, List<Widget> children) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: _DoctorColors.midnight,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const TextStyle(color: _DoctorColors.textSecondary),
          ),
          const SizedBox(height: 24),
          ...children,
        ],
      );

  Widget _detail(String label, String value) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: const TextStyle(color: _DoctorColors.textSecondary),
        ),
      ),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: const TextStyle(
            color: _DoctorColors.midnight,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ],
  );
}

class _DoctorCard extends StatelessWidget {
  final Widget child;
  const _DoctorCard({required this.child});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(23),
    decoration: BoxDecoration(
      color: _DoctorColors.white,
      borderRadius: BorderRadius.circular(26),
      border: Border.all(color: _DoctorColors.border),
      boxShadow: const [BoxShadow(color: Color(0x0923445F), blurRadius: 18, offset: Offset(0, 6))],
    ),
    child: child,
  );
}

class _DoctorMetric extends StatelessWidget {
  final IconData icon;
  final String label, value;
  const _DoctorMetric({
    required this.icon,
    required this.label,
    required this.value,
  });
  @override
  Widget build(BuildContext context) => _DoctorCard(
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: _DoctorColors.tealLight,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: _DoctorColors.teal),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 29,
                  fontWeight: FontWeight.w800,
                  color: _DoctorColors.midnight,
                ),
              ),
              Text(
                label,
                style: const TextStyle(color: _DoctorColors.textSecondary),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _DoctorEmpty extends StatelessWidget {
  final IconData icon;
  final String title, description;
  const _DoctorEmpty({
    required this.icon,
    required this.title,
    required this.description,
  });
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(17),
            decoration: const BoxDecoration(
              color: _DoctorColors.tealLight,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: _DoctorColors.teal, size: 27),
          ),
          const SizedBox(height: 15),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _DoctorColors.midnight,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _DoctorColors.textSecondary, height: 1.5),
          ),
        ],
      ),
    ),
  );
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
      'My Patients',
      'Connection Requests',
      'Review Queue',
      'Settings',
    ];
    const icons = [
      Icons.dashboard_outlined,
      Icons.people_outline,
      Icons.person_add_alt_1_outlined,
      Icons.fact_check_outlined,
      Icons.person_outline_rounded,
    ];

    return Container(
      width: 252,
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: _DoctorColors.white, borderRadius: BorderRadius.circular(28), border: Border.all(color: _DoctorColors.border)),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 22, 16, 24),
              child: Row(
                children: [
                  Icon(
                    Icons.monitor_heart_outlined,
                    color: _DoctorColors.teal,
                    size: 30,
                  ),
                  SizedBox(width: 11),
                  Text(
                    'GaitSense',
                    style: TextStyle(
                      color: _DoctorColors.midnight,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 25),
              child: Text(
                'DOCTOR WORKSPACE',
                style: TextStyle(
                  color: _DoctorColors.textSecondary,
                  fontSize: 10,
                  letterSpacing: 1.7,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 18),
            ...List.generate(labels.length, (index) {
              final selected = index == selectedIndex;

              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 3,
                ),
                child: Material(
                  color: selected
                      ? _DoctorColors.tealLight
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onSelect(index),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            icons[index],
                            size: 21,
                            color: selected
                                ? _DoctorColors.teal
                                : _DoctorColors.textSecondary,
                          ),
                          const SizedBox(width: 9),
                          Expanded(child: Text(
                            labels[index],
                            style: TextStyle(
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected
                                  ? _DoctorColors.midnight
                                  : _DoctorColors.textSecondary,
                            ),
                          )),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
            const Spacer(),
            const Divider(color: _DoctorColors.tealLight),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 15, 20, 8),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: _DoctorColors.tealLight,
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'D',
                      style: const TextStyle(
                        color: _DoctorColors.teal,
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
                            color: _DoctorColors.midnight,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _DoctorColors.textSecondary,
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
              padding: const EdgeInsets.fromLTRB(15, 4, 15, 12),
              child: TextButton.icon(
                onPressed: onSignOut,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Sign out'),
                style: TextButton.styleFrom(
                  foregroundColor: _DoctorColors.teal,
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
      decoration: const BoxDecoration(
        color: _DoctorColors.white,
        border: Border(bottom: BorderSide(color: _DoctorColors.border)),
      ),
      child: Row(
        children: [
          if (!desktop) ...[
            const Icon(Icons.monitor_heart_outlined, color: _DoctorColors.teal),
            const SizedBox(width: 10),
          ],
          Text(
            desktop ? title : 'GaitSense',
            style: const TextStyle(
              color: _DoctorColors.midnight,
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
              'DOCTOR PORTAL',
              style: TextStyle(
                color: _DoctorColors.textSecondary,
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

class _PatientMonitoring extends StatefulWidget {
  final String patientId;
  const _PatientMonitoring({super.key, required this.patientId});

  @override
  State<_PatientMonitoring> createState() => _PatientMonitoringState();
}

class _PatientMonitoringState extends State<_PatientMonitoring> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _assignment;

  @override
  void initState() {
    super.initState();
    _assignment = FirebaseFirestore.instance
        .collection('patientDeviceLinks')
        .doc(widget.patientId)
        .snapshots(includeMetadataChanges: true);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _assignment,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const _DoctorCard(
            child: Text('Monitoring access unavailable.'),
          );
        }
        if (!snapshot.hasData) {
          return const _DoctorCard(child: LinearProgressIndicator());
        }
        if (snapshot.data!.metadata.isFromCache) {
          return const _DoctorCard(
            child: Text('Waiting for server confirmation.'),
          );
        }
        final id = snapshot.data!.data()?['deviceId'];
        if (id is! String || id.isEmpty) {
          return const _DoctorCard(
            child: _DoctorEmpty(
              icon: Icons.watch_outlined,
              title: 'No wearable assigned',
              description:
                  'Monitoring will appear when a wearable is assigned.',
            ),
          );
        }
        return _WearableMonitoring(key: ValueKey(id), deviceId: id);
      },
    );
  }
}

class _WearableMonitoring extends StatefulWidget {
  final String deviceId;
  const _WearableMonitoring({super.key, required this.deviceId});

  @override
  State<_WearableMonitoring> createState() => _WearableMonitoringState();
}

class _WearableMonitoringState extends State<_WearableMonitoring> {
  final _service = DeviceService();
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _device;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _events;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _device = _service.watchDevice(widget.deviceId);
    _events = _service.watchEvents(widget.deviceId);
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _number(dynamic value, String unit) =>
      value is num ? '${value.toStringAsFixed(2)} $unit' : 'Unavailable';

  String _date(dynamic value) => value is Timestamp
      ? value.toDate().toLocal().toString().split('.').first
      : 'Unavailable';

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _device,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const _DoctorCard(child: Text('Wearable access unavailable.'));
        }
        if (!snapshot.hasData) {
          return const _DoctorCard(child: LinearProgressIndicator());
        }
        if (snapshot.data!.metadata.isFromCache) {
          return const _DoctorCard(
            child: Text('Waiting for server-confirmed readings.'),
          );
        }
        final data = snapshot.data!.data();
        if (data == null) {
          return const _DoctorCard(
            child: Text('No wearable readings received yet.'),
          );
        }
        final online = _service.isDeviceOnline(data);
        final low = data['lowMotion'];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DoctorCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Wearable monitoring',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Text('Device: ${widget.deviceId}'),
                  Text(
                    online ? '● Online' : 'Offline — last recorded readings',
                    style: TextStyle(
                      color: online ? const Color(0xFF24765B) : _DoctorColors.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('Last synchronization: ${_date(data['lastSeen'])}'),
                  Text(
                    'Last movement status: ${low is bool ? (low ? 'Low movement' : 'Not classified as low movement') : 'Unavailable'}',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Prototype movement measurements — not a clinical freezing-of-gait diagnosis.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                SizedBox(
                  width: 280,
                  child: _DoctorMetric(
                    icon: Icons.speed,
                    label: 'Acceleration magnitude',
                    value: _number(data['accelMagnitude'], 'g'),
                  ),
                ),
                SizedBox(
                  width: 280,
                  child: _DoctorMetric(
                    icon: Icons.rotate_right,
                    label: 'Gyroscope magnitude',
                    value: _number(data['gyroMagnitude'], '°/s'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _DoctorCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Recent movement events',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Text('Latest 50 recorded events'),
                  const Divider(height: 28),
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _events,
                    builder: (context, events) {
                      if (events.hasError) {
                        return const Text('Event history unavailable.');
                      }
                      if (!events.hasData) {
                        return const LinearProgressIndicator();
                      }
                      if (events.data!.metadata.isFromCache) {
                        return const Text(
                          'Waiting for server-confirmed events.',
                        );
                      }
                      final docs = events.data!.docs;
                      if (docs.isEmpty) {
                        return const Text('No movement events recorded yet.');
                      }
                      return Column(
                        children: [
                          for (final doc in docs)
                            ListTile(
                              leading: const Icon(
                                Icons.monitor_heart_outlined,
                                color: _DoctorColors.teal,
                              ),
                              title: Text(
                                doc.data()['eventType'] == 'low_movement_cue'
                                    ? 'Low-movement cue'
                                    : 'Movement event',
                              ),
                              subtitle: Text(_date(doc.data()['timestamp'])),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DoctorHero extends StatelessWidget {
  final VoidCallback onOpen;
  const _DoctorHero({required this.onOpen});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      gradient: const LinearGradient(colors: [Color(0xFF23445F), Color(0xFF527CA0)]),
    ),
    child: Stack(children: [
      const Positioned.fill(child: CustomPaint(painter: _DoctorPulsePainter())),
      Padding(padding: const EdgeInsets.all(28), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('GAITSENSE  /  CLINICAL WORKSPACE', style: TextStyle(color: Color(0xFFDCE8F3), fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w700)),
          const SizedBox(height: 18),
          const Text('Connected care.\nClearer movement insights.', style: TextStyle(color: Colors.white, fontSize: 28, height: 1.2, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          const Text('Access accepted patient connections and wearable measurements.', style: TextStyle(color: Color(0xFFE4ECF3), height: 1.5)),
          const SizedBox(height: 20),
          FilledButton.icon(onPressed: onOpen, style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: _DoctorColors.midnight), icon: const Icon(Icons.people_outline), label: const Text('Open patient directory')),
        ],
      )),
    ]),
  );
}

class _DoctorPulsePainter extends CustomPainter {
  const _DoctorPulsePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x26FFFFFF)..style = PaintingStyle.stroke..strokeWidth = 1.5;
    final x = size.width * .83;
    final y = size.height * .52;
    for (final radius in [65.0, 95.0, 125.0]) {
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
    final path = Path()..moveTo(x - 95, y)..lineTo(x - 35, y)..lineTo(x - 20, y - 20)..lineTo(x - 5, y + 35)..lineTo(x + 12, y - 45)..lineTo(x + 28, y)..lineTo(x + 95, y);
    canvas.drawPath(path, paint);
  }
  @override
  bool shouldRepaint(covariant _DoctorPulsePainter oldDelegate) => false;
}

class _DoctorBackgroundPainter extends CustomPainter {
  const _DoctorBackgroundPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x19496F94)..style = PaintingStyle.stroke..strokeWidth = 1.2;
    for (var i = 0; i < 7; i++) {
      final d = i * 22.0;
      final path = Path()..moveTo(size.width * .46 + d, 0)
        ..cubicTo(size.width * .92 + d, size.height * .18, size.width * .48 + d, size.height * .62, size.width + d, size.height * .88);
      canvas.drawPath(path, paint);
    }
    for (var i = 0; i < 4; i++) {
      canvas.drawCircle(Offset(size.width * .94, size.height * .08), 90.0 + i * 32, paint);
    }
  }
  @override
  bool shouldRepaint(covariant _DoctorBackgroundPainter oldDelegate) => false;
}
