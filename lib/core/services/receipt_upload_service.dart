import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class UploadedReceipt {
  const UploadedReceipt({required this.path, required this.sha256});
  final String path;
  final String sha256;
}

class ReceiptUploadService {
  const ReceiptUploadService(this._client);
  final SupabaseClient _client;

  Future<UploadedReceipt> uploadOrderReceipt({
    required String orderId,
    required Uint8List bytes,
    required String fileName,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthException('AUTH_REQUIRED');
    final extension = _extension(fileName);
    final hash = sha256.convert(bytes).toString();
    final path = '${user.id}/$orderId/$hash.$extension';
    await _client.storage
        .from('payment-receipts')
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            upsert: true,
            contentType: _contentType(extension),
          ),
        );
    return UploadedReceipt(path: path, sha256: hash);
  }

  Future<UploadedReceipt> uploadTopupReceipt({
    required String restaurantId,
    required Uint8List bytes,
    required String fileName,
  }) async {
    final extension = _extension(fileName);
    final hash = sha256.convert(bytes).toString();
    final path = 'topups/$restaurantId/$hash.$extension';
    await _client.storage
        .from('payment-receipts')
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            upsert: true,
            contentType: _contentType(extension),
          ),
        );
    return UploadedReceipt(path: path, sha256: hash);
  }

  String _extension(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    return switch (extension) {
      'jpg' || 'jpeg' => 'jpg',
      'png' => 'png',
      'webp' => 'webp',
      'pdf' => 'pdf',
      _ => 'jpg',
    };
  }

  String _contentType(String extension) => switch (extension) {
    'png' => 'image/png',
    'webp' => 'image/webp',
    'pdf' => 'application/pdf',
    _ => 'image/jpeg',
  };
}
