import 'package:cloud_firestore/cloud_firestore.dart';

/// Profil pengguna yang disimpan di `users/{uid}`.
class AppUser {
  final String uid;
  final String name;
  final String email;
  final String phone;
  final String? photoUrl;
  final DateTime? lastSeen;

  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    this.phone = '',
    this.photoUrl,
    this.lastSeen,
  });

  bool get isOnline =>
      lastSeen != null &&
      DateTime.now().difference(lastSeen!).inMinutes < 2;

  String get initial =>
      name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();

  factory AppUser.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return AppUser(
      uid: d['uid'] as String? ?? doc.id,
      name: d['name'] as String? ?? 'Pengguna',
      email: d['email'] as String? ?? '',
      phone: d['phone'] as String? ?? '',
      photoUrl: d['photoUrl'] as String?,
      lastSeen: d['lastSeen'] != null
          ? (d['lastSeen'] as Timestamp).toDate()
          : null,
    );
  }
}
