import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/admin_service.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  static const midnight = Color(0xFF253440);
  static const teal = Color(0xFF496F94);
  static const background = Color(0xFFF5F1EB);
  static const secondary = Color(0xFF647581);
  static const border = Color(0xFFE4E1DB);

  final AdminService _service = AdminService();
  final TextEditingController _searchController = TextEditingController();

  late final Stream<List<Map<String, dynamic>>> _users;

  int _selectedIndex = 0;
  String _search = '';

  final List<String> _labels = [
    'Overview',
    'All Users',
    'Patients',
    'Caregivers',
    'Doctors',
    'Settings',
  ];

  final List<IconData> _icons = [
    Icons.dashboard_outlined,
    Icons.people_outline,
    Icons.monitor_heart_outlined,
    Icons.volunteer_activism_outlined,
    Icons.medical_services_outlined,
    Icons.settings_outlined,
  ];

  @override
  void initState() {
    super.initState();
    _users = _service.watchUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String get _selectedRole {
    switch (_selectedIndex) {
      case 2:
        return 'patient';
      case 3:
        return 'caregiver';
      case 4:
        return 'doctor';
      default:
        return 'all';
    }
  }

  void _selectPage(int index) {
    setState(() {
      _selectedIndex = index;
      _search = '';
      _searchController.clear();
    });
  }

  Future<void> _signOut() async {
    await FirebaseAuth.instance.signOut();
  }

  Widget _sidebar() {
    return Container(
      width: 245,
      margin: const EdgeInsets.fromLTRB(14, 14, 0, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDFA),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: border),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 30, 24, 8),
              child: Row(
                children: [
                  Icon(
                    Icons.monitor_heart_outlined,
                    color: Color(0xFF496F94),
                    size: 32,
                  ),
                  SizedBox(width: 10),
                  Text(
                    'GaitSense',
                    style: TextStyle(
                      color: midnight,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 28),
              child: Text(
                'ADMINISTRATION',
                style: TextStyle(
                  color: secondary,
                  fontSize: 11,
                  letterSpacing: 2,
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: _labels.length,
                itemBuilder: (context, index) {
                  final selected = _selectedIndex == index;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Material(
                      color: selected
                          ? const Color(0xFFE4ECF3)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        leading: Icon(
                          _icons[index],
                          color: selected ? teal : secondary,
                        ),
                        title: Text(
                          _labels[index],
                          style: TextStyle(
                            color: selected ? teal : secondary,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                        onTap: () => _selectPage(index),
                      ),
                    ),
                  );
                },
              ),
            ),
            const Divider(color: border),
            const ListTile(
              leading: CircleAvatar(
                backgroundColor: const Color(0xFFE4ECF3),
                child: Icon(
                  Icons.admin_panel_settings_outlined,
                  color: midnight,
                ),
              ),
              title: Text('Administrator', style: TextStyle(color: midnight)),
              subtitle: Text(
                'System administration',
                style: TextStyle(color: secondary, fontSize: 11),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: secondary),
              title: const Text('Sign Out', style: TextStyle(color: secondary)),
              onTap: _signOut,
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _topBar() {
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: const BoxDecoration(color: Colors.transparent),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Administration / ${_labels[_selectedIndex]}',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: secondary, fontSize: 14),
            ),
          ),
          const Icon(Icons.verified_user_outlined, color: teal, size: 20),
          const SizedBox(width: 8),
          const Text(
            'Admin Portal',
            style: TextStyle(color: midnight, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _panel({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDFA),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: border),
      ),
      child: child,
    );
  }

  Widget _heading(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: midnight,
          ),
        ),
        const SizedBox(height: 7),
        Text(subtitle, style: const TextStyle(color: secondary, fontSize: 14)),
      ],
    );
  }

  Widget _statCard(String title, int count, IconData icon) {
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: const Color(0xFFE4ECF3),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: teal, size: 23),
          ),
          const SizedBox(height: 16),
          Text(
            '$count',
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: midnight,
            ),
          ),
          const SizedBox(height: 4),
          Text(title, style: const TextStyle(color: secondary, fontSize: 14)),
        ],
      ),
    );
  }

  Widget _statistics(List<Map<String, dynamic>> users) {
    final stats = _service.calculateStatistics(users);

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 850 ? 4 : 2;
        final width = (constraints.maxWidth - (columns - 1) * 16) / columns;

        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            SizedBox(
              width: width,
              child: _statCard(
                'Total Users',
                stats['total'] ?? 0,
                Icons.people_outline,
              ),
            ),
            SizedBox(
              width: width,
              child: _statCard(
                'Patients',
                stats['patients'] ?? 0,
                Icons.monitor_heart_outlined,
              ),
            ),
            SizedBox(
              width: width,
              child: _statCard(
                'Caregivers',
                stats['caregivers'] ?? 0,
                Icons.volunteer_activism_outlined,
              ),
            ),
            SizedBox(
              width: width,
              child: _statCard(
                'Doctors',
                stats['doctors'] ?? 0,
                Icons.medical_services_outlined,
              ),
            ),
          ],
        );
      },
    );
  }

  String _roleLabel(String role) {
    if (role.isEmpty) return 'Unknown';
    return role[0].toUpperCase() + role.substring(1);
  }

  Color _roleColor(String role) {
    switch (role) {
      case 'patient':
        return teal;
      case 'caregiver':
        return const Color(0xFF526BA8);
      case 'doctor':
        return const Color(0xFF397957);
      case 'admin':
        return const Color(0xFF8156A0);
      default:
        return secondary;
    }
  }

  Widget _roleBadge(String role) {
    final color = _roleColor(role);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withAlpha(22),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _roleLabel(role),
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  String _formatDate(dynamic value) {
    if (value is! Timestamp) return 'Unavailable';

    final date = value.toDate().toLocal();

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  Widget _userRow(Map<String, dynamic> user) {
    final name = (user['fullName'] ?? 'Unnamed user').toString();
    final email = (user['email'] ?? 'Unavailable').toString();
    final role = (user['role'] ?? '').toString();

    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 17),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: const Color(0xFFE4ECF3),
                  foregroundColor: teal,
                  child: Text(initial),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: midnight,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 4,
            child: Text(
              email,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: secondary),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _roleBadge(role),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Text(
              _formatDate(user['createdAt']),
              style: const TextStyle(color: secondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tableHeader() {
    const style = TextStyle(
      color: secondary,
      fontSize: 12,
      fontWeight: FontWeight.w600,
    );

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 15),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: const Row(
        children: [
          Expanded(flex: 3, child: Text('FULL NAME', style: style)),
          SizedBox(width: 12),
          Expanded(flex: 4, child: Text('EMAIL ADDRESS', style: style)),
          SizedBox(width: 12),
          Expanded(flex: 2, child: Text('ROLE', style: style)),
          SizedBox(width: 12),
          Expanded(flex: 2, child: Text('REGISTERED', style: style)),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 48),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.person_search_outlined, size: 44, color: secondary),
            SizedBox(height: 12),
            Text(
              'No users found',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: midnight,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'No registered profiles match this selection.',
              textAlign: TextAlign.center,
              style: TextStyle(color: secondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _userDirectory(List<Map<String, dynamic>> users) {
    final filtered = _service.filterUsers(
      users,
      search: _search,
      role: _selectedRole,
    );

    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _selectedIndex == 0 ? 'Registered Users' : _labels[_selectedIndex],
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: midnight,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${filtered.length} user profiles',
            style: const TextStyle(color: secondary),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: 380,
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() => _search = value);
              },
              decoration: InputDecoration(
                hintText: 'Search by name or email',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _search = '');
                        },
                      ),
                filled: true,
                fillColor: background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            _emptyState()
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth < 650
                    ? 650.0
                    : constraints.maxWidth;

                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: width,
                    child: Column(
                      children: [_tableHeader(), ...filtered.map(_userRow)],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _settings() {
    final user = FirebaseAuth.instance.currentUser;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading('Settings', 'View your administrator account information.'),
        const SizedBox(height: 26),
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Account Information',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: midnight,
                ),
              ),
              const SizedBox(height: 20),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.email_outlined, color: teal),
                title: const Text('Email Address'),
                subtitle: Text(user?.email ?? 'Unavailable'),
              ),
              const Divider(),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.admin_panel_settings_outlined, color: teal),
                title: Text('Account Role'),
                subtitle: Text('Administrator'),
              ),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.verified_user_outlined, color: teal),
                title: const Text('Email Verification'),
                subtitle: Text(
                  user?.emailVerified == true ? 'Verified' : 'Not verified',
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Administrator access is read-only. '
                'Account modifications are not available '
                'in this prototype.',
                style: TextStyle(color: secondary),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: 150,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    backgroundColor: midnight,
                  ),
                  onPressed: _signOut,
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign Out'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _overviewHero() {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF7F4EE), Color(0xFFDCE8F3)],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: border),
      ),
      child: Stack(
        children: [
          const Positioned(
            right: 20,
            top: 8,
            child: Text(
              'ADMIN',
              style: TextStyle(
                fontSize: 65,
                fontWeight: FontWeight.w800,
                color: Color(0x15496F94),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(26),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PLATFORM ADMINISTRATION',
                        style: TextStyle(
                          color: teal,
                          fontSize: 11,
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Your care network at a glance.',
                        style: TextStyle(
                          color: midnight,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Review registered profiles across GaitSense.',
                        style: TextStyle(color: secondary),
                      ),
                      SizedBox(height: 16),
                      Row(
                        children: [
                          Icon(Icons.lock_outline, size: 17, color: teal),
                          SizedBox(width: 8),
                          Text(
                            'Read-only access',
                            style: TextStyle(color: teal),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                const Icon(
                  Icons.admin_panel_settings_outlined,
                  size: 64,
                  color: teal,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _page(List<Map<String, dynamic>> users) {
    if (_selectedIndex == 5) {
      return _settings();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(
          _selectedIndex == 0 ? 'System Overview' : _labels[_selectedIndex],
          _selectedIndex == 0
              ? 'Monitor registered users across the GaitSense platform.'
              : 'Browse and search registered user profiles.',
        ),
        const SizedBox(height: 26),
        if (_selectedIndex == 0) ...[
          _overviewHero(),
          const SizedBox(height: 22),
          _statistics(users),
          const SizedBox(height: 26),
        ],
        _userDirectory(users),
      ],
    );
  }

  Widget _content() {
    if (_selectedIndex == 5) {
      return _settings();
    }

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _users,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _panel(
            child: const Column(
              children: [
                Icon(Icons.error_outline, color: Colors.redAccent, size: 36),
                SizedBox(height: 12),
                Text(
                  'Unable to load registered users.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                SizedBox(height: 6),
                Text(
                  'Check your internet connection and '
                  'administrator permissions.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(60),
            child: Center(child: CircularProgressIndicator(color: teal)),
          );
        }

        return _page(snapshot.data!);
      },
    );
  }

  Widget _desktopRequired() {
    return Scaffold(
      backgroundColor: background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.desktop_windows_outlined, size: 60, color: teal),
              const SizedBox(height: 20),
              const Text(
                'GaitSense Administration',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: midnight,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Please open the administrator portal '
                'in a desktop web browser.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: 180,
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
                  onPressed: _signOut,
                  child: const Text('Sign Out'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: GoogleFonts.plusJakartaSansTextTheme(
          Theme.of(context).textTheme,
        ),
        colorScheme: Theme.of(
          context,
        ).colorScheme.copyWith(primary: teal, secondary: teal),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: teal,
            foregroundColor: Colors.white,
          ),
        ),
      ),
      child: _buildPortal(),
    );
  }

  Widget _buildPortal() {
    if (!kIsWeb) {
      return _desktopRequired();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 900 || constraints.maxHeight < 540) {
          return _desktopRequired();
        }

        return Scaffold(
          backgroundColor: background,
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
            child: Row(
              children: [
                _sidebar(),
                Expanded(
                  child: Column(
                    children: [
                      _topBar(),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(30),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1500),
                              child: _content(),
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
        );
      },
    );
  }
}
