import 'dart:async';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'auth_service.dart' show AuthException;
import 'profile_service.dart' show Property;

/// Largest listing video the app accepts (the bucket allows the same).
const kMaxListingVideoBytes = 50 * 1024 * 1024;

class MyListing {
  final Property property;
  final bool approved;
  final String? rejectionReason; // set when an admin rejected the listing
  const MyListing(this.property, this.approved, [this.rejectionReason]);
}

class LandlordListingService {
  LandlordListingService._();
  static sb.SupabaseClient get _db => sb.Supabase.instance.client;

  static String get _uid {
    final id = _db.auth.currentUser?.id;
    if (id == null) throw const AuthException('Please sign in first');
    return id;
  }

  static Future<T> _run<T>(Future<T> Function() job, {int secs = 30}) async {
    try {
      return await job().timeout(Duration(seconds: secs));
    } on sb.StorageException catch (e) {
      throw AuthException('Upload failed: ${e.message}');
    } on sb.PostgrestException catch (e) {
      throw AuthException(e.message);
    } on TimeoutException {
      throw const AuthException('The server took too long. Check your connection.');
    }
  }

  static Future<List<MyListing>> myListings() => _run(() async {
    final rows = await _db
        .from('properties')
        .select()
        .eq('landlord_id', _uid)
        .order('created_at', ascending: false);
    return rows
        .map(
          (r) => MyListing(
            Property.fromMap(r),
            (r['is_approved'] as bool?) ?? false,
            r['rejection_reason'] as String?,
          ),
        )
        .toList();
  });

  static Future<void> setAvailable(String id, bool on) => _run(() async {
    await _db.from('properties').update({'is_available': on}).eq('id', id).eq('landlord_id', _uid);
  });

  static Future<void> delete(String id) => _run(() async {
    await _db.from('properties').delete().eq('id', id).eq('landlord_id', _uid);
  });

  static String _ext(String n) {
    final e = n.toLowerCase().split('.').last;
    return const ['png', 'webp'].contains(e) ? e : 'jpg';
  }

  /// Uploads the photos, then inserts the listing as "waiting for review".
  static Future<void> post({
    required Map<String, dynamic> fields,
    required List<PlatformFile> photos,
    PlatformFile? video,
  }) => _run(() async {
    final uid = _uid;
    final urls = <String>[];
    final stamp = DateTime.now().millisecondsSinceEpoch;
    for (var i = 0; i < photos.length; i++) {
      final bytes = photos[i].bytes;
      if (bytes == null) throw const AuthException('Could not read a photo');
      final ext = _ext(photos[i].name);
      final path = '$uid/${stamp}_${i}_${Random().nextInt(1 << 20)}.$ext';
      await _db.storage.from('property-images').uploadBinary(
            path,
            bytes,
            fileOptions: sb.FileOptions(
              contentType: ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg',
            ),
          );
      urls.add(_db.storage.from('property-images').getPublicUrl(path));
    }
    String? videoUrl;
    if (video != null) {
      final bytes = video.bytes;
      if (bytes == null) throw const AuthException('Could not read the video');
      if (bytes.length > kMaxListingVideoBytes) {
        throw const AuthException('The video is larger than 50 MB');
      }
      final name = video.name.toLowerCase();
      final vext = name.endsWith('.mov')
          ? 'mov'
          : name.endsWith('.webm')
          ? 'webm'
          : 'mp4';
      final vpath = '$uid/${stamp}_${Random().nextInt(1 << 20)}.$vext';
      await _db.storage.from('property-videos').uploadBinary(
            vpath,
            bytes,
            fileOptions: sb.FileOptions(
              contentType: vext == 'mov'
                  ? 'video/quicktime'
                  : vext == 'webm'
                  ? 'video/webm'
                  : 'video/mp4',
            ),
          );
      videoUrl = _db.storage.from('property-videos').getPublicUrl(vpath);
    }
    final row = {
      ...fields,
      if (videoUrl != null) 'video_url': videoUrl,
      'landlord_id': uid,
      'is_approved': false, // admin reviews it first
      'is_available': true,
      'images': urls,
      'image_url': urls.isEmpty ? null : urls.first,
    };
    try {
      await _db.from('properties').insert(row);
    } on sb.PostgrestException catch (e) {
      // The house rules columns come from supabase/house_rules_compatibility.sql.
      // If that file was not run yet, still post the listing without them.
      final m = e.message.toLowerCase();
      if (!m.contains('house_rules') && !m.contains('lifestyle')) rethrow;
      await _db.from('properties').insert(
        Map.of(row)..remove('house_rules')..remove('lifestyle'),
      );
    }
    // "Your listing is waiting for review" email. Never fails the post.
    try {
      await _db.functions.invoke(
        'report-email',
        body: {'event': 'listing_submitted'},
      );
    } catch (_) {}
  }, secs: 300); // photos + a video can take a while on mobile data
}
