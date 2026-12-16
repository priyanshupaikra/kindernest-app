import '../../../widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../widgets/chat.dart';
import '../teacher_data.dart';

/// Web StaffChatInbox (mode TEACHER) in its stacked phone layout:
/// family thread list on top, selected chat pane below.
class ChatsView extends ConsumerStatefulWidget {
  const ChatsView({super.key});
  @override
  ConsumerState<ChatsView> createState() => _ChatsViewState();
}

class _ChatsViewState extends ConsumerState<ChatsView> {
  String? _selected;

  IconData _icon(String? t) => switch (t) { 'STAFF' => Icons.badge_outlined, 'ADMIN' => Icons.admin_panel_settings_outlined, _ => Icons.family_restroom };

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final q = ref.watch(teacherSearchProvider).trim().toLowerCase();
    final threadsAsync = ref.watch(teacherThreadsProvider);
    final all = threadsAsync.maybeWhen(data: (d) => d, orElse: () => <J>[]);
    final threads = all.where((t) => q.isEmpty || '${t['student_name']}'.toLowerCase().contains(q)).toList();
    final active = threads.where((t) => t['id'] == _selected).firstOrNull ?? threads.firstOrNull;

    return Column(children: [
      // ---- Thread list ----
      Expanded(
        flex: 2,
        child: Container(
          decoration: BoxDecoration(color: g.surfaceAlt, border: Border(bottom: BorderSide(color: g.border))),
          child: Column(children: [
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: g.border))),
              child: Row(children: [
                const Expanded(child: Text('Chats', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
                GestureDetector(
                  onTap: () => ref.invalidate(teacherThreadsProvider),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(color: g.surface, shape: BoxShape.circle),
                    child: Icon(Icons.refresh, size: 18, color: g.muted),
                  ),
                ),
              ]),
            ),
            Expanded(
              child: threadsAsync.isLoading && all.isEmpty
                  ? const SkeletonRows()
                  : threads.isEmpty
                      ? Center(child: Text(q.isEmpty ? 'No Teacher / Staff chats yet.' : 'No chats matching "$q".', style: TextStyle(fontSize: 12, color: g.muted)))
                      : ListView.builder(
                          padding: const EdgeInsets.all(4),
                          itemCount: threads.length,
                          itemBuilder: (_, i) {
                            final t = threads[i];
                            final sel = active?['id'] == t['id'];
                            final last = ((t['messages'] as List?)?.firstOrNull is Map) ? '${(t['messages'] as List).first['body']}' : '';
                            final unread = (t['unread_count'] ?? 0) as int;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: GestureDetector(
                                onTap: () => setState(() => _selected = t['id'] as String),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  decoration: BoxDecoration(
                                    gradient: sel ? G.pillGradient : null,
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: sel ? [BoxShadow(color: Colors.black.withValues(alpha: .08), blurRadius: 2, offset: const Offset(0, 1))] : null,
                                  ),
                                  child: Row(children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(color: sel ? Colors.white.withValues(alpha: .2) : const Color(0xFFA855F7).withValues(alpha: .15), shape: BoxShape.circle),
                                      child: Icon(_icon(t['recipient_type'] as String?), size: 20, color: sel ? Colors.white : const Color(0xFF9333EA)),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Row(children: [
                                          Expanded(child: Text('${t['student_name'] ?? 'Family Chat'}', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: sel ? Colors.white : g.text))),
                                          if (t['room_name'] != null) Text('${t['room_name']}', style: TextStyle(fontSize: 10, color: sel ? Colors.white.withValues(alpha: .8) : g.muted)),
                                        ]),
                                        Row(children: [
                                          Expanded(
                                            child: Text(last.isEmpty ? 'No messages yet' : (last.startsWith('[PHOTO:') ? '📷 Photo' : last),
                                                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: sel ? Colors.white.withValues(alpha: .8) : g.muted)),
                                          ),
                                          if (unread > 0)
                                            Container(
                                              margin: const EdgeInsets.only(left: 6),
                                              constraints: const BoxConstraints(minWidth: 20),
                                              height: 20,
                                              alignment: Alignment.center,
                                              padding: const EdgeInsets.symmetric(horizontal: 6),
                                              decoration: BoxDecoration(color: sel ? Colors.white : const Color(0xFF10B981), borderRadius: BorderRadius.circular(999)),
                                              child: Text('$unread', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: sel ? g.primary : Colors.white)),
                                            ),
                                        ]),
                                      ]),
                                    ),
                                  ]),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ]),
        ),
      ),
      // ---- Chat pane ----
      Expanded(
        flex: 3,
        child: active == null
            ? Center(child: Text('Select a chat to start messaging.', style: TextStyle(fontSize: 12, color: g.muted)))
            : Container(
                color: g.bg,
                child: Column(children: [
                  Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: g.elevated, border: Border(bottom: BorderSide(color: g.border))),
                    child: Row(children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: g.surface, shape: BoxShape.circle),
                        child: Icon(_icon(active['recipient_type'] as String?), size: 20, color: g.primary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${active['student_name'] ?? 'Family Chat'}${active['room_name'] != null ? ' · ${active['room_name']}' : ''}',
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                          Text(active['recipient_type'] == 'STAFF' ? 'Admin ↔ Teacher / Staff' : active['recipient_type'] == 'ADMIN' ? 'School Admin ↔ Teacher / Staff' : 'Teacher / Staff ↔ Both Parents',
                              style: TextStyle(fontSize: 11, color: g.dark ? const Color(0xFF34D399) : const Color(0xFF059669))),
                        ]),
                      ),
                      GestureDetector(
                        onTap: () => ref.invalidate(teacherThreadsProvider),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(color: g.surface, border: Border.all(color: g.border), borderRadius: BorderRadius.circular(999)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.refresh, size: 15, color: g.text), const SizedBox(width: 4), const Text('Refresh', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500))]),
                        ),
                      ),
                    ]),
                  ),
                  Expanded(
                    child: ChatThreadView(
                      key: ValueKey(active['id']),
                      messagesPath: '/messages/threads/${active['id']}/messages',
                      sendPath: '/messages/threads/${active['id']}/messages',
                      sendExtra: const {'topic': 'General'},
                      placeholder: 'Reply as Teacher / Staff...',
                    ),
                  ),
                ]),
              ),
      ),
    ]);
  }
}
