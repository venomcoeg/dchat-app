import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../main.dart';
import '../models/app_user.dart';
import '../models/chat_room.dart';
import '../services/chat_service.dart';
import '../services/user_service.dart';
import 'chat_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _search = TextEditingController();
  bool _searching = false;
  String _query = '';

  User get _user => FirebaseAuth.instance.currentUser!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    UserService.ensureUser(
      uid: _user.uid,
      name: _user.displayName ?? _user.email?.split('@').first ?? 'Pengguna',
      email: _user.email ?? '',
    );
    UserService.touchPresence(_user.uid);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      UserService.touchPresence(_user.uid);
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createRoom() async {
    final nameCtrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurface,
        title: const Text('Ruang chat baru',
            style: TextStyle(color: kTextPrimary)),
        content: TextField(
          controller: nameCtrl,
          autofocus: true,
          style: const TextStyle(color: kTextPrimary),
          decoration: const InputDecoration(
            hintText: 'Nama ruang...',
            prefixIcon: Icon(Icons.group_add_outlined, color: kAccent),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal', style: TextStyle(color: kTextSub)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Buat'),
          ),
        ],
      ),
    );

    if (saved != true) {
      nameCtrl.dispose();
      return;
    }

    final name = nameCtrl.text.trim();
    nameCtrl.dispose();
    if (name.isEmpty) return;

    try {
      final room = await ChatService.createRoom(name: name, uid: _user.uid);
      _openRoom(room.id, name);
    } catch (e) {
      _toast('Gagal membuat ruang: $e');
    }
  }

  Future<void> _joinRoom() async {
    final idCtrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurface,
        title: const Text('Gabung ruang', style: TextStyle(color: kTextPrimary)),
        content: TextField(
          controller: idCtrl,
          autofocus: true,
          style: const TextStyle(color: kTextPrimary),
          decoration: const InputDecoration(
            hintText: 'ID ruang chat',
            prefixIcon: Icon(Icons.link, color: kAccent),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal', style: TextStyle(color: kTextSub)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Gabung'),
          ),
        ],
      ),
    );

    if (saved != true) {
      idCtrl.dispose();
      return;
    }

    final roomId = idCtrl.text.trim();
    idCtrl.dispose();
    if (roomId.isEmpty) return;

    try {
      final snap = await ChatService.room(roomId).get();
      if (!snap.exists) {
        _toast('Ruang dengan ID itu tidak ditemukan.');
        return;
      }
      await ChatService.joinRoom(roomId: roomId, uid: _user.uid);
      final name = ChatRoom.fromDoc(snap).name;
      _openRoom(roomId, name);
    } catch (e) {
      _toast('Gagal bergabung: $e');
    }
  }

  void _openRoom(String roomId, String roomName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(roomId: roomId, roomName: roomName),
      ),
    );
  }

  Future<void> _editName(AppUser profile) async {
    final ctrl = TextEditingController(text: profile.name);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurface,
        title: const Text('Ubah nama', style: TextStyle(color: kTextPrimary)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: kTextPrimary),
          decoration: const InputDecoration(hintText: 'Nama baru'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal', style: TextStyle(color: kTextSub)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (saved != true) {
      ctrl.dispose();
      return;
    }
    final name = ctrl.text.trim();
    ctrl.dispose();
    if (name.length < 2) {
      _toast('Nama minimal 2 karakter.');
      return;
    }
    try {
      await UserService.updateName(_user.uid, name);
      await _user.updateDisplayName(name);
      _toast('Nama diperbarui.');
    } catch (e) {
      _toast('Gagal menyimpan: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: kBg,
        appBar: AppBar(
          backgroundColor: kSurface,
          title: _searching
              ? TextField(
                  controller: _search,
                  autofocus: true,
                  style: const TextStyle(color: kTextPrimary),
                  decoration: const InputDecoration(
                    hintText: 'Cari ruang atau kontak...',
                    border: InputBorder.none,
                    isDense: true,
                  ),
                  onChanged: (v) =>
                      setState(() => _query = v.trim().toLowerCase()),
                )
              : const Text('DChat'),
          actions: [
            IconButton(
              icon: Icon(_searching ? Icons.close : Icons.search,
                  color: kTextSub),
              onPressed: () => setState(() {
                _searching = !_searching;
                if (!_searching) {
                  _search.clear();
                  _query = '';
                }
              }),
            ),
            PopupMenuButton<String>(
              color: kSurface2,
              onSelected: (v) {
                if (v == 'logout') FirebaseAuth.instance.signOut();
                if (v == 'join') _joinRoom();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'join',
                  child: Text('Gabung ruang',
                      style: TextStyle(color: kTextPrimary)),
                ),
                PopupMenuItem(
                  value: 'logout',
                  child:
                      Text('Keluar', style: TextStyle(color: kTextPrimary)),
                ),
              ],
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'PESAN'),
              Tab(text: 'KONTAK'),
              Tab(text: 'PROFIL'),
            ],
          ),
        ),
        body: TabBarView(
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _RoomList(
              uid: _user.uid,
              query: _query,
              onCreate: _createRoom,
              onJoin: _joinRoom,
              onOpen: _openRoom,
            ),
            _ContactList(
              uid: _user.uid,
              query: _query,
              onOpenChat: (other) async {
                try {
                  final room = await ChatService.openDirectChat(
                    myUid: _user.uid,
                    other: other,
                  );
                  _openRoom(room.id, other.name);
                } catch (e) {
                  _toast('Gagal membuka chat: $e');
                }
              },
            ),
            _ProfileTab(
              uid: _user.uid,
              onEditName: _editName,
              onLogout: () => FirebaseAuth.instance.signOut(),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: _createRoom,
          child: const Icon(Icons.chat_rounded),
        ),
      ),
    );
  }
}

