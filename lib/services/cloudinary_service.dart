import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:mime/mime.dart';
import 'package:uuid/uuid.dart';

class CloudinaryService {
  static String get _cloudName =>
      dotenv.env['CLOUDINARY_CLOUD_NAME'] ?? '';
  static String get _apiKey =>
      dotenv.env['CLOUDINARY_API_KEY'] ?? '';
  static String get _apiSecret =>
      dotenv.env['CLOUDINARY_API_SECRET'] ?? '';

  /// Upload file ke Cloudinary, kembalikan URL publik.
  static Future<String> uploadFile(File file, {String? fileName}) async {
    final mime = lookupMimeType(file.path) ?? 'application/octet-stream';
    final isImage = mime.startsWith('image/');
    final resourceType = isImage ? 'image' : 'raw';

    final timestamp =
        (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString();
    final publicId = fileName ?? const Uuid().v4();

    // Tanda tangan
    final toSign =
        'public_id=$publicId&timestamp=$timestamp$_apiSecret';
    final signature =
        sha1.convert(utf8.encode(toSign)).toString();

    final uri = Uri.parse(
        'https://api.cloudinary.com/v1_1/$_cloudName/$resourceType/upload');

    final request = http.MultipartRequest('POST', uri)
      ..fields['api_key'] = _apiKey
      ..fields['timestamp'] = timestamp
      ..fields['public_id'] = publicId
      ..fields['signature'] = signature
      ..files.add(await http.MultipartFile.fromPath('file', file.path,
          filename: publicId));

    final response = await request.send();
    final body = jsonDecode(await response.stream.bytesToString());

    if (response.statusCode != 200) {
      throw Exception('Upload gagal: ${body['error']?['message']}');
    }

    return body['secure_url'] as String;
  }
}
