import 'package:cloud_firestore/cloud_firestore.dart';

class ChatRoom {
  final String id;
  final String name;
  final List<String> members;
  final String lastMessage;
  final DateTime? lastTime;

  ChatRoom({
    required this.id,
    required this.name,
    required this.members,
    required this.lastMessage,
    this.lastTime,
  });

  factory ChatRoom.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return ChatRoom(
      id: doc.id,
      name: d['name'] ?? '',
      members: List<String>.from(d['members'] ?? []),
      lastMessage: d['lastMessage'] ?? '',
      lastTime: d['lastTime'] != null
          ? (d['lastTime'] as Timestamp).toDate()
          : null,
    );
  }
}
