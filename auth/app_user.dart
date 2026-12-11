import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/enums.dart';

class AppUser {
  const AppUser({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.preference,
    this.faculty,
    this.createdAt,
  });

  final String uid;
  final String displayName;
  final String email;
  final String? faculty;
  final UserPreference preference;
  final DateTime? createdAt;

  factory AppUser.fromMap(String uid, Map<String, dynamic> data) {
    final ts = data['createdAt'];
    return AppUser(
      uid: uid,
      displayName: (data['displayName'] as String?) ?? '',
      email: (data['email'] as String?) ?? '',
      faculty: data['faculty'] as String?,
      preference: UserPreference.fromValue(data['preference'] as String?),
      createdAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}
