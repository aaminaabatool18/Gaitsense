import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/doctor_link_service.dart';
import '../theme/app_theme.dart';

class MyDoctorScreen extends StatefulWidget {
  const MyDoctorScreen({super.key});

  @override
  State<MyDoctorScreen> createState() => _MyDoctorScreenState();
}

class _MyDoctorScreenState extends State<MyDoctorScreen> {
  final DoctorLinkService _service = DoctorLinkService();
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _doctors = [];

  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _connectionStream;
  bool _busy = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _connectionStream = _service.watchMyConnection();
  }

  Future<void> _changeConnection({
    Map<String, dynamic>? doctor,
    String? status,
  }) async {
    if (_busy) return;
    final sending = doctor != null;
    final action = sending
        ? 'Send request'
        : status == 'accepted'
        ? 'Disconnect'
        : status == 'pending'
        ? 'Cancel request'
        : 'Clear request';
    setState(() => _busy = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(action),
          content: Text(
            sending
                ? 'Send a connection request to ${doctor!['fullName']}? Your name will be shared with this doctor. Monitoring records are not shared at this stage.'
                : 'Are you sure you want to ${action.toLowerCase()}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Go back'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      if (doctor != null) {
        await _service.sendConnectionRequest(doctor);
      } else {
        await _service.removeConnection();
      }
      if (!mounted) return;
      setState(() {
        _doctors = [];
        _hasSearched = false;
        _error = null;
        _searchController.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            sending ? 'Connection request sent.' : 'Connection removed.',
          ),
        ),
      );
    } catch (e) {
      debugPrint('Connection action failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to complete this action. Check your connection and try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _connectionCard(Map<String, dynamic>? link) {
    final status = link?['status'];
    final accepted = status == 'accepted';
    final pending = status == 'pending';
    final title = link == null
        ? 'No doctor connected'
        : accepted
        ? 'Connected doctor'
        : pending
        ? 'Request pending'
        : 'Request declined';
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'YOUR CARE TEAM',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.tealLight,
                child: Icon(
                  accepted
                      ? Icons.check_circle_outline
                      : pending
                      ? Icons.schedule
                      : Icons.person_add_alt_1_outlined,
                  color: AppColors.teal,
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.midnight,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      link == null
                          ? 'Find your doctor using the directory below.'
                          : '${link['doctorName']} · ${link['doctorCode']}',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (link != null) ...[
            const SizedBox(height: 16),
            Text(
              accepted
                  ? 'Your doctor has accepted your connection. Monitoring data sharing is not enabled yet.'
                  : pending
                  ? 'Waiting for your doctor to respond.'
                  : 'Clear this request to search for another doctor.',
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _changeConnection(status: status?.toString()),
              child: Text(
                accepted
                    ? 'Disconnect doctor'
                    : pending
                    ? 'Cancel request'
                    : 'Clear request',
              ),
            ),
          ],
        ],
      ),
    );
  }

  bool _hasSearched = false;
  String? _error;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _searchDoctors() async {
    if (_loading) return;

    final query = _searchController.text.trim();

    if (query.length < 2) {
      setState(() {
        _error = 'Please enter at least two characters.';
        _doctors = [];
        _hasSearched = false;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _hasSearched = true;
      _doctors = [];
    });

    try {
      List<Map<String, dynamic>> results;

      if (query.toUpperCase().startsWith('GS-DR-')) {
        final doctor = await _service.findDoctor(query);
        results = doctor == null ? [] : [doctor];
      } else {
        results = await _service.searchDoctors(query);
      }

      if (!mounted) return;

      setState(() {
        _doctors = results;
      });
    } on FirebaseException catch (e) {
      if (!mounted) return;

      debugPrint('Doctor search: ${e.code}: ${e.message}');

      setState(() {
        if (e.code == 'failed-precondition') {
          _error =
              'Doctor search is not configured yet. '
              'Please contact the administrator.';
        } else if (e.code == 'permission-denied') {
          _error = 'The doctor is unavailable or access was denied.';
        } else if (e.code == 'unavailable') {
          _error = 'Unable to connect. Check your internet connection.';
        } else {
          _error = 'Unable to search for doctors. Please try again.';
        }
      });
    } on ArgumentError {
      if (!mounted) return;

      setState(() {
        _error = 'Please enter a valid Doctor ID.';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = 'Something went wrong. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Widget _card(Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }

  Widget _doctorCard(Map<String, dynamic> doctor) {
    final name = doctor['fullName']?.toString() ?? '';
    final specialty = doctor['specialization']?.toString() ?? '';
    final hospital = doctor['hospital']?.toString() ?? '';
    final id = doctor['doctorId']?.toString() ?? '';

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CircleAvatar(
                radius: 27,
                backgroundColor: AppColors.tealLight,
                child: Icon(
                  Icons.medical_services_outlined,
                  color: AppColors.teal,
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
                        color: AppColors.midnight,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    if (specialty.isNotEmpty) Text(specialty),
                    if (hospital.isNotEmpty)
                      Text(
                        hospital,
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      id,
                      style: const TextStyle(
                        color: AppColors.teal,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _busy ? null : () => _changeConnection(doctor: doctor),
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: Text(_busy ? 'Please wait...' : 'Send connection request'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.teal,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _connectionStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _card(
            const Text(
              'Unable to load your doctor connection. Please reopen this page and try again.',
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.teal),
          );
        }
        final link = snapshot.data!.data();
        return _buildContent(link);
      },
    );
  }

  Widget _buildContent(Map<String, dynamic>? link) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'YOUR CARE NETWORK',
          style: TextStyle(
            color: AppColors.teal,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.6,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'My Doctor',
          style: TextStyle(
            color: AppColors.midnight,
            fontSize: 29,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Find your doctor within the GaitSense network.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 24),

        // Introduction card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(25),
          decoration: BoxDecoration(
            color: AppColors.midnight,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.monitor_heart_outlined,
                color: Color(0xFF7BD6D0),
                size: 32,
              ),
              SizedBox(height: 20),
              Text(
                'Care that stays connected.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 10),
              Text(
                'Find your doctor in the GaitSense directory. '
                'Searching does not share your monitoring records.',
                style: TextStyle(
                  color: Color(0xFFC3D0DB),
                  height: 1.5,
                  fontSize: 13,
                ),
              ),
              SizedBox(height: 20),
              Row(
                children: [
                  Icon(
                    Icons.shield_outlined,
                    color: Color(0xFF7BD6D0),
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Consent-based care',
                      style: TextStyle(
                        color: Color(0xFF7BD6D0),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        _connectionCard(link),
        if (link?['status'] == 'accepted') ...[
          const SizedBox(height: 20),
          _card(
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Doctor feedback',
                  style: TextStyle(
                    color: AppColors.midnight,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'Doctor feedback is not enabled yet.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
        if (link == null) ...[
          const SizedBox(height: 28),
          const Text(
            'Find your doctor',
            style: TextStyle(
              color: AppColors.midnight,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),

          // Search section
          _card(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _searchController,
                  enabled: !_loading,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _searchDoctors(),
                  decoration: InputDecoration(
                    hintText: 'Name or Doctor ID',
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppColors.teal,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Example: Dr Ahmed or GS-DR-0001',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _loading ? null : _searchDoctors,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.teal,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  icon: const Icon(Icons.search_rounded),
                  label: Text(_loading ? 'Searching...' : 'Search doctors'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(color: AppColors.teal),
              ),
            )
          else if (_error != null)
            _card(Text(_error!, style: const TextStyle(color: AppColors.error)))
          else if (_hasSearched && _doctors.isEmpty)
            _card(
              const Column(
                children: [
                  Icon(
                    Icons.search_off_rounded,
                    size: 36,
                    color: AppColors.teal,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'No doctors found',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Try another name or check the Doctor ID.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            )
          else if (_doctors.isNotEmpty) ...[
            Text(
              '${_doctors.length} matching doctor(s)',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            for (final doctor in _doctors) ...[
              _doctorCard(doctor),
              const SizedBox(height: 12),
            ],
          ],
        ],
        const SizedBox(height: 16),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_outline, color: AppColors.teal, size: 16),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                'Searching does not grant access to your records.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}
