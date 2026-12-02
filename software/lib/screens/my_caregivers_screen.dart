import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../services/caregiver_link_service.dart';
import '../theme/app_theme.dart';

class MyCaregiversScreen extends StatefulWidget {
  const MyCaregiversScreen({super.key});

  @override
  State<MyCaregiversScreen> createState() => _MyCaregiversScreenState();
}

class _MyCaregiversScreenState extends State<MyCaregiversScreen> {
  final CaregiverLinkService _service = CaregiverLinkService();

  late final Stream<QuerySnapshot<Map<String, dynamic>>> _requests;

  late final Stream<QuerySnapshot<Map<String, dynamic>>> _connections;

  String? _token;
  Timer? _timer;

  int _secondsRemaining = 0;
  bool _generating = false;

  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();

    _requests = _service.watchIncomingRequests();
    _connections = _service.watchConnectedCaregivers();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _generateInvitation() async {
    setState(() => _generating = true);

    try {
      final previousToken = _token;

      if (previousToken != null) {
        await _service.cancelInvitation(previousToken);
      }

      final token = await _service.generateInvitation();

      if (!mounted) return;

      _timer?.cancel();

      final expiresAt = DateTime.now().add(const Duration(minutes: 5));

      setState(() {
        _token = token;
        _secondsRemaining = 300;
      });

      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        final remaining = expiresAt.difference(DateTime.now()).inSeconds;

        setState(() {
          _secondsRemaining = remaining > 0 ? remaining : 0;
        });

        if (_secondsRemaining == 0) {
          timer.cancel();
        }
      });
    } catch (error) {
      _showMessage('Could not generate invitation: $error');
    } finally {
      if (mounted) {
        setState(() => _generating = false);
      }
    }
  }

  Future<void> _cancelInvitation() async {
    final token = _token;

    if (token == null) return;

    setState(() => _generating = true);

    try {
      await _service.cancelInvitation(token);

      _timer?.cancel();

      if (!mounted) return;

      setState(() {
        _token = null;
        _secondsRemaining = 0;
      });

      _showMessage('Invitation cancelled.');
    } catch (error) {
      _showMessage('Could not cancel invitation: $error');
    } finally {
      if (mounted) {
        setState(() => _generating = false);
      }
    }
  }

  Future<void> _respond(String connectionId, bool accept) async {
    if (_busy.contains(connectionId)) return;

    setState(() => _busy.add(connectionId));

    try {
      if (accept) {
        await _service.acceptRequest(connectionId);
      } else {
        await _service.declineRequest(connectionId);
      }

      _showMessage(
        accept
            ? 'Caregiver connected successfully.'
            : 'Connection request declined.',
      );
    } catch (error) {
      _showMessage('Unable to respond: $error');
    } finally {
      if (mounted) {
        setState(() => _busy.remove(connectionId));
      }
    }
  }

  Future<void> _disconnect(String connectionId, String caregiverName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Disconnect caregiver?'),
          content: Text('Remove your connection with $caregiverName?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Disconnect'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busy.add(connectionId));

    try {
      await _service.removeConnection(connectionId);

      _showMessage('Caregiver disconnected.');
    } catch (error) {
      _showMessage('Unable to disconnect: $error');
    } finally {
      if (mounted) {
        setState(() => _busy.remove(connectionId));
      }
    }
  }

  String get _formattedTime {
    final minutes = _secondsRemaining ~/ 60;
    final seconds = _secondsRemaining % 60;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  Widget _card(Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: AppColors.midnight,
        ),
      ),
    );
  }

  Widget _emptyState(IconData icon, String title, String description) {
    return _card(
      Column(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: AppColors.tealLight,
            child: Icon(icon, color: AppColors.teal),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.midnight,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _invitationCard() {
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.tealLight,
                child: Icon(Icons.qr_code_rounded, color: AppColors.teal),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Invite a caregiver',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.midnight,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Generate a temporary QR code for your '
            'family member or caregiver to scan.',
          ),
          const SizedBox(height: 20),

          if (_token != null)
            StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: _service.watchInvitation(_token!),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text('Unable to check invitation status.');
                }

                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final data = snapshot.data!.data();

                if (data == null) {
                  return const Text(
                    'Invitation is no longer available.',
                    textAlign: TextAlign.center,
                  );
                }

                if (data['used'] == true) {
                  return const Column(
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        size: 48,
                        color: AppColors.teal,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Invitation redeemed',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.teal,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Review the incoming request below.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  );
                }

                if (_secondsRemaining == 0) {
                  return const Text(
                    'Invitation expired. Generate a new one.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.error),
                  );
                }

                return Column(
                  children: [
                    QrImageView(
                      data: _token!,
                      version: QrVersions.auto,
                      size: 200,
                      backgroundColor: Colors.white,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Expires in $_formattedTime',
                      style: const TextStyle(
                        color: AppColors.teal,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: _token!));

                        _showMessage('Invitation code copied.');
                      },
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Copy invitation code'),
                    ),
                  ],
                );
              },
            ),

          const SizedBox(height: 16),

          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
            onPressed: _generating ? null : _generateInvitation,
            icon: const Icon(Icons.qr_code_rounded),
            label: Text(
              _generating
                  ? 'Please wait...'
                  : _token == null
                  ? 'Generate QR code'
                  : 'Generate new QR code',
            ),
          ),

          if (_token != null)
            TextButton(
              onPressed: _generating ? null : _cancelInvitation,
              child: const Text('Cancel invitation'),
            ),
        ],
      ),
    );
  }

  Widget _requestCard(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();

    final name = data['caregiverName']?.toString() ?? 'Caregiver';

    final busy = _busy.contains(doc.id);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: AppColors.tealLight,
                child: Icon(Icons.person_outline, color: AppColors.teal),
              ),
              title: Text(
                name,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.midnight,
                ),
              ),
              subtitle: const Text('Requesting caregiver access'),
            ),
            const SizedBox(height: 12),

            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
              onPressed: busy ? null : () => _respond(doc.id, true),
              child: Text(busy ? 'Processing...' : 'Accept request'),
            ),

            const SizedBox(height: 8),

            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
              onPressed: busy ? null : () => _respond(doc.id, false),
              child: const Text('Decline'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _connectedCard(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();

    final name = data['caregiverName']?.toString() ?? 'Caregiver';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: AppColors.tealLight,
                child: Icon(Icons.favorite_outline, color: AppColors.teal),
              ),
              title: Text(
                name,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.midnight,
                ),
              ),
              subtitle: const Text(
                'Connected caregiver',
                style: TextStyle(color: AppColors.teal),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 46),
                foregroundColor: AppColors.error,
              ),
              onPressed: _busy.contains(doc.id)
                  ? null
                  : () => _disconnect(doc.id, name),
              child: const Text('Disconnect'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _connectionList({
    required Stream<QuerySnapshot<Map<String, dynamic>>> stream,
    required bool pending,
  }) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _card(
            Text(
              'Unable to load caregivers: ${snapshot.error}',
              style: const TextStyle(color: AppColors.error),
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final documents = snapshot.data!.docs;

        if (documents.isEmpty) {
          return pending
              ? _emptyState(
                  Icons.notifications_none_rounded,
                  'No pending requests',
                  'New caregiver requests will appear here.',
                )
              : _emptyState(
                  Icons.people_outline_rounded,
                  'No connected caregivers',
                  'Invite someone you trust using your QR code.',
                );
        }

        return Column(
          children: documents.map((doc) {
            return pending ? _requestCard(doc) : _connectedCard(doc);
          }).toList(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'My Caregivers',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: AppColors.midnight,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Manage the people connected to your care.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 24),

        _invitationCard(),

        _sectionTitle('Incoming requests'),

        _connectionList(stream: _requests, pending: true),

        _sectionTitle('Connected caregivers'),

        _connectionList(stream: _connections, pending: false),

        const SizedBox(height: 24),
      ],
    );
  }
}
