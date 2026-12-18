import 'package:cloud_firestore/cloud_firestore.dart';

enum MessageType { text, image, file }

class Message {
  final String id;
  final String uid;
  final String senderName;
  final String email;
  final String text;
  final MessageType type;
  final String? fileUrl;
  final String? fileName;
  final DateTime? createdAt;

  const Message({
    required this.id,
    required this.uid,
    required this.senderName,
    required this.email,
    required this.text,
    required this.type,
    this.fileUrl,
    this.fileName,
    this.createdAt,
  });

  factory Message.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return Message(
      id: doc.id,
      uid: d['uid'] as String? ?? '',
      senderName: d['senderName'] as String? ?? '',
      email: d['email'] as String? ?? '',
      text: d['text'] as String? ?? '',
      type: _parseType(d['type']),
      fileUrl: d['fileUrl'] as String?,
      fileName: d['fileName'] as String?,
      createdAt: d['createdAt'] != null
          ? (d['createdAt'] as Timestamp).toDate()
          : null,
    );
  }

  /// Nama yang ditampilkan: pakai `senderName` bila ada, jika tidak email.
  String get displayName {
    if (senderName.trim().isNotEmpty) return senderName.trim();
    if (email.isEmpty) return 'Pengguna';
    return email.split('@').first;
  }

  static MessageType _parseType(dynamic v) {
    switch (v) {
      case 'image':
        return MessageType.image;
      case 'file':
        return MessageType.file;
      default:
        return MessageType.text;
    }
  }
}
