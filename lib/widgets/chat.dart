import 'skeleton.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/format.dart';
import '../core/media_upload.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import 'common.dart';

({String? photo, String text}) parseChatBody(String body) {
  final m = RegExp(r'^\[PHOTO:([^\]]*)\]\n?').firstMatch(body);
  if (m == null) return (photo: null, text: body);
  return (photo: m.group(1), text: body.substring(m.end));
}

/// Chat pane styled like the web StaffChatInbox: surface/40 background, purple-gradient
/// own bubbles (bottom-right corner small), bordered others, name + role chip, photo
/// support, time + ticks, camera + pill input + send.
///
/// Behaves like a messenger: new messages arrive over the realtime socket and are fetched
/// incrementally (`?after=`), sends are optimistic and idempotent (`client_msg_id`), the
/// ticks show sent / read, and the thread is marked read while it is open.
class ChatThreadView extends ConsumerStatefulWidget {
  const ChatThreadView({super.key, required this.messagesPath, required this.sendPath, this.sendExtra = const {}, this.placeholder = 'Type a message...'});
  final String messagesPath, sendPath, placeholder;
  final Map<String, dynamic> sendExtra;
  @override
  ConsumerState<ChatThreadView> createState() => _ChatThreadViewState();
}

class _ChatThreadViewState extends ConsumerState<ChatThreadView> {
  static const _uuid = Uuid();
  final _c = TextEditingController();
  final _scroll = ScrollController();
  StreamSubscription<Map<String, dynamic>>? _rt;
  final bool _sending = false;
  bool _uploadingPhoto = false;
  int _lastLen = -1;
  String? _photoUrl;

  final List<Map<String, dynamic>> _server = [];
  final List<Map<String, dynamic>> _pending = [];
  final Set<String> _deliveredIds = {};
  String? _peerReadAt;
  bool _loading = true;
  Object? _error;
  bool _fetching = false;
  String? _lastReadSentFor;

  String get _threadId {
    final m = RegExp(r'/threads/([^/]+)/messages').firstMatch(widget.messagesPath);
    return m?.group(1) ?? '';
  }

  String get _readPath => widget.messagesPath.replaceFirst(RegExp(r'/messages$'), '/read');
  String? get _myId => ref.read(authStateProvider).session?.userId;

  @override
  void initState() {
    super.initState();
    _load(full: true);
    _rt = ref.read(realtimeProvider).events.listen(_onEvent);
  }

  @override
  void didUpdateWidget(covariant ChatThreadView old) {
    super.didUpdateWidget(old);
    if (old.messagesPath != widget.messagesPath) {
      _server.clear();
      _pending.clear();
      _deliveredIds.clear();
      _peerReadAt = null;
      _loading = true;
      _error = null;
      _lastLen = -1;
      _lastReadSentFor = null;
      _load(full: true);
    }
  }

