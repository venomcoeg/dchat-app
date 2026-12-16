import 'package:cloud_firestore/cloud_firestore.dart';

enum MessageType { text, image, file }

class Message {
  final String id;
  final String uid;
  final String email;
  final String text;
  final MessageType type;
  final String? fileUrl;
  final String? fileName;
  final DateTime? createdAt;

  Message({
    required this.id,
    required this.uid,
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
      uid: d['uid'] ?? '',
      email: d['email'] ?? '',
      text: d['text'] ?? '',
      type: _parseType(d['type']),
      fileUrl: d['fileUrl'],
      fileName: d['fileName'],
      createdAt: d['createdAt'] != null
          ? (d['createdAt'] as Timestamp).toDate()
          : null,
    );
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
