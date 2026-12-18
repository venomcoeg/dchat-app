import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:mime/mime.dart';

/// Hasil upload yang disimpan ke dalam pesan Firestore.
class ChatAttachment {
  final String url;
  final String name;
  final String mimeType;
  final bool isImage;

  ChatAttachment({
    required this.url,
    required this.name,
    required this.mimeType,
  }) : isImage = mimeType.startsWith('image/');
}

/// Upload lampiran ke Firebase Storage (bukan secret di sisi klien).
class StorageService {
  static final FirebaseStorage _storage = FirebaseStorage.instance;

  static Future<ChatAttachment> uploadChatFile({
    required File file,
    required String roomId,
    required String uid,
    String? fileName,
    void Function(double progress)? onProgress,
  }) async {
    final name = fileName?.trim().isNotEmpty == true
        ? fileName!.trim()
        : file.path.split(Platform.pathSeparator).last;
    final unique = DateTime.now().microsecondsSinceEpoch.toString();
    final path = 'chat_files/$roomId/$uid/$unique/$name';
    final ref = _storage.ref(path);
    final mimeType = lookupMimeType(file.path) ?? 'application/octet-stream';

    final task = ref.putFile(
      file,
      SettableMetadata(contentType: mimeType),
    );

    if (onProgress != null) {
      task.snapshotEvents.listen((snapshot) {
        final total = snapshot.totalBytes;
        if (total > 0) {
          onProgress(snapshot.bytesTransferred / total);
        }
      });
    }

    await task;
    final url = await ref.getDownloadURL();

    return ChatAttachment(
      url: url,
      name: name,
      mimeType: mimeType,
    );
  }
}
