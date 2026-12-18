import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_user.dart';
import 'user_service.dart';

/// Operasi Firestore untuk ruang chat dan pesan.
class ChatService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> get _rooms =>
      _db.collection('rooms');

  static DocumentReference<Map<String, dynamic>> room(String roomId) =>
      _rooms.doc(roomId);

  /// Ruang tempat `uid` menjadi anggota. Diurutkan di sisi klien supaya
  /// tidak membutuhkan composite index Firestore.
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamRooms(String uid) =>
      _rooms.where('members', arrayContains: uid).snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamMessages(
          String roomId) =>
      room(roomId)
          .collection('messages')
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots();

  static Stream<AppUser?> streamRoomHost(String roomId, String hostUid) =>
      UserService.streamUser(hostUid);

  static Future<DocumentReference<Map<String, dynamic>>> createRoom({
    required String name,
    required String uid,
    String? otherUid,
  }) async {
    final ref = _rooms.doc();
    await ref.set({
      'name': name.trim(),
      'members': otherUid == null ? [uid] : [uid, otherUid],
      'createdBy': uid,
      'isDirect': otherUid != null,
      'lastMessage': '',
      'lastTime': FieldValue.serverTimestamp(),
      'typing': [],
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref;
  }

  /// Chat langsung memakai id deterministik agar tidak membuat ruang ganda.
  static Future<DocumentReference<Map<String, dynamic>>> openDirectChat({
    required String myUid,
    required AppUser other,
  }) async {
    final ids = [myUid, other.uid]..sort();
    final id = 'dm_${ids.join('_')}';
    final ref = _rooms.doc(id);
    final snap = await ref.get();
    if (!snap.exists) {
      await ref.set({
        'name': other.name,
        'members': ids,
        'createdBy': myUid,
        'isDirect': true,
        'lastMessage': '',
        'lastTime': FieldValue.serverTimestamp(),
        'typing': [],
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    return ref;
  }

  static Future<void> joinRoom({
    required String roomId,
    required String uid,
  }) =>
      room(roomId).update({
        'members': FieldValue.arrayUnion([uid]),
      });

  static Future<void> sendText({
    required String roomId,
    required AppUser sender,
    required String text,
  }) =>
      _writeMessage(
        roomId: roomId,
        sender: sender,
        text: text.trim(),
        type: 'text',
        preview: text.trim(),
      );

  static Future<void> sendAttachment({
    required String roomId,
    required AppUser sender,
    required String url,
    required String fileName,
    required bool isImage,
  }) =>
      _writeMessage(
        roomId: roomId,
        sender: sender,
        text: isImage ? '📷 Foto' : '📎 $fileName',
        type: isImage ? 'image' : 'file',
        preview: isImage ? '📷 Foto' : '📎 $fileName',
        fileUrl: url,
        fileName: fileName,
      );

  static Future<void> _writeMessage({
    required String roomId,
    required AppUser sender,
    required String text,
    required String type,
    required String preview,
    String? fileUrl,
    String? fileName,
  }) async {
    final roomSnap = await room(roomId).get();
    final members = List<String>.from(roomSnap.data()?['members'] ?? [sender.uid]);

    final batch = _db.batch();
    final msgRef = room(roomId).collection('messages').doc();

    batch.set(msgRef, {
      'uid': sender.uid,
      'members': members,
      'senderName': sender.name,
      'email': sender.email,
      'text': text,
      'type': type,
      'fileUrl': fileUrl,
      'fileName': fileName,
      'createdAt': FieldValue.serverTimestamp(),
    });

    batch.update(room(roomId), {
      'lastMessage': preview,
      'lastTime': FieldValue.serverTimestamp(),
      'typing': FieldValue.arrayRemove([sender.uid]),
    });

    await batch.commit();
  }

  static Future<void> setTyping({
    required String roomId,
    required String uid,
    required bool typing,
  }) =>
      room(roomId).update({
        'typing': typing
            ? FieldValue.arrayUnion([uid])
            : FieldValue.arrayRemove([uid]),
      });
}
