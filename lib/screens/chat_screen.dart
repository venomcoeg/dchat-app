import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:mime/mime.dart';

import '../main.dart';
import '../models/message.dart';
import '../services/cloudinary_service.dart';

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
  bool _uploading = false;

  Future<void> _send({
    String text = '',
    String? fileUrl,
    String? fileName,
    MessageType type = MessageType.text,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    if (type == MessageType.text && text.trim().isEmpty) return;

    final batch = FirebaseFirestore.instance.batch();
    final msgRef = FirebaseFirestore.instance
        .collection("rooms")
        .doc(widget.roomId)
        .collection("messages")
        .doc();

    batch.set(msgRef, {
      "uid": user.uid,
      "email": user.email,
      "text": text.trim(),
      "type": type.name,
      "fileUrl": fileUrl,
      "fileName": fileName,
      "createdAt": FieldValue.serverTimestamp(),
    });

    batch.update(
      FirebaseFirestore.instance.collection("rooms").doc(widget.roomId),
      {
        "lastMessage": type == MessageType.text
            ? text.trim()
            : type == MessageType.image
                ? "📷 Foto"
                : "📎 $fileName",
        "lastTime": FieldValue.serverTimestamp(),
      },
    );

    await batch.commit();
  }

  Future<void> _pickImage({ImageSource source = ImageSource.gallery}) async {
    final result = await _picker.pickImage(source: source, imageQuality: 70);
    if (result == null) return;
    await _uploadFile(File(result.path), MessageType.image);
  }

  Future<void> _pickFile() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty) return;
    final pf = files.first;
    if (pf.path == null) return;
    await _uploadFile(File(pf.path!), MessageType.file, fileName: pf.name);
  }

  Future<void> _uploadFile(File file, MessageType type,
      {String? fileName}) async {
    setState(() => _uploading = true);
    try {
      final url =
          await CloudinaryService.uploadFile(file, fileName: fileName);
      final name = fileName ?? file.path.split('/').last;
      await _send(
        fileUrl: url,
        fileName: name,
        type: type,
        text: type == MessageType.image ? "📷 Foto" : "📎 $name",
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Gagal mengirim: $e")),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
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
                  color: kDivider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _AttachItem(
                    icon: Icons.image_rounded,
                    label: "Galeri",
                    color: const Color(0xFF7C6AF7),
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage();
                    },
                  ),
                  _AttachItem(
                    icon: Icons.camera_alt_rounded,
                    label: "Kamera",
                    color: const Color(0xFFE05FC7),
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage(source: ImageSource.camera);
                    },
                  ),
                  _AttachItem(
                    icon: Icons.insert_drive_file_rounded,
                    label: "Dokumen",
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
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    final messages = FirebaseFirestore.instance
        .collection("rooms")
        .doc(widget.roomId)
        .collection("messages")
        .orderBy("createdAt", descending: true)
        .limit(100)
        .snapshots();

    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kSurface,
        leadingWidth: 36,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: kAccent.withValues(alpha: 0.2),
              child: Text(
                widget.roomName.isNotEmpty
                    ? widget.roomName[0].toUpperCase()
                    : "?",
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
                  const Text("online",
                      style: TextStyle(fontSize: 11, color: kAccent)),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.videocam_outlined, color: kTextSub),
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                  content: Text("Video call segera hadir di tahap 2")),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.call_outlined, color: kTextSub),
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                  content: Text("Voice call segera hadir di tahap 2")),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_uploading)
            LinearProgressIndicator(
              color: kAccent,
              backgroundColor: kAccent.withValues(alpha: 0.15),
            ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: messages,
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
                  return const Center(
                    child: Text("Belum ada pesan",
                        style: TextStyle(color: kTextSub)),
                  );
                }
                return ListView.builder(
                  controller: _scrollController,
                  reverse: true,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 12),
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final msg = Message.fromDoc(docs[i]);
                    final mine = msg.uid == user.uid;
                    final time = msg.createdAt != null
                        ? DateFormat("HH:mm").format(msg.createdAt!)
                        : "";
                    final email = msg.email.split("@").first;

                    return Align(
                      alignment: mine
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth:
                              MediaQuery.of(context).size.width * 0.72,
                        ),
                        margin: EdgeInsets.only(
                          top: 3,
                          bottom: 3,
                          left: mine ? 52 : 0,
                          right: mine ? 0 : 52,
                        ),
                        padding: EdgeInsets.all(
                            msg.type == MessageType.image ? 4 : 10),
                        decoration: BoxDecoration(
                          color: mine ? kBubbleMe : kBubbleOther,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(16),
                            topRight: const Radius.circular(16),
                            bottomLeft: mine
                                ? const Radius.circular(16)
                                : const Radius.circular(2),
                            bottomRight: mine
                                ? const Radius.circular(2)
                                : const Radius.circular(16),
                          ),
                          border: Border.all(
                            color: mine
                                ? kAccent.withValues(alpha: 0.3)
                                : kDivider,
                            width: 0.5,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: mine
                              ? CrossAxisAlignment.end
                              : CrossAxisAlignment.start,
                          children: [
                            if (!mine)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Text(email,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: kAccentLight,
                                    )),
                              ),
                            _MessageContent(msg: msg),
                            const SizedBox(height: 3),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(time,
                                    style: const TextStyle(
                                        fontSize: 10,
                                        color: kTextSub)),
                                if (mine) ...[
                                  const SizedBox(width: 3),
                                  const Icon(Icons.done_all,
                                      size: 13, color: kAccent),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),

          // Input bar
          Container(
            color: kSurface,
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                          const Icon(Icons.emoji_emotions_outlined,
                              color: kTextSub, size: 22),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _controller,
                              maxLines: null,
                              style: const TextStyle(
                                  color: kTextPrimary, fontSize: 15),
                              decoration: const InputDecoration(
                                hintText: "Pesan...",
                                hintStyle: TextStyle(color: kTextSub),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding:
                                    EdgeInsets.symmetric(vertical: 10),
                                filled: false,
                              ),
                              onSubmitted: (_) {
                                _send(text: _controller.text);
                                _controller.clear();
                              },
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.attach_file_rounded,
                                color: kTextSub, size: 22),
                            onPressed: _showAttachMenu,
                          ),
                          IconButton(
                            icon: const Icon(Icons.camera_alt_rounded,
                                color: kTextSub, size: 22),
                            onPressed: () => _pickImage(),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _controller,
                    builder: (_, value, __) {
                      final hasText = value.text.trim().isNotEmpty;
                      return GestureDetector(
                        onTap: hasText
                            ? () {
                                _send(text: _controller.text);
                                _controller.clear();
                              }
                            : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: hasText ? kAccent : kSurface2,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            hasText ? Icons.send_rounded : Icons.mic_rounded,
                            color: hasText ? Colors.white : kTextSub,
                            size: 20,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageContent extends StatelessWidget {
  final Message msg;
  const _MessageContent({required this.msg});

  @override
  Widget build(BuildContext context) {
    switch (msg.type) {
      case MessageType.image:
        return GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => _FullImageScreen(url: msg.fileUrl!),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: CachedNetworkImage(
              imageUrl: msg.fileUrl!,
              width: 220,
              height: 220,
              fit: BoxFit.cover,
              placeholder: (_, __) => const SizedBox(
                width: 220,
                height: 220,
                child: Center(
                    child: CircularProgressIndicator(color: kAccent)),
              ),
              errorWidget: (_, __, ___) =>
                  const Icon(Icons.broken_image, size: 60, color: kTextSub),
            ),
          ),
        );

      case MessageType.file:
        final mime = lookupMimeType(msg.fileName ?? '') ?? '';
        final icon = mime.contains('pdf')
            ? Icons.picture_as_pdf_rounded
            : Icons.insert_drive_file_rounded;
        return Container(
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
                child: Text(
                  msg.fileName ?? "File",
                  style:
                      const TextStyle(fontSize: 13, color: kTextPrimary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );

      default:
        return Text(
          msg.text,
          style:
              const TextStyle(fontSize: 15, color: kTextPrimary, height: 1.4),
        );
    }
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
          child: CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.contain,
          ),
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
          Text(label,
              style: const TextStyle(fontSize: 12, color: kTextSub)),
        ],
      ),
    );
  }
}
