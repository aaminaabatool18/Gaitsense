import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class CaregiverHomeScreen extends StatefulWidget {
  const CaregiverHomeScreen({super.key});

  @override
  State<CaregiverHomeScreen> createState() => _CaregiverHomeScreenState();
}

class _CaregiverHomeScreenState extends State<CaregiverHomeScreen> {
  int _index = 0;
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
            return Scaffold(
              backgroundColor: AppColors.background,
              body: Row(
                children: [
                  if (desktop)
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
                          desktop: desktop,
                          onSignOut: _signOut,
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: EdgeInsets.symmetric(
                              horizontal: desktop ? 36 : 18,
                              vertical: desktop ? 30 : 22,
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
              bottomNavigationBar: desktop
                  ? null
                  : NavigationBar(
                      backgroundColor: AppColors.white,
                      indicatorColor: AppColors.tealLight,
                      selectedIndex: _index,
                      onDestinationSelected: _select,
                      destinations: List.generate(
                        _labels.length,
                        (i) => NavigationDestination(
                          icon: Icon(_icons[i]),
                          selectedIcon: Icon(_icons[i], color: AppColors.teal),
                          label: _labels[i],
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
            const _CareCard(
              child: _CareEmpty(
                icon: Icons.people_outline,
                title: 'No linked patients yet',
                description:
                    'Patient information will appear when secure patient linking is available.',
              ),
            ),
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
                color: AppColors.midnight,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CARE OVERVIEW',
                    style: TextStyle(
                      color: Color(0xFF7BD6D0),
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
                const patients = _CareMetric(
                  icon: Icons.people_outline,
                  label: 'Linked patients',
                  value: '0',
                );
                const alerts = _CareMetric(
                  icon: Icons.notifications_none_rounded,
                  label: 'Unread notifications',
                  value: '0',
                );
                return constraints.maxWidth >= 570
                    ? const Row(
                        children: [
                          Expanded(child: patients),
                          SizedBox(width: 14),
                          Expanded(child: alerts),
                        ],
                      )
                    : const Column(
                        children: [patients, SizedBox(height: 12), alerts],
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
    padding: const EdgeInsets.all(23),
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(18),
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
  Widget build(BuildContext context) => _CareCard(
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: AppColors.tealLight,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: AppColors.teal),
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
                  color: AppColors.midnight,
                ),
              ),
              Text(
                label,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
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
              color: AppColors.tealLight,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.teal, size: 27),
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
      color: AppColors.midnight,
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
                    color: Color(0xFF7BD6D0),
                    size: 30,
                  ),
                  SizedBox(width: 11),
                  Text(
                    'GaitSense',
                    style: TextStyle(
                      color: Colors.white,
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
                  color: Color(0xFF91A4B7),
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
                      ? const Color(0xFF35475B)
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
                                ? const Color(0xFF7BD6D0)
                                : const Color(0xFFB8C5D1),
                          ),
                          const SizedBox(width: 14),
                          Text(
                            labels[index],
                            style: TextStyle(
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected
                                  ? Colors.white
                                  : const Color(0xFFB8C5D1),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
            const Spacer(),
            const Divider(color: Color(0xFF35475B)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 15, 20, 8),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: const Color(0xFF35475B),
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'C',
                      style: const TextStyle(
                        color: Color(0xFF7BD6D0),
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
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF91A4B7),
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
                  foregroundColor: const Color(0xFFD5DFE8),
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
        color: AppColors.white,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          if (!desktop) ...[
            const Icon(Icons.monitor_heart_outlined, color: AppColors.teal),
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
