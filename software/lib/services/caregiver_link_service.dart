import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class CaregiverLinkService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _invites =>
      _firestore.collection('caregiverInvites');

  CollectionReference<Map<String, dynamic>> get _links =>
      _firestore.collection('caregiverPatientLinks');

  String get _currentUid {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('User is not signed in.');
    }

    return user.uid;
  }

  // Retrieve the signed-in user's profile.
  Future<Map<String, dynamic>> _getProfile() async {
    final snapshot = await _firestore
        .collection('users')
        .doc(_currentUid)
        .get(const GetOptions(source: Source.server));

    final data = snapshot.data();

    if (data == null) {
      throw StateError('User profile not found.');
    }

    return data;
  }

  // Generate a secure random invitation token.
  String _generateToken() {
    final random = Random.secure();

    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  // Patient generates a temporary QR invitation.
  Future<String> generateInvitation() async {
    final profile = await _getProfile();

    if (profile['role'] != 'patient') {
      throw StateError('Only patients can generate invitations.');
    }

    final token = _generateToken();

    final expiresAt = Timestamp.fromDate(
      DateTime.now().add(const Duration(minutes: 5)),
    );

    await _invites.doc(token).set({
      'patientId': _currentUid,
      'patientName': profile['fullName'],
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': expiresAt,
      'used': false,
    });

    return token;
  }

  // Patient cancels an invitation.
  Future<void> cancelInvitation(String token) async {
    await _invites.doc(token).delete();
  }

  // Observe invitation status.
  Stream<DocumentSnapshot<Map<String, dynamic>>> watchInvitation(String token) {
    return _invites.doc(token).snapshots();
  }

  // Caregiver scans QR code and sends a request.
  Future<void> sendConnectionRequest(String scannedToken) async {
    final token = scannedToken.trim();

    if (!RegExp(r'^[a-f0-9]{32}$').hasMatch(token)) {
      throw ArgumentError('Invalid GaitSense QR code.');
    }

    final profile = await _getProfile();

    if (profile['role'] != 'caregiver') {
      throw StateError('Only caregivers can send connection requests.');
    }

    final invitationRef = _invites.doc(token);

    final invitationSnapshot = await invitationRef.get(
      const GetOptions(source: Source.server),
    );

    final invitation = invitationSnapshot.data();

    if (invitation == null) {
      throw StateError('Invitation not found.');
    }

    if (invitation['used'] == true) {
      throw StateError('Invitation has already been used.');
    }

    final expiresAt = invitation['expiresAt'] as Timestamp;

    if (expiresAt.toDate().isBefore(DateTime.now())) {
      throw StateError('Invitation has expired.');
    }

    final patientId = invitation['patientId'] as String;
    final caregiverId = _currentUid;

    final connectionId = '${patientId}_$caregiverId';

    final connectionRef = _links.doc(connectionId);

    // Both writes must succeed together.
    final batch = _firestore.batch();

    batch.set(connectionRef, {
      'patientId': patientId,
      'patientName': invitation['patientName'],
      'caregiverId': caregiverId,
      'caregiverName': profile['fullName'],
      'invitationToken': token,
      'status': 'pending',
      'requestedAt': FieldValue.serverTimestamp(),
      'respondedAt': null,
    });

    batch.update(invitationRef, {'used': true});

    await batch.commit();
  }

  // Patient receives incoming caregiver requests.
  Stream<QuerySnapshot<Map<String, dynamic>>> watchIncomingRequests() {
    return _links
        .where('patientId', isEqualTo: _currentUid)
        .where('status', isEqualTo: 'pending')
        .snapshots();
  }

  // Patient views approved caregivers.
  Stream<QuerySnapshot<Map<String, dynamic>>> watchConnectedCaregivers() {
    return _links
        .where('patientId', isEqualTo: _currentUid)
        .where('status', isEqualTo: 'accepted')
        .snapshots();
  }

  // Caregiver views all their connection statuses.
  Stream<QuerySnapshot<Map<String, dynamic>>> watchMyConnections() {
    return _links.where('caregiverId', isEqualTo: _currentUid).snapshots();
  }

  // Patient accepts a caregiver request.
  Future<void> acceptRequest(String connectionId) async {
    await _links.doc(connectionId).update({
      'status': 'accepted',
      'respondedAt': FieldValue.serverTimestamp(),
    });
  }

  // Patient declines a caregiver request.
  Future<void> declineRequest(String connectionId) async {
    await _links.doc(connectionId).update({
      'status': 'declined',
      'respondedAt': FieldValue.serverTimestamp(),
    });
  }

  // Either participant can remove the connection.
  Future<void> removeConnection(String connectionId) async {
    await _links.doc(connectionId).delete();
  }
}
