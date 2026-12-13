import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'auth_service.dart' show AuthException;
import 'chat_service.dart';
import 'home_pages.dart' show toast;
import 'notification_service.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'ui_bits.dart';
import 'video_widgets.dart';

String _clock(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String _when(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return _clock(d);
  if (diff == 1) return 'Yesterday';
  if (diff < 7) {
    return const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1];
  }
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

/// Opens (or creates) the chat with a landlord, e.g. from a property page.
Future<void> startChat(
  BuildContext context, {
  required String landlordId,
  String? propertyId,
  String? title,
  String? subtitle,
}) async {
  try {
    final id = await ChatService.openWith(
      landlordId: landlordId,
      propertyId: propertyId,
    );
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatPage(id, title: title ?? 'Chat', subtitle: subtitle),
      ),
    );
  } on AuthException catch (e) {
    if (context.mounted) toast(context, e.message);
  }
}

/// Registered so a tapped notification can open its chat.
void registerChatOpener() {
  openChatById = (cid) async {
    final nav = appNavKey.currentState;
    if (nav == null) return;
    final c = await ChatService.conversation(cid);
    nav.push(
      MaterialPageRoute(
        builder: (_) => ChatPage(
          cid,
          title: c?.otherName ?? 'Chat',
          subtitle: c?.propertyTitle,
        ),
      ),
    );
  };
}

// ===========================================================================
// Chat list (opened from the chat icon on the dashboard)
// ===========================================================================
class ConversationsPage extends StatefulWidget {
  const ConversationsPage({super.key});
  @override
  State<ConversationsPage> createState() => _ConversationsPageState();
}

class _ConversationsPageState extends State<ConversationsPage> {
  List<ChatConversation> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    LiveHub.chatTick.addListener(_load); // a message arrived: refresh the list
    _load();
  }

  @override
  void dispose() {
    LiveHub.chatTick.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await ChatService.conversations();
      if (mounted) {
        setState(() {
          _items = r;
          _error = null;
        });
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Messages'), centerTitle: true),
    body: PageBody(
      child: _loading
          ? const SkeletonList()
          : _error != null
          ? ErrorState(_error!, _load)
          : _items.isEmpty
          ? const EmptyState(
              Icons.chat_bubble_outline_rounded,
              'No conversations yet.\nOpen a property and tap Chat to start one.',
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: _items.length,
                separatorBuilder: (_, __) =>
                    Divider(height: 1, indent: 76, color: context.line),
                itemBuilder: (_, i) {
                  final c = _items[i];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    leading: CircleAvatar(
                      radius: 26,
                      backgroundColor: kPrimary.withAlpha(30),
                      child: Text(
                        c.otherName.isEmpty ? '?' : c.otherName[0].toUpperCase(),
                        style: const TextStyle(
                          color: kPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    title: Text(
                      c.otherName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if ((c.propertyTitle ?? '').isNotEmpty)
                          Text(
                            c.propertyTitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: context.accent,
                            ),
                          ),
                        Text(
                          c.lastMessage ?? 'Say hello 👋',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: c.unread > 0
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _when(c.lastAt),
                          style: const TextStyle(fontSize: 11, color: kMuted),
                        ),
                        const SizedBox(height: 4),
                        if (c.unread > 0)
                          CircleAvatar(
                            radius: 10,
                            backgroundColor: kAccent,
                            child: Text(
                              '${c.unread > 99 ? '99+' : c.unread}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ChatPage(
                            c.id,
                            title: c.otherName,
                            subtitle: c.propertyTitle,
                          ),
                        ),
                      );
                      _load();
                    },
                  );
                },
              ),
            ),
    ),
  );
}

// ===========================================================================
// One conversation: live messages, photos and videos
// ===========================================================================
class ChatPage extends StatefulWidget {
  final String conversationId, title;
  final String? subtitle;
  const ChatPage(this.conversationId, {super.key, required this.title, this.subtitle});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  StreamSubscription<List<ChatMessage>>? _sub;
  List<ChatMessage> _msgs = [];
  bool _loaded = false, _sending = false, _uploading = false;
  String? _error;
  late final String _me = ChatService.myId;

  @override
  void initState() {
    super.initState();
    LiveHub.openConversationId = widget.conversationId;
    _sub = ChatService.messages(widget.conversationId).listen(
      (rows) {
        if (!mounted) return;
        setState(() {
          _msgs = rows;
          _loaded = true;
          _error = null;
        });
        if (rows.any((m) => m.senderId != _me && m.readAt == null)) {
          ChatService.markRead(widget.conversationId);
        }
      },
      onError: (_) {
        if (mounted) {
          setState(() {
            _loaded = true;
            _error = 'Could not load the messages';
          });
        }
      },
    );
    ChatService.markRead(widget.conversationId);
  }

