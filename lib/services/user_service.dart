import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_user.dart';

/// Semua operasi profil pengguna ke Firestore.
class UserService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static DocumentReference<Map<String, dynamic>> ref(String uid) =>
      _db.collection('users').doc(uid);

  /// Buat atau perbarui dokumen profil setelah registrasi / login.
  static Future<void> ensureUser({
    required String uid,
    required String name,
    required String email,
    String? phone,
  }) {
    return ref(uid).set({
      'uid': uid,
      'name': name.trim().isEmpty ? (email.split('@').first) : name.trim(),
      'email': email,
      'phone': phone ?? '',
      'photoUrl': null,
      'lastSeen': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> updateName(String uid, String name) =>
      ref(uid).update({'name': name.trim()});

  /// Tandai pengguna sedang aktif. Memakai `set(merge)` agar aman
  /// bila dokumen lama belum punya field `lastSeen`.
  static Future<void> touchPresence(String uid) => ref(uid).set({
        'lastSeen': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  static Stream<AppUser?> streamUser(String uid) => ref(uid)
      .snapshots()
      .map((snap) => snap.exists ? AppUser.fromDoc(snap) : null);

  static Stream<List<AppUser>> streamOtherUsers(String myUid) => _db
      .collection('users')
      .snapshots()
      .map((snap) => snap.docs
          .map((d) => AppUser.fromDoc(d))
          .where((u) => u.uid != myUid)
          .toList());

  /// Nama tampilan untuk pesan lama yang hanya menyimpan `email`.
  static Future<String> nameOf(String uid) async {
    final snap = await ref(uid).get();
    if (!snap.exists) return 'Pengguna';
    return AppUser.fromDoc(snap).name;
  }

  static String get currentUid => _auth.currentUser?.uid ?? '';
}
