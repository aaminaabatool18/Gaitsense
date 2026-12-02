import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import '../services/caregiver_link_service.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class CaregiverHomeScreen extends StatefulWidget {
  const CaregiverHomeScreen({super.key});

  @override
  State<CaregiverHomeScreen> createState() => _CaregiverHomeScreenState();
}

class _CaregiverHomeScreenState extends State<CaregiverHomeScreen> {
  int _index = 0;
  final _service = CaregiverLinkService();
  final _code = TextEditingController();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _connections;
  bool _sending = false;
  final Set<String> _busy = {};

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _send() async {
    if (_sending) return;
    final token = _code.text.trim();
    if (!RegExp(r'^[a-f0-9]{32}$').hasMatch(token)) {
      _message('Enter a valid GaitSense invitation code.');
      return;
    }
    setState(() => _sending = true);
    try {
      await _service.sendConnectionRequest(token);
      if (!mounted) return;
      _code.clear();
      _message('Request sent. Wait for patient approval.');
    } on FirebaseException catch (error) {
      _message(
        error.code == 'permission-denied'
            ? 'Invitation unavailable, expired, already used, or connection already exists.'
            : 'Unable to send request. Firebase error: ${error.code}',
      );
    } catch (_) {
      _message('Unable to send request. Check the invitation and try again.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _scan() async {
    final token = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const _InvitationScanner()),
    );
    if (!mounted || token == null) return;
    _code.text = token;
  }

