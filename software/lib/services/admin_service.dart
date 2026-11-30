import 'package:cloud_firestore/cloud_firestore.dart';

class AdminService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Retrieve registered user profiles from Firestore.
  Stream<List<Map<String, dynamic>>> watchUsers() {
    return _firestore.collection('users').snapshots().map((snapshot) {
      final users = snapshot.docs.map((doc) {
        return <String, dynamic>{...doc.data(), 'uid': doc.id};
      }).toList();

      users.sort((a, b) {
        final nameA = (a['fullName'] ?? '').toString().toLowerCase();
        final nameB = (b['fullName'] ?? '').toString().toLowerCase();

        return nameA.compareTo(nameB);
      });

      return users;
    });
  }

  // Calculate registered user statistics.
  Map<String, int> calculateStatistics(List<Map<String, dynamic>> users) {
    return {
      'total': users.length,
      'patients': users.where((user) => user['role'] == 'patient').length,
      'caregivers': users.where((user) => user['role'] == 'caregiver').length,
      'doctors': users.where((user) => user['role'] == 'doctor').length,
      'admins': users.where((user) => user['role'] == 'admin').length,
    };
  }

  // Search and filter registered users.
  List<Map<String, dynamic>> filterUsers(
    List<Map<String, dynamic>> users, {
    String search = '',
    String role = 'all',
  }) {
    final query = search.trim().toLowerCase();

    return users.where((user) {
      final name = (user['fullName'] ?? '').toString().toLowerCase();
      final email = (user['email'] ?? '').toString().toLowerCase();
      final userRole = (user['role'] ?? '').toString();

      final matchesSearch = name.contains(query) || email.contains(query);

      final matchesRole = role == 'all' || userRole == role;

      return matchesSearch && matchesRole;
    }).toList();
  }
}
