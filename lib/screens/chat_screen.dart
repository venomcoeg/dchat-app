import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:mime/mime.dart';
import 'package:url_launcher/url_launcher.dart';

import '../main.dart';
import '../models/app_user.dart';
import '../models/message.dart';
import '../services/chat_service.dart';
import '../services/storage_service.dart';
import '../services/user_service.dart';

class ChatScreen extends StatefulWidget {
  final String roomId;
  final String roomName;

  const ChatScreen({
    super.key,
    required this.roomId,
    required this.roomName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _picker = ImagePicker();

  StreamSubscription<AppUser?>? _profileSub;
  Timer? _typingTimer;
  bool _typingSent = false;
  bool _showJump = false;
  bool _uploading = false;
  double _progress = 0;
  AppUser? _me;

  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    _profileSub = UserService.streamUser(_uid).listen((user) {
      if (!mounted) return;
      setState(() => _me = user);
    });
    UserService.touchPresence(_uid);
    _controller.addListener(_handleTyping);
    _scrollController.addListener(() {
      if (!_scrollController.hasClients) return;
      final show = _scrollController.offset > 200;
      if (show != _showJump && mounted) setState(() => _showJump = show);
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_handleTyping);
    _typingTimer?.cancel();
    if (_typingSent) {
      ChatService.setTyping(
        roomId: widget.roomId,
        uid: _uid,
        typing: false,
      );
    }
    _profileSub?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleTyping() {
    if (_controller.text.trim().isEmpty) {
      if (_typingSent) _setTyping(false);
      return;
    }
    if (!_typingSent) _setTyping(true);
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 2), () => _setTyping(false));
  }

  void _setTyping(bool typing) {
    _typingSent = typing;
    ChatService.setTyping(
      roomId: widget.roomId,
      uid: _uid,
      typing: typing,
    );
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  AppUser get _sender => _me ??
      AppUser(
        uid: _uid,
        name: FirebaseAuth.instance.currentUser?.displayName ??
            (FirebaseAuth.instance.currentUser?.email ?? '').split('@').first,
        email: FirebaseAuth.instance.currentUser?.email ?? '',
      );

  Future<void> _sendText() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    _setTyping(false);
    try {
      await ChatService.sendText(
        roomId: widget.roomId,
        sender: _sender,
        text: text,
      );
      _scrollToBottom();
    } catch (e) {
      _toast('Gagal mengirim pesan: $e');
      _controller.text = text;
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final picked = await _picker.pickImage(source: source, imageQuality: 70);
    if (picked == null) return;
    await _uploadAndSend(File(picked.path));
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.pickFiles(type: FileType.any);
    if (result.isEmpty || result.first.path == null) return;
    await _uploadAndSend(
      File(result.first.path!),
      fileName: result.first.name,
    );
  }

  Future<void> _uploadAndSend(File file, {String? fileName}) async {
    setState(() {
      _uploading = true;
      _progress = 0;
    });
    try {
      final attachment = await StorageService.uploadChatFile(
        file: file,
        roomId: widget.roomId,
        uid: _uid,
        fileName: fileName,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      await ChatService.sendAttachment(
        roomId: widget.roomId,
        sender: _sender,
        url: attachment.url,
        fileName: attachment.name,
        isImage: attachment.isImage,
      );
      _scrollToBottom();
    } catch (e) {
      _toast('Gagal mengirim lampiran: $e');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  void _showAttachMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: kSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                    color: kDivider, borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _AttachItem(
                    icon: Icons.image_rounded,
                    label: 'Galeri',
                    color: kAccent,
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage(ImageSource.gallery);
                    },
                  ),
                  _AttachItem(
                    icon: Icons.camera_alt_rounded,
                    label: 'Kamera',
                    color: const Color(0xFFE05FC7),
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage(ImageSource.camera);
                    },
                  ),
                  _AttachItem(
                    icon: Icons.insert_drive_file_rounded,
                    label: 'Dokumen',
                    color: const Color(0xFF4FC3F7),
                    onTap: () {
                      Navigator.pop(context);
                      _pickFile();
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ChatService.streamMessages(widget.roomId);
    final roomStream = ChatService.room(widget.roomId).snapshots();

    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kSurface,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: kAccent.withValues(alpha: 0.2),
              child: Text(
                widget.roomName.isEmpty ? '?' : widget.roomName[0].toUpperCase(),
                style: const TextStyle(
                    color: kAccent, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.roomName,
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: kTextPrimary)),
                  StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                    stream: roomStream,
                    builder: (context, snap) {
                      final typing = (snap.data?.data()?['typing'] as List?)
                              ?.cast<String>()
                              .where((id) => id != _uid) ??
                          const <String>[];
                      final label = typing.isEmpty ? 'online' : 'sedang mengetik...';
                      return Text(
                        label,
                        style: TextStyle(
                            fontSize: 11,
                            color: typing.isEmpty ? kAccent : kAccentLight),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline, color: kTextSub),
            tooltip: 'ID ruang',
            onPressed: () => _toast('ID ruang: ${widget.roomId}'),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_uploading)
            LinearProgressIndicator(
              value: _progress,
              color: kAccent,
              backgroundColor: kAccent.withValues(alpha: 0.15),
            ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: messages,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text('Gagal memuat pesan'));
                }
                if (!snapshot.hasData) {
                  return const Center(
                      child: CircularProgressIndicator(color: kAccent));
                }

                final docs = snapshot.data!.docs;
                if (docs.isEmpty) {
                  return const Center(
                    child: Text('Belum ada pesan. Mulai percakapan!',
                        style: TextStyle(color: kTextSub)),
                  );
                }

                return Stack(
                  children: [
                    ListView.builder(
                      controller: _scrollController,
                      reverse: true,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 12),
                      itemCount: docs.length,
                      itemBuilder: (context, i) {
                        final msg = Message.fromDoc(docs[i]);
                        final older = i + 1 < docs.length
                            ? Message.fromDoc(docs[i + 1])
                            : null;
                        final showDate = older == null ||
                            _dateKey(msg.createdAt) != _dateKey(older.createdAt);

                        return Column(
                          children: [
                            _MessageBubble(
                              msg: msg,
                              mine: msg.uid == _uid,
                              onOpenFile: _openFile,
                            ),
                            if (showDate && msg.createdAt != null)
                              _DateChip(date: msg.createdAt!),
                          ],
                        );
                      },
                    ),
                    if (_showJump)
                      Positioned(
                        right: 16,
                        bottom: 16,
                        child: FloatingActionButton.small(
                          heroTag: 'scroll_down',
                          backgroundColor: kSurface2,
                          onPressed: _scrollToBottom,
                          child: const Icon(Icons.keyboard_arrow_down,
                              color: kAccent),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          _InputBar(
            controller: _controller,
            sending: _uploading,
            onSend: _sendText,
            onAttach: _showAttachMenu,
            onCamera: () => _pickImage(ImageSource.camera),
          ),
        ],
      ),
    );
  }

  String _dateKey(DateTime? date) => date == null
      ? ''
      : '${date.year}-${date.month}-${date.day}';

  Future<void> _openFile(Message msg) async {
    final url = msg.fileUrl;
    if (url == null) return;
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      _toast('Tidak dapat membuka file ini.');
    }
  }
}

class _DateChip extends StatelessWidget {
  final DateTime date;
  const _DateChip({required this.date});

  @override
  Widget build(BuildContext context) {
    final label = DateFormat('d MMM yyyy', 'id_ID').format(date);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: kSurface2,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(label,
            style: const TextStyle(fontSize: 11, color: kTextSub)),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final Message msg;
  final bool mine;
  final void Function(Message msg) onOpenFile;

  const _MessageBubble({
    required this.msg,
    required this.mine,
    required this.onOpenFile,
  });

  @override
  Widget build(BuildContext context) {
    final time = msg.createdAt != null
        ? DateFormat('HH:mm').format(msg.createdAt!)
        : '';

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.75),
        margin: EdgeInsets.only(
          top: 3,
          bottom: 3,
          left: mine ? 52 : 0,
          right: mine ? 0 : 52,
        ),
        padding: EdgeInsets.all(msg.type == MessageType.image ? 4 : 10),
        decoration: BoxDecoration(
          color: mine ? kBubbleMe : kBubbleOther,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft:
                mine ? const Radius.circular(16) : const Radius.circular(2),
            bottomRight:
                mine ? const Radius.circular(2) : const Radius.circular(16),
          ),
          border: Border.all(
            color: mine ? kAccent.withValues(alpha: 0.3) : kDivider,
            width: 0.5,
          ),
        ),
        child: Column(
          crossAxisAlignment:
              mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (!mine)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(msg.displayName,
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: kAccentLight)),
              ),
            _MessageContent(msg: msg, onOpenFile: () => onOpenFile(msg)),
            const SizedBox(height: 3),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(time,
                    style: const TextStyle(fontSize: 10, color: kTextSub)),
                if (mine) ...[
                  const SizedBox(width: 3),
                  const Icon(Icons.done_all, size: 13, color: kAccent),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageContent extends StatelessWidget {
  final Message msg;
  final VoidCallback onOpenFile;

  const _MessageContent({required this.msg, required this.onOpenFile});

  @override
  Widget build(BuildContext context) {
    switch (msg.type) {
      case MessageType.image:
        final url = msg.fileUrl;
        if (url == null) {
          return const Text('Foto tidak tersedia',
              style: TextStyle(color: kTextSub));
        }
        return GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => _FullImageScreen(url: url)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: CachedNetworkImage(
              imageUrl: url,
              width: 220,
              height: 220,
              fit: BoxFit.cover,
              placeholder: (_, __) => const SizedBox(
                width: 220,
                height: 220,
                child: Center(
                    child: CircularProgressIndicator(color: kAccent)),
              ),
              errorWidget: (_, __, ___) => const Icon(Icons.broken_image,
                  size: 60, color: kTextSub),
            ),
          ),
        );

      case MessageType.file:
        final mime = lookupMimeType(msg.fileName ?? '') ?? '';
        final icon = mime.contains('pdf')
            ? Icons.picture_as_pdf_rounded
            : Icons.insert_drive_file_rounded;
        return GestureDetector(
          onTap: onOpenFile,
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: kDivider,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: kAccent, size: 30),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(msg.fileName ?? 'File',
                          style: const TextStyle(
                              fontSize: 13, color: kTextPrimary),
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      const Text('Ketuk untuk membuka',
                          style: TextStyle(fontSize: 10, color: kTextSub)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

      default:
        return Text(msg.text,
            style: const TextStyle(
                fontSize: 15, color: kTextPrimary, height: 1.4));
    }
  }
}

class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;
  final VoidCallback onAttach;
  final VoidCallback onCamera;

  const _InputBar({
    required this.controller,
    required this.sending,
    required this.onSend,
    required this.onAttach,
    required this.onCamera,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: kSurface,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: kSurface2,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 14),
                    Expanded(
                      child: TextField(
                        controller: controller,
                        maxLines: null,
                        textInputAction: TextInputAction.send,
                        style: const TextStyle(
                            color: kTextPrimary, fontSize: 15),
                        decoration: const InputDecoration(
                          hintText: 'Pesan...',
                          hintStyle: TextStyle(color: kTextSub),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding:
                              EdgeInsets.symmetric(vertical: 10),
                          filled: false,
                        ),
                        onSubmitted: (_) => onSend(),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.attach_file_rounded,
                          color: kTextSub, size: 22),
                      onPressed: sending ? null : onAttach,
                    ),
                    IconButton(
                      icon: const Icon(Icons.camera_alt_rounded,
                          color: kTextSub, size: 22),
                      onPressed: sending ? null : onCamera,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (_, value, __) {
                final hasText = value.text.trim().isNotEmpty;
                return GestureDetector(
                  onTap: hasText && !sending ? onSend : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: hasText && !sending ? kAccent : kSurface2,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      hasText && !sending
                          ? Icons.send_rounded
                          : Icons.mic_rounded,
                      color: hasText && !sending ? Colors.white : kTextSub,
                      size: 20,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _FullImageScreen extends StatelessWidget {
  final String url;
  const _FullImageScreen({required this.url});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: InteractiveViewer(
          child: CachedNetworkImage(imageUrl: url, fit: BoxFit.contain),
        ),
      ),
    );
  }
}

class _AttachItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _AttachItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              shape: BoxShape.circle,
              border: Border.all(color: color.withValues(alpha: 0.4)),
            ),
            child: Icon(icon, color: color, size: 26),
          ),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(fontSize: 12, color: kTextSub)),
        ],
      ),
    );
  }
}
