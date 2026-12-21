import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../widgets/chat.dart';
import '../../../widgets/common.dart';
import '../family_data.dart';
import '../family_style.dart';

/// Parent Messaging matching Web:
/// - Top `Messaging` header + pill toggle (`Teacher` | `School Admin`)
/// - Under `Teacher`: lists all teachers for the child; tapping a teacher opens the chat
/// - Under `School Admin`: opens the 1:1 School Admin chat directly
class ChatTab extends ConsumerStatefulWidget {
  const ChatTab({super.key, required this.child});
  final J? child;
  @override
  ConsumerState<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends ConsumerState<ChatTab> {
  String _channel = 'TEACHER_STAFF'; // TEACHER_STAFF | ADMIN
  String? _selectedTeacherThreadId;

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    return AsyncBody<List<J>>(
      value: ref.watch(familyThreadsProvider),
      onRetry: () => ref.invalidate(familyThreadsProvider),
      builder: (threads) {
        final sid = widget.child?['student_id'];
        final adminThread = threads
                .where((t) => t['kind'] == 'ADMIN' && (sid == null || t['studentId'] == null || t['studentId'] == sid))
                .firstOrNull ??
            threads.where((t) => t['kind'] == 'ADMIN').firstOrNull;

        final teacherThreads = threads
            .where((t) => (t['kind'] == 'TEACHER' || t['kind'] == 'STAFF') && (sid == null || t['studentId'] == null || t['studentId'] == sid))
            .toList();

        final activeTeacherThread = _selectedTeacherThreadId == null
            ? null
            : teacherThreads.where((t) => t['id'] == _selectedTeacherThreadId).firstOrNull;

        return Column(children: [
          // Messaging Header + Pill Toggle
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: g.border))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Messaging', style: K.h1()),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(999)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  for (final c in [('TEACHER_STAFF', 'Teacher'), ('ADMIN', 'School Admin')])
                    GestureDetector(
                      onTap: () => setState(() {
                        _channel = c.$1;
                        _selectedTeacherThreadId = null;
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          gradient: _channel == c.$1 ? G.pillGradient : null,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          c.$2,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _channel == c.$1 ? Colors.white : g.muted,
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ]),
          ),

          Expanded(
            child: _channel == 'ADMIN'
                ? (adminThread == null
                    ? const Center(child: Text('School Admin chat is not ready yet.'))
                    : Column(children: [
                        Container(
                          height: 52,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(color: g.elevated, border: Border(bottom: BorderSide(color: g.border))),
                          child: Row(children: [
                            KAvatar('SA', size: 33, bg: K.lilac, fg: K.purple),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'School Admin',
                                overflow: TextOverflow.ellipsis,
                                style: K.strong(14),
                              ),
                            ),
                          ]),
                        ),
                        Expanded(
                          child: ChatThreadView(
                            key: ValueKey(adminThread['id']),
                            messagesPath: '/family/threads/${adminThread['id']}/messages',
                            sendPath: '/family/threads/${adminThread['id']}/messages',
                            sendExtra: const {'topic': 'Admin'},
                            placeholder: 'Message...',
                          ),
                        ),
                      ]))
                : (activeTeacherThread != null
                    ? Column(children: [
                        Container(
                          height: 52,
                          padding: const EdgeInsets.fromLTRB(6, 0, 16, 0),
                          decoration: BoxDecoration(color: g.elevated, border: Border(bottom: BorderSide(color: g.border))),
                          child: Row(children: [
                            IconButton(
                              icon: const Icon(Icons.arrow_back_ios_new, size: 17),
                              onPressed: () => setState(() => _selectedTeacherThreadId = null),
                            ),
                            KAvatar(
                              _initials('${activeTeacherThread['teacher_name'] ?? 'T'}'),
                              size: 33,
                              bg: K.yellow,
                              fg: K.ink,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${activeTeacherThread['teacher_name'] ?? 'Teacher'}',
                                overflow: TextOverflow.ellipsis,
                                style: K.strong(14),
                              ),
                            ),
                          ]),
                        ),
                        Expanded(
                          child: ChatThreadView(
                            key: ValueKey(activeTeacherThread['id']),
                            messagesPath: '/family/threads/${activeTeacherThread['id']}/messages',
                            sendPath: '/family/threads/${activeTeacherThread['id']}/messages',
                            sendExtra: const {'topic': 'Teacher'},
                            placeholder: 'Message...',
                          ),
                        ),
                      ])
                    : teacherThreads.isEmpty
                        ? Center(child: Text('No teachers assigned yet.', style: K.body()))
                        : ListView.separated(
                            padding: const EdgeInsets.all(14),
                            itemCount: teacherThreads.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (_, i) {
                              final t = teacherThreads[i];
                              final name = '${t['teacher_name'] ?? 'Teacher'}';
                              final last = _last(t);
                              return KCard(
                                onTap: () => setState(() => _selectedTeacherThreadId = '${t['id']}'),
                                padding: const EdgeInsets.all(16),
                                child: Row(children: [
                                  KAvatar(_initials(name), size: 42, bg: K.yellow, fg: K.ink),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(name, style: K.strong(15)),
                                      Text(
                                        last == 'No messages yet' ? 'Say hello' : (last.startsWith('[PHOTO:') ? '📷 Photo' : last),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: K.body(),
                                      ),
                                    ]),
                                  ),
                                  Icon(Icons.chevron_right, size: 18, color: g.muted),
                                ]),
                              );
                            },
                          )),
          ),
        ]);
      },
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'T';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  String _last(J? t) {
    final m = (t?['messages'] as List?)?.firstOrNull;
    return m is Map ? '${m['body']}' : 'No messages yet';
  }
}
