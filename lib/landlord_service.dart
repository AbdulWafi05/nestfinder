import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'auth_service.dart' show AuthException;

const kMaxDocBytes = 5 * 1024 * 1024;

String _safe(String n) => n.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

String _mime(String name) {
  final e = name.toLowerCase().split('.').last;
  return switch (e) {
    'pdf' => 'application/pdf',
    'png' => 'image/png',
    _ => 'image/jpeg',
  };
}

/// Saves the business details and uploads the documents.
/// No sign-in is needed: the table and bucket only allow INSERT for visitors
/// (see schema.sql), so nobody can read other people's applications.
Future<void> submitLandlordApplication({
  required String businessName,
  required String businessType,
  required String registrationNo,
  required String contactName,
  required String phone,
  required String email,
  required String address,
  required String description,
  required List<PlatformFile> files,
}) async {
  final db = sb.Supabase.instance.client;
  final folder =
      '${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(1 << 31)}';
  try {
    final paths = <String>[];
    for (final f in files) {
      final bytes = f.bytes;
      if (bytes == null) throw const AuthException('Could not read a file');
      final path = '$folder/${_safe(f.name)}';
      await db.storage
          .from('landlord-docs')
          .uploadBinary(
            path,
            bytes,
            fileOptions: sb.FileOptions(contentType: _mime(f.name)),
          );
      paths.add(path);
    }
    await db.from('landlord_applications').insert({
      'business_name': businessName.trim(),
      'business_type': businessType,
      'registration_no': registrationNo.trim(),
      'contact_name': contactName.trim(),
      'phone': phone.trim(),
      'email': email.trim().toLowerCase(),
      'address': address.trim(),
      'description': description.trim(),
      'document_paths': paths,
    }).timeout(const Duration(seconds: 60));
  } on sb.StorageException catch (e) {
    throw AuthException('Upload failed: ${e.message}');
  } on sb.PostgrestException catch (e) {
    throw AuthException(e.message);
  }
}