  @override
  void dispose() {
    if (LiveHub.openConversationId == widget.conversationId) {
      LiveHub.openConversationId = null;
    }
    _sub?.cancel();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _sendText() async {
    final t = _text.text.trim();
    if (t.isEmpty || _sending) return;
    _text.clear();
    setState(() => _sending = true);
    try {
      await ChatService.sendText(widget.conversationId, t);
    } on AuthException catch (e) {
      if (mounted) {
        _text.text = t; // give the text back so nothing is lost
        toast(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _attach() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_outlined),
              title: const Text('Photo'),
              onTap: () => Navigator.pop(ctx, 'image'),
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined),
              title: const Text('Video (up to 50 MB)'),
              onTap: () => Navigator.pop(ctx, 'video'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final video = choice == 'video';
    final res = await FilePicker.platform.pickFiles(
      withData: true, // bytes are needed for upload (also works on web)
      type: video ? FileType.video : FileType.image,
    );
    final f = res?.files.firstOrNull;
    if (f == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      await ChatService.sendMedia(widget.conversationId, f, video: video);
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _viewImage(String url) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
        ),
        body: Center(
          child: InteractiveViewer(child: Image.network(url)),
        ),
      ),
    ),
  );

  Widget _bubble(ChatMessage m) {
    final mine = m.senderId == _me;
    final bg = mine ? kPrimary : context.soft;
    final fg = mine ? Colors.white : Theme.of(context).colorScheme.onSurface;
    Widget content;
    if (m.isImage) {
      content = GestureDetector(
        onTap: () => _viewImage(m.mediaUrl!),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(
            m.mediaUrl!,
            width: 220,
            fit: BoxFit.cover,
            loadingBuilder: (_, child, p) => p == null
                ? child
                : const SizedBox(
                    width: 220,
                    height: 140,
                    child: Shimmer(
                      child: Bone(width: 220, height: 140, radius: 12),
                    ),
                  ),
            errorBuilder: (_, __, ___) => const SizedBox(
              width: 220,
              height: 100,
              child: Center(child: Icon(Icons.broken_image_outlined)),
            ),
          ),
        ),
      );
    } else if (m.isVideo) {
      content = VideoTile(m.mediaUrl!, title: widget.title);
    } else {
      content = Text(
        m.body ?? '',
        style: TextStyle(color: fg, fontSize: 14.5, height: 1.3),
      );
    }
    final media = m.isImage || m.isVideo;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: media
            ? const EdgeInsets.all(4)
            : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(mine ? 14 : 3),
            bottomRight: Radius.circular(mine ? 3 : 14),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            content,
            Padding(
              padding: EdgeInsets.fromLTRB(media ? 6 : 0, 3, media ? 6 : 0, 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _clock(m.createdAt),
                    style: TextStyle(
                      fontSize: 10,
                      color: mine ? Colors.white70 : kMuted,
                    ),
                  ),
                  if (mine) ...[
                    const SizedBox(width: 3),
                    Icon(
                      m.readAt != null ? Icons.done_all_rounded : Icons.done_rounded,
                      size: 13,
                      color: m.readAt != null
                          ? const Color(0xFF9CE7B0)
                          : Colors.white70,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reversed = _msgs.reversed.toList(); // newest at the bottom
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: kPrimary.withAlpha(30),
              child: Text(
                widget.title.isEmpty ? '?' : widget.title[0].toUpperCase(),
                style: const TextStyle(
                  color: kPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if ((widget.subtitle ?? '').isNotEmpty)
                    Text(
                      widget.subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: kMuted),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: PageBody(
        child: Column(
          children: [
            Expanded(
              child: !_loaded
                  ? const SkeletonChat()
                  : _error != null
                  ? Center(child: Text(_error!))
                  : reversed.isEmpty
                  ? const EmptyState(
                      Icons.waving_hand_outlined,
                      'No messages yet.\nSend the first one!',
                    )
                  : ListView.builder(
                      controller: _scroll,
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                      itemCount: reversed.length,
                      itemBuilder: (_, i) => _bubble(reversed[i]),
                    ),
            ),
            if (_uploading) const LinearProgressIndicator(minHeight: 2),
            Container(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              decoration: BoxDecoration(
                color: context.card,
                border: Border(top: BorderSide(color: context.line)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Send a photo or video',
                    icon: Icon(Icons.add_circle_outline_rounded, color: context.accent),
                    onPressed: _uploading ? null : _attach,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _text,
                      minLines: 1,
                      maxLines: 5,
                      textInputAction: TextInputAction.newline,
                      maxLength: 1000, // stops huge pastes; no counter shown
                      decoration: const InputDecoration(
                        hintText: 'Type a message',
                        isDense: true,
                        counterText: '',
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Send',
                    icon: Icon(Icons.send_rounded, color: context.accent),
                    onPressed: _sending ? null : _sendText,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
