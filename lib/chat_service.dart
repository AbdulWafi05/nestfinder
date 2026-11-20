import 'dart:async';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'auth_service.dart' show AuthException;
import 'notification_service.dart' show LiveHub;

const kMaxChatImageBytes = 10 * 1024 * 1024;
const kMaxChatVideoBytes = 50 * 1024 * 1024;

class ChatConversation {
  final String id, otherId, otherName;
  final String? propertyId, propertyTitle, lastMessage;
  final DateTime lastAt;
  final int unread;

  ChatConversation.fromMap(Map<String, dynamic> m)
    : id = m['conv_id'].toString(),
      otherId = m['other_id'].toString(),
      otherName = (m['other_name'] ?? 'User').toString(),
      propertyId = m['property_id']?.toString(),
      propertyTitle = m['property_title']?.toString(),
      lastMessage = m['last_message']?.toString(),
      lastAt =
          DateTime.tryParse((m['last_message_at'] ?? '').toString())
              ?.toLocal() ??
          DateTime.now(),
      unread = (m['unread'] as num?)?.toInt() ?? 0;
}

class ChatMessage {
  final String id, senderId;
  final String? body, mediaUrl, mediaType; // mediaType: image | video
  final DateTime createdAt;
  final DateTime? readAt;

  ChatMessage.fromMap(Map<String, dynamic> m)
    : id = m['id'].toString(),
      senderId = m['sender_id'].toString(),
      body = m['body']?.toString(),
      mediaUrl = m['media_url']?.toString(),
      mediaType = m['media_type']?.toString(),
      createdAt =
          DateTime.tryParse((m['created_at'] ?? '').toString())?.toLocal() ??
          DateTime.now(),
      readAt = DateTime.tryParse((m['read_at'] ?? '').toString())?.toLocal();

  bool get isImage => mediaType == 'image' && mediaUrl != null;
  bool get isVideo => mediaType == 'video' && mediaUrl != null;
}

class ChatService {
  ChatService._();
  static sb.SupabaseClient get _db => sb.Supabase.instance.client;

  static String get myId {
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
      throw const AuthException(
        'The server took too long. Check your connection.',
      );
    }
  }

  /// Starts (or reopens) a chat with a landlord about a property.
  static Future<String> openWith({
    required String landlordId,
    String? propertyId,
  }) => _run(() async {
    final r = await _db.rpc(
      'get_or_create_conversation',
      params: {'p_landlord': landlordId, 'p_property': propertyId},
    );
    return r.toString();
  });

  static Future<List<ChatConversation>> conversations() => _run(() async {
    final rows = await _db.rpc('my_conversations');
    return (rows as List)
        .map((r) => ChatConversation.fromMap(Map<String, dynamic>.from(r)))
        .toList();
  });

  static Future<ChatConversation?> conversation(String id) async {
    final all = await conversations();
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Live messages of one chat, oldest first. Emits on every new message.
  static Stream<List<ChatMessage>> messages(String conversationId) => _db
      .from('messages')
      .stream(primaryKey: ['id'])
      .eq('conversation_id', conversationId)
      .order('created_at', ascending: true)
      .map((rows) => rows.map(ChatMessage.fromMap).toList());

  static Future<void> sendText(String conversationId, String text) =>
      _run(() async {
        final t = text.trim();
        if (t.isEmpty) return;
        await _db.from('messages').insert({
          'conversation_id': conversationId,
          'sender_id': myId,
          'body': t,
        });
      });

  static String _ext(String name) {
    final parts = name.toLowerCase().split('.');
    return parts.length > 1 ? parts.last : '';
  }

  static String _mime(String ext, bool video) {
    if (video) {
      return switch (ext) {
        'mov' => 'video/quicktime',
        'webm' => 'video/webm',
        _ => 'video/mp4',
      };
    }
    return switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => 'image/jpeg',
    };
  }

  /// Uploads a photo or video, then sends it as a message.
  static Future<void> sendMedia(
    String conversationId,
    PlatformFile file, {
    required bool video,
  }) => _run(() async {
    final bytes = file.bytes;
    if (bytes == null) throw const AuthException('Could not read the file');
    final max = video ? kMaxChatVideoBytes : kMaxChatImageBytes;
    if (bytes.length > max) {
      throw AuthException(
        video ? 'Videos can be up to 50 MB' : 'Photos can be up to 10 MB',
      );
    }
    final ext = _ext(file.name);
    final safeExt = ext.isEmpty ? (video ? 'mp4' : 'jpg') : ext;
    final path =
        '$conversationId/${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(1 << 30)}.$safeExt';
    await _db.storage
        .from('chat-media')
        .uploadBinary(
          path,
          bytes,
          fileOptions: sb.FileOptions(contentType: _mime(safeExt, video)),
        );
    final url = _db.storage.from('chat-media').getPublicUrl(path);
    await _db.from('messages').insert({
      'conversation_id': conversationId,
      'sender_id': myId,
      'media_url': url,
      'media_type': video ? 'video' : 'image',
    });
  }, secs: 180);

  static Future<void> markRead(String conversationId) async {
    try {
      await _db.rpc('mark_conversation_read', params: {'p_conv': conversationId});
      await LiveHub.refreshCounts();
    } catch (_) {}
  }
}
