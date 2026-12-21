import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../widgets/chat.dart';
import '../../../widgets/common.dart';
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
      final isAdminKind = t['kind'] == 'ADMIN';
      final isClass = t['kind'] == 'CLASS' || t['recipient_type'] == 'CLASS';
      if (isClass) return false;
      if (channel == 'STAFF' && !isStaff) return false;
      if (channel == 'PARENT' && (isStaff || !isAdminKind)) return false;
      if (channel == 'PARENT_TEACHER' && (isStaff || isAdminKind)) return false;
      final name = '${t['student_name'] ?? t['guardian_names'] ?? ''}'.toLowerCase();
      return q.isEmpty || name.contains(q);
    }).toList();

    final active = _selected == null ? null : threads.where((t) => t['id'] == _selected).firstOrNull;

    if (active != null) {
      final title =
          '${active['student_name'] ?? active['guardian_names'] ?? 'Chat'}${active['room_name'] != null ? ' · ${active['room_name']}' : ''}';
      final sub = '${active['guardian_names'] ?? ''}'.trim();
      return Column(
        children: [
          Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(color: g.elevated, border: Border(bottom: BorderSide(color: g.border))),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, size: 20),
                  onPressed: () => setState(() => _selected = null),
                ),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: g.surface, shape: BoxShape.circle),
                  child: Icon(_icon('${active['recipient_type']}'), size: 17, color: g.primary),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      if (sub.isNotEmpty)
                        Text(
                          sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: g.muted),
                        ),
                    ],
                  ),
                ),
              ],
            ),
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
        ],
      );
    }

    return Column(
      children: [
        Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: g.surfaceAlt, border: Border(bottom: BorderSide(color: g.border))),
          child: Row(
            children: [
              const Expanded(child: Text('Messages', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(999)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final c in [('PARENT', 'Parent'), ('STAFF', 'Teacher'), ('PARENT_TEACHER', 'Parent + Teacher')])
                      GestureDetector(
                        onTap: () {
                          ref.read(adminMsgChannelProvider.notifier).state = c.$1;
                          setState(() => _selected = null);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            gradient: channel == c.$1 ? G.pillGradient : null,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            c.$2,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: channel == c.$1 ? Colors.white : g.muted,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: threadsAsync.when(
            loading: () => const SkeletonRows(),
            error: (e, _) => ErrorView(
              error: e,
              onRetry: () => ref.invalidate(adminThreadsProvider),
            ),
            data: (_) => threads.isEmpty
                ? Center(
                    child: Text(
                      q.isEmpty
                          ? channel == 'STAFF'
                              ? 'No teachers found.'
                              : channel == 'PARENT_TEACHER'
                                  ? 'No parent + teacher chats yet.'
                                  : 'No parent chats yet.'
                          : 'No chats matching "$q".',
                      style: TextStyle(fontSize: 13, color: g.muted),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(adminThreadsProvider);
                      await ref.read(adminThreadsProvider.future);
                    },
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      itemCount: threads.length,
                      separatorBuilder: (_, __) => Divider(height: 1, thickness: 1, color: g.border),
                      itemBuilder: (_, i) {
                        final t = threads[i];
                        final unread = (t['unread_count'] as num?)?.toInt() ?? 0;
                        final msgs = t['messages'] as List?;
                        final last = msgs != null && msgs.isNotEmpty ? '${msgs.first['body']}' : '';
                        final name = '${t['student_name'] ?? t['guardian_names'] ?? 'Chat'}';
                        final sub = last.isNotEmpty
                            ? (last.startsWith('[PHOTO:') ? '📷 Photo' : last)
                            : ('${t['guardian_names'] ?? ''}'.isNotEmpty
                                ? '${t['guardian_names']}'
                                : 'No messages yet');
                        return ListTile(
                          onTap: () => setState(() => _selected = t['id'] as String?),
                          leading: CircleAvatar(
                            backgroundColor: g.primary.withValues(alpha: .15),
                            child: Icon(_icon('${t['recipient_type']}'), size: 18, color: g.primary),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                ),
                              ),
                              if (t['room_name'] != null)
                                Text('${t['room_name']}', style: TextStyle(fontSize: 11, color: g.muted)),
                            ],
                          ),
                          subtitle: Text(
                            sub,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: g.muted),
                          ),
                          trailing: unread > 0
                              ? Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: G.success,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text('$unread', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white)),
                                )
                              : Icon(Icons.chevron_right, size: 18, color: g.muted),
                        );
                      },
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