  @override
  void dispose() {
    _rt?.cancel();
    _c.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onEvent(Map<String, dynamic> e) {
    final type = e['type'];
    if (type == 'connected') {
      _load(); // fill any gap from while the socket was down
      return;
    }
    final p = e['payload'];
    if (p is! Map || '${p['thread_id']}' != _threadId) return;

    if (type == 'msg.ack') {
      final cmid = '${p['client_msg_id'] ?? ''}';
      final msgId = '${p['message_id'] ?? ''}';
      if (cmid.isEmpty || msgId.isEmpty) return;
      final idx = _pending.indexWhere((m) => '${m['client_msg_id']}' == cmid);
      if (idx != -1 && mounted) {
        setState(() {
          final confirmed = Map<String, dynamic>.from(_pending.removeAt(idx));
          confirmed['id'] = msgId;
          confirmed['createdAt'] = '${p['created_at'] ?? confirmed['createdAt']}';
          confirmed['_pending'] = false;
          if (!_server.any((m) => m['id'] == msgId)) {
            _server.add({...confirmed, 'sender_name': ref.read(authStateProvider).session?.fullName ?? ''});
            _server.sort((a, b) => _t(a).compareTo(_t(b)));
          }
        });
      }
      return;
    }

    if (type == 'chat.receipt') {
      final status = '${p['status'] ?? ''}';
      final msgId = '${p['message_id'] ?? ''}';
      if (status == 'DELIVERED' && msgId.isNotEmpty && mounted) {
        setState(() => _deliveredIds.add(msgId));
      } else if (status == 'READ' && mounted) {
        setState(() => _peerReadAt = '${p['timestamp'] ?? DateTime.now().toUtc().toIso8601String()}');
      }
      return;
    }

    if (type == 'chat.read') {
      if ('${p['user_id']}' != _myId && p['read_at'] != null) {
        setState(() => _peerReadAt = '${p['read_at']}');
      }
    } else if (type == 'chat.message') {
      final msgId = '${p['message_id'] ?? ''}';
      if (msgId.isNotEmpty && '${p['sender_id'] ?? ''}' != _myId) {
        ref.read(realtimeProvider).sendDeliveryAck(messageId: msgId, threadId: _threadId);
      }
      final known = _server.any((m) => m['id'] == msgId);
      if (known) return;
      if (p['body'] != null && p['created_at'] != null && msgId.isNotEmpty) {
        setState(() {
          _server.add({
            'id': msgId,
            'body': p['body'],
            'is_mine': '${p['sender_id']}' == _myId,
            'createdAt': '${p['created_at']}',
            'sender_name': '${p['sender_name'] ?? ''}',
            'sender_role': '${p['sender_role'] ?? ''}',
          });
          _server.sort((a, b) => _t(a).compareTo(_t(b)));
        });
        _markReadIfNeeded();
      } else {
        // Events carrying created_at are new messages (cheap incremental fetch);
        // others (reactions) need a full refresh.
        _load(full: p['created_at'] == null);
      }
    }
  }

  DateTime _t(Map<String, dynamic> m) => DateTime.tryParse('${m['createdAt']}') ?? DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> _load({bool full = false}) async {
    if (_fetching || _threadId.isEmpty) return;
    _fetching = true;
    try {
      final after = (!full && _server.isNotEmpty) ? '${_server.last['createdAt']}' : null;
      final r = await ref.read(apiProvider).get(widget.messagesPath, query: after == null ? null : {'after': after});
      if (!mounted) return;
      final incoming = asList(r['messages']);
      setState(() {
        if (after == null) {
          _server
            ..clear()
            ..addAll(incoming);
        } else {
          final ids = _server.map((m) => m['id']).toSet();
          _server.addAll(incoming.where((m) => !ids.contains(m['id'])));
          _server.sort((a, b) => _t(a).compareTo(_t(b)));
        }
        // A pending bubble whose server twin has arrived is no longer needed.
        _pending.removeWhere((p) => _server.any((m) => m['id'] == p['_server_id']));
        if (r['peer_read_at'] != null) _peerReadAt = '${r['peer_read_at']}';
        _loading = false;
        _error = null;
      });
      _markReadIfNeeded();
    } catch (e) {
      if (!mounted) return;
      if (_server.isEmpty) setState(() { _loading = false; _error = e; });
    } finally {
      _fetching = false;
    }
  }

  void _markReadIfNeeded() {
    if (_server.isEmpty) return;
    final last = _server.last;
    if (last['is_mine'] == true) return;
    final id = '${last['id']}';
    if (_lastReadSentFor == id) return;
    _lastReadSentFor = id;
    final rt = ref.read(realtimeProvider);
    if (rt.isConnected) {
      rt.sendReadReceipt(threadId: _threadId, messageId: id);
    } else {
      ref.read(apiProvider).post(_readPath, {}).catchError((_) {
        _lastReadSentFor = null;
        return null;
      });
    }
  }

  Widget _tick(Map<String, dynamic> m) {
    if (m['_pending'] == true) {
      return Icon(Icons.access_time, size: 13, color: Colors.white.withValues(alpha: .75));
    }
    final read = _peerReadAt != null && _t(m).isBefore(DateTime.tryParse(_peerReadAt!)?.add(const Duration(milliseconds: 1)) ?? DateTime(1970));
    if (read) {
      return const Icon(Icons.done_all, size: 13, color: Color(0xFF7DD3FC));
    }
    final delivered = _deliveredIds.contains('${m['id']}');
    return Icon(delivered ? Icons.done_all : Icons.done, size: 13, color: Colors.white.withValues(alpha: .75));
  }

  Future<void> _send() async {
    final t = _c.text.trim();
    if (t.isEmpty && _photoUrl == null) return;
    final photo = _photoUrl;
    final body = photo != null ? '[PHOTO:$photo]${t.isNotEmpty ? '\n$t' : ''}' : t;
    final cmid = _uuid.v4();
    // Optimistic: show the bubble and clear the input immediately.
    final local = <String, dynamic>{
      'id': 'local-$cmid',
      'client_msg_id': cmid,
      'body': body,
      'is_mine': true,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'sender_name': '',
      'sender_role': '',
      '_pending': true,
    };
    setState(() {
      _pending.add(local);
      _photoUrl = null;
    });
    _c.clear();
    _jumpToEnd();

    final rt = ref.read(realtimeProvider);
    if (rt.isConnected && widget.sendExtra.isEmpty && _threadId.isNotEmpty) {
      rt.sendChatMessage(clientMsgId: cmid, threadId: _threadId, body: body);
      return;
    }

    try {
      final sent = await ref.read(apiProvider).post(widget.sendPath, {...widget.sendExtra, 'body': body, 'client_msg_id': cmid});
      if (!mounted) return;
      // Replace the pending bubble with the confirmed row right away (no refetch round-trip).
      final confirmed = <String, dynamic>{
        ...local,
        'id': sent['id'],
        'createdAt': '${sent['createdAt'] ?? local['createdAt']}',
        '_pending': false,
      };
      setState(() {
        _pending.remove(local);
        if (!_server.any((m) => m['id'] == confirmed['id'])) {
          _server.add({...confirmed, 'sender_name': ref.read(authStateProvider).session?.fullName ?? ''});
          _server.sort((a, b) => _t(a).compareTo(_t(b)));
        }
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _pending.remove(local));
      _c.text = t;
      _photoUrl = photo;
      toast(context, e.message, error: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _pending.remove(local));
      _c.text = t;
      _photoUrl = photo;
      toast(context, 'Message not sent. Check your connection.', error: true);
    }
  }

  void _jumpToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _pickPhoto() async {
    if (_uploadingPhoto) return;
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null || !mounted) return;
    setState(() => _uploadingPhoto = true);
    try {
      final uploaded = await uploadPicked(ref.read(apiProvider), picked);
      if (!mounted) return;
      setState(() => _photoUrl = uploaded.signedUrl);
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (_) {
      if (mounted) toast(context, 'Photo upload failed.', error: true);
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    return Column(children: [
      Expanded(
        child: Container(
          child: Builder(
            builder: (context) {
              if (_loading) return const SkeletonChat();
              if (_error != null && _server.isEmpty) {
                return ErrorView(error: _error!, onRetry: () { setState(() { _loading = true; _error = null; }); _load(full: true); });
              }
              final l = [..._server, ..._pending];
              if (l.length != _lastLen) {
                _lastLen = l.length;
                _jumpToEnd();
              }
              if (l.isEmpty) {
                return Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(color: g.elevated, border: Border.all(color: g.border), borderRadius: BorderRadius.circular(16)),
                    child: Text('No messages yet.', style: TextStyle(fontSize: 12, color: g.muted)),
                  ),
                );
              }
              return ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                itemCount: l.length,
                itemBuilder: (_, i) {
                  final m = l[i];
                  final mine = m['is_mine'] == true;
                  final parsed = parseChatBody('${m['body']}');
                  // Roomier spacing: 12px between messages, 18px when the sender changes.
                  final nextMine = i + 1 < l.length ? l[i + 1]['is_mine'] == true : mine;
                  return Padding(
                    padding: EdgeInsets.only(bottom: nextMine == mine ? 12 : 18),
                    child: Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .75),
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          gradient: mine ? G.pillGradient : null,
                          color: mine ? null : g.elevated,
                          border: mine ? null : Border.all(color: g.border),
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(mine ? 12 : 0),
                            topRight: Radius.circular(mine ? 0 : 12),
                            bottomLeft: const Radius.circular(12),
                            bottomRight: const Radius.circular(12),
                          ),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .04), blurRadius: 2, offset: const Offset(0, 1))],
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          if (!mine)
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            Flexible(
                              child: Text('${m['sender_name']}',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: mine ? Colors.white.withValues(alpha: .95) : g.primary)),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: mine ? Colors.white.withValues(alpha: .2) : g.surface,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text('${m['sender_role']}', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w500, color: mine ? Colors.white : g.muted)),
                            ),
                          ]),
                          if (parsed.photo != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6, top: 2),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(maxHeight: 150),
                                  child: CachedNetworkImage(imageUrl: parsed.photo!, width: double.infinity, fit: BoxFit.cover, errorWidget: (_, __, ___) => const Icon(Icons.broken_image_outlined)),
                                ),
                              ),
                            ),
                          if (parsed.text.isNotEmpty)
                            Text(parsed.text, style: TextStyle(fontSize: 12.5, height: 1.3, color: mine ? Colors.white : g.text)),
                          const SizedBox(height: 1),
                          Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.end, children: [
                            Text(fmtTime(m['createdAt']), style: TextStyle(fontSize: 10, color: mine ? Colors.white.withValues(alpha: .75) : g.muted)),
                            if (mine) ...[const SizedBox(width: 4), _tick(m)],
                          ]),
                        ]),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
      if (_photoUrl != null)
        Container(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          decoration: BoxDecoration(color: g.surfaceAlt, border: Border(top: BorderSide(color: g.border))),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: CachedNetworkImage(imageUrl: _photoUrl!, width: 44, height: 44, fit: BoxFit.cover),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text('Photo ready to send', style: TextStyle(fontSize: 12, color: g.muted))),
            IconButton(
              icon: Icon(Icons.close, size: 18, color: g.muted),
              onPressed: () => setState(() => _photoUrl = null),
            ),
          ]),
        ),
      Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(color: g.elevated, border: Border(top: BorderSide(color: g.border))),
        child: Row(children: [
          GestureDetector(
            onTap: _pickPhoto,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: g.surface, shape: BoxShape.circle),
              child: _uploadingPhoto
                  ? Padding(padding: const EdgeInsets.all(10), child: CircularProgressIndicator(strokeWidth: 2, color: g.primary))
                  : Icon(Icons.photo_camera_outlined, size: 19, color: g.primary),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _c,
              minLines: 1,
              maxLines: 3,
              onSubmitted: (_) => _send(),
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: widget.placeholder,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: g.border)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: g.border)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: g.primary)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _send,
            child: Opacity(
              opacity: _sending ? .5 : 1,
              child: Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(gradient: G.pillGradient, shape: BoxShape.circle),
                child: _sending
                    ? const Padding(padding: EdgeInsets.all(11), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send, size: 18, color: Colors.white),
              ),
            ),
          ),
        ]),
      ),
    ]);
  }
}
