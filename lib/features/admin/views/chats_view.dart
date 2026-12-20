import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../widgets/chat.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

class AdminChatsView extends ConsumerStatefulWidget {
  const AdminChatsView({super.key});
  @override
  ConsumerState<AdminChatsView> createState() => _AdminChatsViewState();
}

class _AdminChatsViewState extends ConsumerState<AdminChatsView> {
  String? _selected;

  IconData _icon(String? t) => switch (t) {
        'STAFF' => Icons.badge_outlined,
        'ADMIN' => Icons.admin_panel_settings_outlined,
        _ => Icons.family_restroom,
      };

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final q = ref.watch(adminSearchProvider).trim().toLowerCase();
    final channel = ref.watch(adminMsgChannelProvider);
    final threadsAsync = ref.watch(adminThreadsProvider);
    final all = threadsAsync.maybeWhen(data: (d) => d, orElse: () => <J>[]);

    final threads = all.where((t) {
      final isStaff = t['recipient_type'] == 'STAFF';
      if (channel == 'STAFF' && !isStaff) return false;
      if (channel == 'PARENT' && isStaff) return false;
      return q.isEmpty || '${t['student_name']}'.toLowerCase().contains(q);
    }).toList();

    final active = threads.where((t) => t['id'] == _selected).firstOrNull ?? threads.firstOrNull;

    return Column(children: [
      Expanded(
        flex: 2,
        child: Container(
          decoration: BoxDecoration(color: g.surfaceAlt, border: Border(bottom: BorderSide(color: g.border))),
          child: Column(children: [
            Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: g.border))),
              child: Row(children: [
                const Expanded(child: Text('Messaging', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(999)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    for (final c in [('PARENT', 'Parent'), ('STAFF', 'Teacher')])
                      GestureDetector(
                        onTap: () {
                          ref.read(adminMsgChannelProvider.notifier).state = c.$1;
                          setState(() => _selected = null);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            gradient: channel == c.$1 ? G.pillGradient : null,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            c.$2,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: channel == c.$1 ? Colors.white : g.muted,
                            ),
                          ),
                        ),
                      ),
                  ]),
                ),
              ]),
            ),
            Expanded(
              child: threadsAsync.isLoading && all.isEmpty
                  ? const SkeletonRows()
                  : threads.isEmpty
                      ? Center(
                          child: Text(
                            q.isEmpty ? 'No ${channel == 'STAFF' ? 'teacher' : 'parent'} chats yet.' : 'No chats matching "$q".',
                            style: TextStyle(fontSize: 12, color: g.muted),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(4),
                          itemCount: threads.length,
                          itemBuilder: (_, i) {
                            final t = threads[i];
                            final sel = active?['id'] == t['id'];
                            final unread = (t['unread_count'] as num?)?.toInt() ?? 0;
                            final msgs = t['messages'] as List?;
                            final last = msgs != null && msgs.isNotEmpty ? '${msgs.first['body']}' : '';
                            return InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => setState(() => _selected = t['id'] as String?),
                              child: Container(
                                margin: const EdgeInsets.symmetric(vertical: 2),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  gradient: sel ? G.pillGradient : null,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: sel ? Colors.white.withValues(alpha: .2) : g.primary.withValues(alpha: .15),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(_icon('${t['recipient_type']}'), size: 17, color: sel ? Colors.white : g.primary),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Row(children: [
                                        Expanded(
                                          child: Text(
                                            '${t['student_name'] ?? 'Chat'}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: sel ? Colors.white : g.text),
                                          ),
                                        ),
                                        if (t['recipient_type'] != 'STAFF')
                                          Container(
                                            margin: const EdgeInsets.only(right: 4),
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: sel
                                                  ? Colors.white.withValues(alpha: .2)
                                                  : (t['kind'] == 'ADMIN' ? g.primary : Colors.blue).withValues(alpha: .15),
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              t['kind'] == 'ADMIN' ? 'Admin' : 'Teacher',
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w600,
                                                color: sel ? Colors.white : (t['kind'] == 'ADMIN' ? g.primary : Colors.blue),
                                              ),
                                            ),
                                          ),
                                        if (t['room_name'] != null)
                                          Text('${t['room_name']}', style: TextStyle(fontSize: 10, color: sel ? Colors.white70 : g.muted)),
                                      ]),
                                      Text(
                                        last.isEmpty ? 'No messages yet' : last,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 11, color: sel ? Colors.white70 : g.muted),
                                      ),
                                    ]),
                                  ),
                                  if (unread > 0)
                                    Container(
                                      margin: const EdgeInsets.only(left: 6),
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: sel ? Colors.white : G.success,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text('$unread', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: sel ? g.primary : Colors.white)),
                                    ),
                                ]),
                              ),
                            );
                          },
                        ),
            ),
          ]),
        ),
      ),
      Expanded(
        flex: 3,
        child: active == null
            ? Center(child: Text('Select a conversation to view messages.', style: TextStyle(fontSize: 12, color: g.muted)))
            : Column(children: [
                Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(color: g.elevated, border: Border(bottom: BorderSide(color: g.border))),
                  child: Row(children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(color: g.surface, shape: BoxShape.circle),
                      child: Icon(_icon('${active['recipient_type']}'), size: 17, color: g.primary),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(
                          '${active['student_name'] ?? 'Chat'}${active['room_name'] != null ? ' · ${active['room_name']}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          channel == 'STAFF'
                              ? 'Admin ↔ Teacher'
                              : active['kind'] == 'ADMIN'
                                  ? 'Admin ↔ Both Parents'
                                  : 'Teacher ↔ Both Parents (Admin can reply)',
                          style: const TextStyle(fontSize: 10, color: G.success),
                        ),
                      ]),
                    ),
                  ]),
                ),
                Expanded(
                  child: ChatThreadView(
                    key: ValueKey(active['id']),
                    messagesPath: '/messages/threads/${active['id']}/messages',
                    sendPath: '/messages/threads/${active['id']}/messages',
                    sendExtra: const {'topic': 'Admin'},
                    placeholder: 'Reply as Admin...',
                  ),
                ),
              ]),
      ),
    ]);
  }
}
