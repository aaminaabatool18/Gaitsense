import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DoctorLinkService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _doctorDirectory =>
      _firestore.collection('doctorDirectory');

  CollectionReference<Map<String, dynamic>> get _links =>
      _firestore.collection('doctorPatientLinks');

  String get _currentUid {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('User is not signed in.');
    }

    return user.uid;
  }

  // Search doctors by name
  Future<List<Map<String, dynamic>>> searchDoctors(String name) async {
    final searchName = name.trim().toLowerCase();

    if (searchName.length < 2) return [];

    final snapshot = await _doctorDirectory
        .where('isActive', isEqualTo: true)
        .orderBy('searchName')
        .startAt([searchName])
        .endAt(['$searchName\uf8ff'])
        .limit(20)
        .get(const GetOptions(source: Source.server));

    return snapshot.docs
        .map((doc) => _formatDoctor(doc.id, doc.data()))
        .toList();
  }

  // Find doctor by GaitSense ID
  Future<Map<String, dynamic>?> findDoctor(String doctorId) async {
    final normalizedId = doctorId.trim().toUpperCase();

    if (!RegExp(r'^GS-DR-[0-9]{4}$').hasMatch(normalizedId)) {
      throw ArgumentError('Please enter a valid Doctor ID.');
    }

    final snapshot = await _doctorDirectory
        .doc(normalizedId)
        .get(const GetOptions(source: Source.server));

    final data = snapshot.data();

    if (!snapshot.exists || data == null || data['isActive'] != true) {
      return null;
    }

    return _formatDoctor(snapshot.id, data);
  }

  // Format doctor directory record
  Map<String, dynamic> _formatDoctor(
    String doctorId,
    Map<String, dynamic> data,
  ) {
    return {
      'doctorId': doctorId,
      'doctorUid': data['doctorUid'],
      'fullName': data['fullName'] ?? '',
      'specialization': data['specialization'] ?? '',
      'hospital': data['hospital'] ?? '',
    };
  }

  // Send a connection request
  Future<void> sendConnectionRequest(Map<String, dynamic> doctor) async {
    final patientId = _currentUid;

    final profile = await _firestore
        .collection('users')
        .doc(patientId)
        .get(const GetOptions(source: Source.server));

    final patientData = profile.data();

    if (patientData == null) {
      throw StateError('Patient profile not found.');
    }

    if (patientData['role'] != 'patient') {
      throw StateError('Only patients can send requests.');
    }

    final linkRef = _links.doc(patientId);

    await _firestore.runTransaction((transaction) async {
      final existing = await transaction.get(linkRef);

      if (existing.exists) {
        throw StateError(
          'You already have a doctor connection or request. '
          'Clear it before sending another request.',
        );
      }

      transaction.set(linkRef, {
        'patientId': patientId,
        'patientName': patientData['fullName'],
        'doctorId': doctor['doctorUid'],
        'doctorCode': doctor['doctorId'],
        'doctorName': doctor['fullName'],
        'status': 'pending',
        'requestedAt': FieldValue.serverTimestamp(),
        'respondedAt': null,
      });
    });
  }

  // Patient observes their connection status
  Stream<DocumentSnapshot<Map<String, dynamic>>> watchMyConnection() {
    return _links.doc(_currentUid).snapshots();
  }

  // Doctor receives pending requests
  Stream<QuerySnapshot<Map<String, dynamic>>> watchIncomingRequests() {
    return _links
        .where('doctorId', isEqualTo: _currentUid)
        .where('status', isEqualTo: 'pending')
        .snapshots();
  }

  // Doctor retrieves accepted patients
  Stream<QuerySnapshot<Map<String, dynamic>>> watchConnectedPatients() {
    return _links
        .where('doctorId', isEqualTo: _currentUid)
        .where('status', isEqualTo: 'accepted')
        .snapshots();
  }

  // Doctor accepts a request
  Future<void> acceptRequest(String patientId) async {
    await _links.doc(patientId).update({
      'status': 'accepted',
      'respondedAt': FieldValue.serverTimestamp(),
    });
  }

  // Doctor declines a request
  Future<void> declineRequest(String patientId) async {
    await _links.doc(patientId).update({
      'status': 'declined',
      'respondedAt': FieldValue.serverTimestamp(),
    });
  }

  // Patient cancels, disconnects or clears a request
  Future<void> removeConnection() async {
    await _links.doc(_currentUid).delete();
  }
}
