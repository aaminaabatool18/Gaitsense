import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/doctor_link_service.dart';
class _DoctorPalette {
  static const blue = Color(0xFF496F94);
  static const mist = Color(0xFFE4ECF3);
  static const ink = Color(0xFF253440);
  static const muted = Color(0xFF647581);
  static const white = Color(0xFFFFFDFA);
  static const border = Color(0xFFE4E1DB);
  static const error = Color(0xFFB42318);
}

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
                ? 'Send a connection request to ${doctor['fullName']}? Your name will be shared with this doctor. Monitoring records are not shared at this stage.'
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
        _directoryFuture = null;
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

  Widget _connectedProfile(Map<String, dynamic> link) {
    final code = link['doctorCode']?.toString() ?? '';
    final name = link['doctorName']?.toString() ?? 'Your doctor';
    return FutureBuilder<Map<String, dynamic>?>(
      key: ValueKey(code),
      future: _profileFor(code),
      builder: (context, snapshot) {
        final doctor = snapshot.data;
        final specialty = doctor?['specialization']?.toString() ?? 'Not available';
        final hospital = doctor?['hospital']?.toString() ?? 'Not available';
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFF7F4EE), Color(0xFFDCE8F3)]), borderRadius: BorderRadius.circular(28)),
            child: Stack(children: [
              const Positioned(top: 10, left: 12, right: 12, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('CARE TEAM', style: TextStyle(fontSize: 56, fontWeight: FontWeight.w800, color: Color(0x15496F94))))),
              Padding(padding: const EdgeInsets.fromLTRB(18, 46, 12, 0), child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 28), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('YOUR SPECIALIST', style: TextStyle(color: _DoctorPalette.blue, fontSize: 11, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8), Text(name, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: _DoctorPalette.ink)),
                  const SizedBox(height: 8), Text(specialty, style: const TextStyle(color: _DoctorPalette.muted)),
                  const SizedBox(height: 12), Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)), child: Text(code, style: const TextStyle(fontSize: 11))),
                ]))),
                Expanded(child: Column(children: [Image.asset('assets/images/doctor_concept.png', height: 220, fit: BoxFit.contain, alignment: Alignment.bottomCenter, errorBuilder: (_, error, stack) => const Icon(Icons.medical_services_outlined, size: 100, color: _DoctorPalette.blue)), const Text('Illustrative portrait', style: TextStyle(fontSize: 10, color: _DoctorPalette.muted))])),
              ])),
            ]),
          ),
          CustomPaint(size: const Size(double.infinity, 25), painter: _PulseDivider()),
          const SizedBox(height: 10),
          const Center(child: Chip(avatar: Icon(Icons.check_circle_outline, color: Color(0xFF39754C)), label: Text('Connected'), backgroundColor: Color(0xFFE3EEE4))),
          const SizedBox(height: 16),
          const Text('Professional information', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          _card(Column(children: [
            if (snapshot.connectionState == ConnectionState.waiting) const LinearProgressIndicator(color: _DoctorPalette.blue),
            ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.medical_services_outlined, color: _DoctorPalette.blue), title: Text(specialty), subtitle: const Text('Specialization')),
            const Divider(), ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.local_hospital_outlined, color: _DoctorPalette.blue), title: Text(hospital), subtitle: const Text('Hospital')),
            if (snapshot.hasError) const Text('Directory details could not be loaded.'),
          ])),
          const SizedBox(height: 18),
          const Text('Monitoring data sharing is not enabled yet.', style: TextStyle(color: _DoctorPalette.muted)),
          const SizedBox(height: 12),
          OutlinedButton.icon(onPressed: _busy ? null : () => _changeConnection(status: 'accepted'), icon: const Icon(Icons.link_off), label: const Text('Disconnect doctor'), style: OutlinedButton.styleFrom(foregroundColor: _DoctorPalette.error, side: const BorderSide(color: Color(0xFFD9A6A6)), minimumSize: const Size(0, 48), shape: const StadiumBorder())),
          const SizedBox(height: 20),
          _card(const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Doctor feedback', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)), SizedBox(height: 8), Text('Doctor feedback is not enabled yet.')])),
        ]);
      },
    );
  }

  String? _profileCode;
  Future<Map<String, dynamic>?>? _directoryProfile;
  Future<Map<String, dynamic>?> _profileFor(String code) {
    if (_directoryProfile == null || _profileCode != code) {
      _profileCode = code;
      _directoryProfile = _service.findDoctor(code);
    }
    return _directoryProfile!;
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
              color: _DoctorPalette.muted,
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
                backgroundColor: _DoctorPalette.mist,
                child: Icon(
                  accepted
                      ? Icons.check_circle_outline
                      : pending
                      ? Icons.schedule
                      : Icons.person_add_alt_1_outlined,
                  color: _DoctorPalette.blue,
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
                        color: _DoctorPalette.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      link == null
                          ? 'Find your doctor using the directory below.'
                          : '${link['doctorName']} · ${link['doctorCode']}',
                      style: const TextStyle(color: _DoctorPalette.muted),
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

  Future<List<Map<String, dynamic>>>? _directoryFuture;

  Widget _availableDoctors() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _directoryFuture ??= _service.listAvailableDoctors(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: _DoctorPalette.blue));
        }
        if (snapshot.hasError) {
          return _card(Column(children: [
            const Text('Unable to load available doctors.'),
            TextButton(onPressed: () => setState(() => _directoryFuture = null), child: const Text('Retry')),
          ]));
        }
        final doctors = snapshot.data ?? [];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Expanded(child: Text('Available doctors', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _DoctorPalette.ink))),
            IconButton(tooltip: 'Refresh directory', onPressed: _busy ? null : () => setState(() => _directoryFuture = null), icon: const Icon(Icons.refresh, color: _DoctorPalette.blue)),
          ]),
          const SizedBox(height: 8),
          Text('Showing ${doctors.length} active doctor(s), up to 20. Search to find a specific doctor.', style: const TextStyle(color: _DoctorPalette.muted, fontSize: 12)),
          const SizedBox(height: 12),
          if (doctors.isEmpty) _card(const Text('No active doctors available.')),
          for (final doctor in doctors) ...[
            _doctorCard(doctor),
            const SizedBox(height: 12),
          ],
        ]);
      },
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

    if (query.isEmpty) {
      setState(() {
        _hasSearched = false;
        _error = null;
        _doctors = [];
        _directoryFuture = null;
      });
      return;
    }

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
        color: _DoctorPalette.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _DoctorPalette.border),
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
                backgroundColor: _DoctorPalette.mist,
                child: Icon(
                  Icons.medical_services_outlined,
                  color: _DoctorPalette.blue,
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
                        color: _DoctorPalette.ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    if (specialty.isNotEmpty) Text(specialty),
                    if (hospital.isNotEmpty)
                      Text(
                        hospital,
                        style: const TextStyle(color: _DoctorPalette.muted),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      id,
                      style: const TextStyle(
                        color: _DoctorPalette.blue,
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
                backgroundColor: _DoctorPalette.blue,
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
            child: CircularProgressIndicator(color: _DoctorPalette.blue),
          );
        }
        final link = snapshot.data!.data();
        return _buildContent(link);
      },
    );
  }

  Widget _buildContent(Map<String, dynamic>? link) {
    if (link != null && link['status'] == 'accepted') return _connectedProfile(link);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'YOUR CARE NETWORK',
          style: TextStyle(
            color: _DoctorPalette.blue,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.6,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'My Doctor',
          style: TextStyle(
            color: _DoctorPalette.ink,
            fontSize: 29,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Find your doctor within the GaitSense network.',
          style: TextStyle(color: _DoctorPalette.muted),
        ),
        const SizedBox(height: 24),

        // Introduction card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(25),
          decoration: BoxDecoration(
            color: const Color(0xFF496F94),
            borderRadius: BorderRadius.circular(28),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.monitor_heart_outlined,
                color: Color(0xFFE4ECF3),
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
                  color: Colors.white,
                  height: 1.5,
                  fontSize: 13,
                ),
              ),
              SizedBox(height: 20),
              Row(
                children: [
                  Icon(
                    Icons.shield_outlined,
                    color: Color(0xFFE4ECF3),
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Consent-based care',
                      style: TextStyle(
                        color: Color(0xFFE4ECF3),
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
                    color: _DoctorPalette.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'Doctor feedback is not enabled yet.',
                  style: TextStyle(color: _DoctorPalette.muted),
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
              color: _DoctorPalette.ink,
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
                    suffixIcon: IconButton(
                      tooltip: 'Show all available doctors',
                      onPressed: _loading || _busy ? null : () {
                        _searchController.clear();
                        _searchDoctors();
                      },
                      icon: const Icon(Icons.clear),
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: _DoctorPalette.blue,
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
                    color: _DoctorPalette.muted,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _loading ? null : _searchDoctors,
                  style: FilledButton.styleFrom(
                    backgroundColor: _DoctorPalette.blue,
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
                child: CircularProgressIndicator(color: _DoctorPalette.blue),
              ),
            )
          else if (_error != null)
            _card(Text(_error!, style: const TextStyle(color: _DoctorPalette.error)))
          else if (_hasSearched && _doctors.isEmpty)
            _card(
              const Column(
                children: [
                  Icon(
                    Icons.search_off_rounded,
                    size: 36,
                    color: _DoctorPalette.blue,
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
                    style: TextStyle(color: _DoctorPalette.muted),
                  ),
                ],
              ),
            )
          else if (!_hasSearched)
            _availableDoctors()
          else if (_doctors.isNotEmpty) ...[
            Text(
              '${_doctors.length} matching doctor(s)',
              style: const TextStyle(
                color: _DoctorPalette.muted,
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
            Icon(Icons.lock_outline, color: _DoctorPalette.blue, size: 16),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                'Searching does not grant access to your records.',
                style: TextStyle(color: _DoctorPalette.muted, fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _PulseDivider extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(0, size.height / 2);
    for (var i = 0; i < 4; i++) {
      final x = size.width * i / 4;
      final w = size.width / 4;
      path.lineTo(x + w * .3, size.height / 2);
      path.lineTo(x + w * .42, size.height * .2);
      path.lineTo(x + w * .53, size.height * .85);
      path.lineTo(x + w * .64, size.height / 2);
      path.lineTo(x + w, size.height / 2);
    }
    canvas.drawPath(path, Paint()..color = const Color(0xFFB8CDDF)..style = PaintingStyle.stroke..strokeWidth = 1.5);
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
