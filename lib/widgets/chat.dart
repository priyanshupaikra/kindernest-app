import 'skeleton.dart';
import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/format.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import 'common.dart';

final _msgsProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, path) async {
  final r = await ref.read(apiProvider).get(path);
  return asList(r['messages']);
});

({String? photo, String text}) parseChatBody(String body) {
  final m = RegExp(r'^\[PHOTO:([^\]]*)\]\n?').firstMatch(body);
  if (m == null) return (photo: null, text: body);
  return (photo: m.group(1), text: body.substring(m.end));
}

/// Chat pane styled like the web StaffChatInbox: surface/40 background, purple-gradient
/// own bubbles (bottom-right corner small), bordered others, name + role chip, photo
/// support, time + done_all, camera + pill input + send.
class ChatThreadView extends ConsumerStatefulWidget {
  const ChatThreadView({super.key, required this.messagesPath, required this.sendPath, this.sendExtra = const {}, this.placeholder = 'Type a message...'});
  final String messagesPath, sendPath, placeholder;
  final Map<String, dynamic> sendExtra;
  @override
  ConsumerState<ChatThreadView> createState() => _ChatThreadViewState();
}

class _ChatThreadViewState extends ConsumerState<ChatThreadView> {
  final _c = TextEditingController();
  final _scroll = ScrollController();
  Timer? _poll;
  bool _sending = false;
  int _lastLen = -1;
  String? _photoUrl;

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => ref.invalidate(_msgsProvider(widget.messagesPath)));
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  final List<Map<String, dynamic>> _pending = [];

  Future<void> _send() async {
    final t = _c.text.trim();
    if (t.isEmpty && _photoUrl == null) return;
    final photo = _photoUrl;
    final body = photo != null ? '[PHOTO:$photo]${t.isNotEmpty ? '\n$t' : ''}' : t;
    // Optimistic: show the bubble and clear the input immediately.
    final local = <String, dynamic>{
      'id': 'local-${DateTime.now().microsecondsSinceEpoch}',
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
    try {
      await ref.read(apiProvider).post(widget.sendPath, {...widget.sendExtra, 'body': body});
      try {
        await ref.refresh(_msgsProvider(widget.messagesPath).future); // ignore: unused_result
      } catch (_) {}
      if (mounted) setState(() => _pending.remove(local));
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

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final msgs = ref.watch(_msgsProvider(widget.messagesPath));
    return Column(children: [
      Expanded(
        child: Container(
          child: msgs.when(
            loading: () => const SkeletonChat(),
            error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(_msgsProvider(widget.messagesPath))),
            data: (server) {
              final l = [...server, ..._pending];
              if (l.length != _lastLen) {
                _lastLen = l.length;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
                });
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
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .82),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
                                  constraints: const BoxConstraints(maxHeight: 224),
                                  child: CachedNetworkImage(imageUrl: parsed.photo!, width: double.infinity, fit: BoxFit.cover, errorWidget: (_, __, ___) => const Icon(Icons.broken_image_outlined)),
                                ),
                              ),
                            ),
                          if (parsed.text.isNotEmpty)
                            Text(parsed.text, style: TextStyle(fontSize: 14, height: 1.3, color: mine ? Colors.white : g.text)),
                          const SizedBox(height: 1),
                          Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.end, children: [
                            Text(fmtTime(m['createdAt']), style: TextStyle(fontSize: 10, color: mine ? Colors.white.withValues(alpha: .75) : g.muted)),
                            if (mine) ...[const SizedBox(width: 4), Icon(m['_pending'] == true ? Icons.access_time : Icons.done_all, size: 13, color: Colors.white.withValues(alpha: .75))],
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
      Container(
        padding: EdgeInsets.fromLTRB(12, 6, 12, 14 + MediaQuery.of(context).padding.bottom),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _c,
              minLines: 1,
              maxLines: 4,
              onSubmitted: (_) => _send(),
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: widget.placeholder,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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