  Future<void> _remove(String id) async {
    if (_busy.contains(id)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove connection?'),
        content: const Text(
          'This will remove the request or patient connection.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _busy.add(id));
    try {
      await _service.removeConnection(id);
      _message('Connection removed.');
    } catch (_) {
      _message('Unable to remove connection.');
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Widget _patientConnections() =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _connections,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Text('Unable to load connections.');
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return const _CareCard(
              child: _CareEmpty(
                icon: Icons.people_outline,
                title: 'No linked patients yet',
                description:
                    'Use a patient invitation to send a connection request.',
              ),
            );
          }
          return Column(
            children: docs.map((doc) {
              final data = doc.data();
              final status = data['status'];
              final label = status == 'accepted'
                  ? 'Connected'
                  : status == 'pending'
                  ? 'Awaiting approval'
                  : status == 'declined'
                  ? 'Declined'
                  : 'Unknown status';
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _CareCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.person_outline,
                          color: _CarePalette.blue,
                        ),
                        title: Text(
                          data['patientName']?.toString() ?? 'Patient',
                        ),
                        subtitle: Text(label),
                      ),
                      OutlinedButton(
                        onPressed: _busy.contains(doc.id)
                            ? null
                            : () => _remove(doc.id),
                        child: Text(
                          status == 'accepted'
                              ? 'Disconnect'
                              : status == 'pending'
                              ? 'Cancel request'
                              : 'Remove request',
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        },
      );

  late Future<Map<String, dynamic>?> _profile;
  static const _labels = ['Overview', 'Patients', 'Alerts', 'Profile'];
  static const _icons = [
    Icons.dashboard_outlined,
    Icons.people_outline,
    Icons.notifications_none_rounded,
    Icons.person_outline_rounded,
  ];

  @override
  void initState() {
    super.initState();
    _profile = _loadProfile();
    _connections = _service.watchMyConnections();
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

  void _select(int index) => setState(() => _index = index);
  Future<void> _signOut() async => FirebaseAuth.instance.signOut();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _profile,
      builder: (context, snapshot) {
        final data = snapshot.data;
        final rawName = data?['fullName'];
        final name = rawName is String && rawName.trim().isNotEmpty
            ? rawName.trim()
            : 'Caregiver';
        final email = FirebaseAuth.instance.currentUser?.email ?? '';
        return LayoutBuilder(
          builder: (context, constraints) {
            final desktop = constraints.maxWidth >= 850;
            return Theme(
              data: Theme.of(context).copyWith(
                colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: _CarePalette.blue,
                  secondary: _CarePalette.blue,
                ),
                filledButtonTheme: FilledButtonThemeData(
                  style: FilledButton.styleFrom(
                    backgroundColor: _CarePalette.blue,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                textButtonTheme: TextButtonThemeData(
                  style: TextButton.styleFrom(
                    foregroundColor: _CarePalette.blue,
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
                              selectedIndex: _index,
                              name: name,
                              email: email,
                              onSelect: (index) {
                                _select(index);
                              },
                              onSignOut: _signOut,
                            ),
                          Expanded(
                            child: Column(
                              children: [
                                _TopBar(
                                  title: _labels[_index],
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
                            children: List.generate(_labels.length, (index) {
                              final selected = index == _index;
                              return Expanded(
                                flex: selected ? 2 : 1,
                                child: Tooltip(
                                  message: _labels[index],
                                  child: Material(
                                    color: selected
                                        ? _CarePalette.blue
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(30),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(30),
                                      onTap: () =>
                                          setState(() => _index = index),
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
                                                    : _labels[index],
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

  Widget _page(
    String name,
    String email,
    AsyncSnapshot<Map<String, dynamic>?> snapshot,
  ) {
    switch (_index) {
      case 1:
        return _section(
          'Linked patients',
          'View the patients assigned to your care.',
          [
            _CareCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Connect with a patient',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.midnight,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Scan a patient QR code or paste their invitation code.',
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _sending ? null : _scan,
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('Scan QR code'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _code,
                    enabled: !_sending,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(
                      labelText: 'Invitation code',
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 50),
                    ),
                    onPressed: _sending ? null : _send,
                    child: Text(
                      _sending ? 'Sending...' : 'Send connection request',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            _patientConnections(),
          ],
        );
      case 2:
        return _section(
          'Notifications',
          'Review monitoring alerts from linked patients.',
          [
            const _CareCard(
              child: _CareEmpty(
                icon: Icons.notifications_none_rounded,
                title: 'No notifications available',
                description:
                    'Notifications are not active yet. Alerts will appear after monitoring and notification services are connected.',
              ),
            ),
          ],
        );
      case 3:
        final data = snapshot.data;
        final created = data?['createdAt'];
        final date = created is Timestamp ? created.toDate().toLocal() : null;
        return _section('My profile', 'Your GaitSense account information.', [
          _CareCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (snapshot.connectionState == ConnectionState.waiting)
                  const LinearProgressIndicator()
                else if (snapshot.hasError || data == null) ...[
                  const Text(
                    'Could not load your profile.',
                    style: TextStyle(color: AppColors.error),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _profile = _loadProfile()),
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
        return _section(
          'Welcome back, $name',
          'Monitor and support the people in your care.',
          [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(25),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF23445F), Color(0xFF527CA0)],
                ),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CARE OVERVIEW',
                    style: TextStyle(
                      color: Color(0xFFE4ECF3),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Patient monitoring is not active yet',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Monitoring information will become available after patient linking and wearable integration.',
                    style: TextStyle(color: Color(0xFFC3D0DB), height: 1.5),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: () => _select(1),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('View patients'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            LayoutBuilder(
              builder: (context, constraints) {
                final patients =
                    StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: _connections,
                      builder: (context, snapshot) => _CareMetric(
                        icon: Icons.people_outline,
                        label: 'Linked patients',
                        value: snapshot.hasError || !snapshot.hasData
                            ? '—'
                            : snapshot.data!.docs
                                  .where(
                                    (doc) => doc.data()['status'] == 'accepted',
                                  )
                                  .length
                                  .toString(),
                      ),
                    );
                const alerts = _CareMetric(
                  icon: Icons.notifications_none_rounded,
                  label: 'Notifications',
                  value: '—',
                );
                return constraints.maxWidth >= 340
                    ? Row(
                        children: [
                          Expanded(child: patients),
                          const SizedBox(width: 14),
                          const Expanded(child: alerts),
                        ],
                      )
                    : Column(
                        children: [
                          patients,
                          const SizedBox(height: 12),
                          alerts,
                        ],
                      );
              },
            ),
            const SizedBox(height: 24),
            _CareCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Recent movement events',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.midnight,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _select(2),
                        child: const Text('View alerts'),
                      ),
                    ],
                  ),
                  const _CareEmpty(
                    icon: Icons.directions_walk_rounded,
                    title: 'No monitoring records available',
                    description:
                        'Movement events from linked patients will appear here when monitoring is active.',
                  ),
                ],
              ),
            ),
          ],
        );
    }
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
              color: AppColors.midnight,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const TextStyle(color: AppColors.textSecondary),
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
          style: const TextStyle(color: AppColors.textSecondary),
        ),
      ),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: const TextStyle(
            color: AppColors.midnight,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ],
  );
}

class _CareCard extends StatelessWidget {
  final Widget child;
  const _CareCard({required this.child});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: AppColors.border),
    ),
    child: child,
  );
}

class _CareMetric extends StatelessWidget {
  final IconData icon;
  final String label, value;
  const _CareMetric({
    required this.icon,
    required this.label,
    required this.value,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
    decoration: BoxDecoration(
      color: _CarePalette.mist,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      children: [
        Icon(icon, color: _CarePalette.blue, size: 24),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AppColors.midnight,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: AppColors.midnight),
        ),
      ],
    ),
  );
}

class _CareEmpty extends StatelessWidget {
  final IconData icon;
  final String title, description;
  const _CareEmpty({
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
              color: _CarePalette.mist,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: _CarePalette.blue, size: 27),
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
            style: const TextStyle(color: AppColors.textSecondary, height: 1.5),
          ),
        ],
      ),
    ),
  );
}

class _InvitationScanner extends StatefulWidget {
  const _InvitationScanner();
  @override
  State<_InvitationScanner> createState() => _InvitationScannerState();
}

class _InvitationScannerState extends State<_InvitationScanner> {
  bool _found = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scan patient QR code')),
    body: Column(
      children: [
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Point the camera at the patient invitation. If the camera is unavailable, go back and paste the code.',
          ),
        ),
        Expanded(
          child: MobileScanner(
            onDetect: (capture) {
              if (_found || !mounted) return;
              for (final barcode in capture.barcodes) {
                final value = barcode.rawValue?.trim();
                if (value != null &&
                    RegExp(r'^[a-f0-9]{32}$').hasMatch(value)) {
                  _found = true;
                  Navigator.of(context).pop(value);
                  return;
                }
              }
            },
          ),
        ),
      ],
    ),
  );
}

class _CarePalette {
  static const blue = Color(0xFF496F94);
  static const mist = Color(0xFFE4ECF3);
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
    const labels = ['Overview', 'Patients', 'Alerts', 'Profile'];
    const icons = [
      Icons.dashboard_outlined,
      Icons.people_outline,
      Icons.notifications_none_rounded,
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
                'CAREGIVER WORKSPACE',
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
                      color: selected ? _CarePalette.mist : Colors.transparent,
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
                                    ? _CarePalette.blue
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
                    backgroundColor: _CarePalette.mist,
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'C',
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
                style: TextButton.styleFrom(foregroundColor: _CarePalette.blue),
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
            const Icon(Icons.monitor_heart_outlined, color: _CarePalette.blue),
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
              'CAREGIVER PORTAL',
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