class _RoomList extends StatelessWidget {
  final String uid;
  final String query;
  final VoidCallback onCreate;
  final VoidCallback onJoin;
  final void Function(String roomId, String roomName) onOpen;

  const _RoomList({
    required this.uid,
    required this.query,
    required this.onCreate,
    required this.onJoin,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: ChatService.streamRooms(uid),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Gagal memuat ruang chat'));
        }
        if (!snapshot.hasData) {
          return const Center(
              child: CircularProgressIndicator(color: kAccent));
        }

        final rooms = snapshot.data!.docs
            .map(ChatRoom.fromDoc)
            .where((r) => r.name.toLowerCase().contains(query))
            .toList()
          ..sort((a, b) {
            final at = a.lastTime ?? DateTime.fromMillisecondsSinceEpoch(0);
            final bt = b.lastTime ?? DateTime.fromMillisecondsSinceEpoch(0);
            return bt.compareTo(at);
          });

        if (rooms.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.chat_bubble_outline,
                    size: 72, color: kTextSub),
                const SizedBox(height: 16),
                Text(
                  query.isEmpty
                      ? 'Belum ada percakapan'
                      : 'Tidak ada ruang cocok',
                  style: const TextStyle(fontSize: 16, color: kTextSub),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: onCreate,
                  icon: const Icon(Icons.add, color: kAccent),
                  label: const Text('Buat ruang baru',
                      style: TextStyle(color: kAccent)),
                ),
                TextButton.icon(
                  onPressed: onJoin,
                  icon: const Icon(Icons.link, color: kAccentLight),
                  label: const Text('Gabung dengan ID',
                      style: TextStyle(color: kAccentLight)),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          itemCount: rooms.length,
          separatorBuilder: (_, __) =>
              const Divider(height: 1, color: kDivider, indent: 72),
          itemBuilder: (context, i) {
            final room = rooms[i];
            final time = room.lastTime != null
                ? DateFormat('HH:mm').format(room.lastTime!)
                : '';
            return ListTile(
              onTap: () => onOpen(room.id, room.name),
              leading: CircleAvatar(
                radius: 26,
                backgroundColor: kAccent.withValues(alpha: 0.2),
                child: Text(
                  room.name.isEmpty ? '?' : room.name[0].toUpperCase(),
                  style: const TextStyle(
                      color: kAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 18),
                ),
              ),
              title: Text(room.name,
                  style: const TextStyle(
                      color: kTextPrimary, fontWeight: FontWeight.w600)),
              subtitle: Text(
                room.lastMessage.isEmpty
                    ? 'Belum ada pesan'
                    : room.lastMessage,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kTextSub, fontSize: 13),
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (time.isNotEmpty)
                    Text(time,
                        style: const TextStyle(fontSize: 12, color: kTextSub)),
                  const SizedBox(height: 4),
                  const Icon(Icons.chevron_right,
                      size: 16, color: kTextSub),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _ContactList extends StatelessWidget {
  final String uid;
  final String query;
  final void Function(AppUser other) onOpenChat;

  const _ContactList({
    required this.uid,
    required this.query,
    required this.onOpenChat,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<AppUser>>(
      stream: UserService.streamOtherUsers(uid),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Gagal memuat kontak'));
        }
        if (!snapshot.hasData) {
          return const Center(
              child: CircularProgressIndicator(color: kAccent));
        }

        final users = snapshot.data!
            .where((u) =>
                u.name.toLowerCase().contains(query) ||
                u.email.toLowerCase().contains(query))
            .toList();

        if (users.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.people_outline, size: 72, color: kTextSub),
                const SizedBox(height: 16),
                Text(
                  query.isEmpty
                      ? 'Belum ada pengguna lain'
                      : 'Tidak ada kontak cocok',
                  style: const TextStyle(color: kTextSub),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          itemCount: users.length,
          separatorBuilder: (_, __) =>
              const Divider(height: 1, color: kDivider, indent: 72),
          itemBuilder: (context, i) {
            final u = users[i];
            return ListTile(
              onTap: () => onOpenChat(u),
              leading: CircleAvatar(
                radius: 24,
                backgroundColor: kAccent.withValues(alpha: 0.2),
                child: Text(u.initial,
                    style: const TextStyle(
                        color: kAccent, fontWeight: FontWeight.bold)),
              ),
              title: Text(u.name,
                  style: const TextStyle(
                      color: kTextPrimary, fontWeight: FontWeight.w600)),
              subtitle: Text(u.isOnline ? 'online' : u.email,
                  style: TextStyle(
                      color: u.isOnline ? kAccentLight : kTextSub,
                      fontSize: 12)),
              trailing: const Icon(Icons.chat_outlined,
                  size: 18, color: kTextSub),
            );
          },
        );
      },
    );
  }
}

class _ProfileTab extends StatelessWidget {
  final String uid;
  final void Function(AppUser profile) onEditName;
  final VoidCallback onLogout;

  const _ProfileTab({
    required this.uid,
    required this.onEditName,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser?>(
      stream: UserService.streamUser(uid),
      builder: (context, snapshot) {
        final profile = snapshot.data;
        if (profile == null) {
          return const Center(
              child: CircularProgressIndicator(color: kAccent));
        }

        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 16),
            Center(
              child: CircleAvatar(
                radius: 52,
                backgroundColor: kAccent.withValues(alpha: 0.2),
                child: Text(profile.initial,
                    style: const TextStyle(
                        color: kAccent,
                        fontSize: 40,
                        fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(profile.name,
                  style: const TextStyle(
                      color: kTextPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 4),
            Center(
              child: Text(profile.email,
                  style: const TextStyle(color: kTextSub, fontSize: 13)),
            ),
            const SizedBox(height: 32),
            _InfoTile(
                icon: Icons.person_outline, label: 'Nama', value: profile.name),
            _InfoTile(
                icon: Icons.email_outlined,
                label: 'Email',
                value: profile.email),
            _InfoTile(
                icon: Icons.phone_outlined,
                label: 'Telepon',
                value: profile.phone.isEmpty ? '-' : profile.phone),
            _InfoTile(
                icon: Icons.circle,
                label: 'Status',
                value: profile.isOnline ? 'Online' : 'Offline'),
            const SizedBox(height: 24),
            ListTile(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              tileColor: kSurface2,
              leading: const Icon(Icons.edit_outlined, color: kAccent),
              title: const Text('Ubah nama',
                  style: TextStyle(color: kTextPrimary)),
              onTap: () => onEditName(profile),
            ),
            const SizedBox(height: 12),
            ListTile(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              tileColor: kSurface2,
              leading: const Icon(Icons.logout, color: Colors.redAccent),
              title: const Text('Keluar',
                  style: TextStyle(color: Colors.redAccent)),
              onTap: onLogout,
            ),
          ],
        );
      },
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoTile(
      {required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: kAccent, size: 20),
      title: Text(label, style: const TextStyle(color: kTextSub, fontSize: 12)),
      subtitle:
          Text(value, style: const TextStyle(color: kTextPrimary, fontSize: 14)),
    );
  }
}
