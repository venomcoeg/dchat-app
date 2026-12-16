import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../main.dart';
import 'chat_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> _createRoom(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser!;
    final nameCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurface,
        title: const Text("Ruang chat baru",
            style: TextStyle(color: kTextPrimary)),
        content: TextField(
          controller: nameCtrl,
          style: const TextStyle(color: kTextPrimary),
          decoration: const InputDecoration(
            hintText: "Nama ruang...",
            prefixIcon: Icon(Icons.group_add_outlined, color: kAccent),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child:
                const Text("Batal", style: TextStyle(color: kTextSub)),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              await FirebaseFirestore.instance.collection("rooms").add({
                "name": name,
                "members": [user.uid],
                "lastMessage": "",
                "lastTime": FieldValue.serverTimestamp(),
                "createdBy": user.uid,
              });
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text("Buat"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: kBg,
        appBar: AppBar(
          backgroundColor: kSurface,
          title: const Text("DChat"),
          actions: [
            IconButton(
              icon: const Icon(Icons.search, color: kTextSub),
              onPressed: () {},
            ),
            PopupMenuButton<String>(
              color: kSurface2,
              onSelected: (v) {
                if (v == "logout") FirebaseAuth.instance.signOut();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: "logout",
                  child: Text("Keluar",
                      style: TextStyle(color: kTextPrimary)),
                ),
              ],
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: "PESAN"),
              Tab(text: "STATUS"),
              Tab(text: "TELEPON"),
            ],
          ),
        ),
        body: TabBarView(
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _ChatList(user: user, onCreateRoom: () => _createRoom(context)),
            const _PlaceholderTab(
                icon: Icons.circle_outlined, text: "Status segera hadir"),
            const _PlaceholderTab(
                icon: Icons.call_outlined,
                text: "Riwayat panggilan segera hadir"),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () => _createRoom(context),
          child: const Icon(Icons.chat_rounded),
        ),
      ),
    );
  }
}

class _PlaceholderTab extends StatelessWidget {
  final IconData icon;
  final String text;
  const _PlaceholderTab({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 64, color: kTextSub),
          const SizedBox(height: 12),
          Text(text, style: const TextStyle(color: kTextSub)),
        ],
      ),
    );
  }
}

class _ChatList extends StatelessWidget {
  final User user;
  final VoidCallback onCreateRoom;

  const _ChatList({
    super.key,
    required this.user,
    required this.onCreateRoom,
  });

  @override
  Widget build(BuildContext context) {
    final rooms = FirebaseFirestore.instance
        .collection("rooms")
        .orderBy("lastTime", descending: true)
        .snapshots();

    return StreamBuilder<QuerySnapshot>(
      stream: rooms,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
              child: Text("Gagal memuat",
                  style: TextStyle(color: kTextSub)));
        }
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: kAccent),
          );
        }

        final docs = snapshot.data!.docs;

        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.chat_bubble_outline,
                    size: 72, color: kTextSub),
                const SizedBox(height: 16),
                const Text("Belum ada percakapan",
                    style: TextStyle(fontSize: 16, color: kTextSub)),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: onCreateRoom,
                  icon: const Icon(Icons.add, color: kAccent),
                  label: const Text("Buat ruang baru",
                      style: TextStyle(color: kAccent)),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          itemCount: docs.length,
          separatorBuilder: (_, __) =>
              const Divider(height: 1, color: kDivider, indent: 72),
          itemBuilder: (context, i) {
            final d = docs[i].data() as Map<String, dynamic>;
            final name = d['name'] as String? ?? '';
            final lastMsg = d['lastMessage'] as String? ?? '';
            final lastTime = d['lastTime'] != null
                ? DateFormat("HH:mm")
                    .format((d['lastTime'] as Timestamp).toDate())
                : '';

            return ListTile(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChatScreen(
                    roomId: docs[i].id,
                    roomName: name,
                  ),
                ),
              ),
              leading: CircleAvatar(
                radius: 26,
                backgroundColor: kAccent.withValues(alpha: 0.2),
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : "?",
                  style: const TextStyle(
                    color: kAccent,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
              title: Text(name,
                  style: const TextStyle(
                      color: kTextPrimary, fontWeight: FontWeight.w600)),
              subtitle: Text(
                lastMsg.isEmpty ? "Belum ada pesan" : lastMsg,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kTextSub, fontSize: 13),
              ),
              trailing: lastTime.isNotEmpty
                  ? Text(lastTime,
                      style: const TextStyle(
                          fontSize: 12, color: kTextSub))
                  : null,
            );
          },
        );
      },
    );
  }
}
