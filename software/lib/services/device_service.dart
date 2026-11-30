import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DeviceService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Retrieve the patient's assigned wearable.
  Future<String?> getAssignedDeviceId() async {
    final user = _auth.currentUser;

    if (user == null) return null;

    final snapshot = await _firestore
        .collection('patientDeviceLinks')
        .doc(user.uid)
        .get();

    final deviceId = snapshot.data()?['deviceId'];

    return deviceId is String ? deviceId : null;
  }

  // Listen to actual wearable readings.
  Stream<DocumentSnapshot<Map<String, dynamic>>> watchDevice(String deviceId) {
    return _firestore.collection('devices').doc(deviceId).snapshots();
  }

  // Listen to recorded movement events.
  Stream<QuerySnapshot<Map<String, dynamic>>> watchEvents(String deviceId) {
    return _firestore
        .collection('devices')
        .doc(deviceId)
        .collection('events')
        .orderBy('timestamp', descending: true)
        .limit(50)
        .snapshots();
  }

  // Determine connectivity using the last heartbeat.
  bool isDeviceOnline(Map<String, dynamic>? data) {
    if (data == null) return false;

    final lastSeen = data['lastSeen'];

    if (lastSeen is! Timestamp) return false;

    final elapsed = DateTime.now().difference(lastSeen.toDate());

    return data['deviceStatus'] == 'online' &&
        elapsed.inSeconds >= 0 &&
        elapsed.inSeconds < 20;
  }
}
