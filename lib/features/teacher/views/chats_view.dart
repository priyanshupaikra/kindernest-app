import '../../../widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme.dart';
import '../../../widgets/chat.dart';
import '../../../widgets/common.dart';
import '../teacher_data.dart';

/// Teacher Messages:
/// - Centered `Messages` title + centered pill toggle (`Parent + Admin` | `Admin` | `Teachers`)
/// - `Parent + Admin` & `Teachers` show the full-screen list; tapping opens the full-screen chat with back button.
/// - `Admin` opens the 1:1 School Admin chat directly.
class ChatsView extends ConsumerStatefulWidget {
  const ChatsView({super.key});
  @override
  ConsumerState<ChatsView> createState() => _ChatsViewState();
}

class _ChatsViewState extends ConsumerState<ChatsView> {
  String? _selected;
  bool _searchOpen = false;
  final _searchC = TextEditingController();
  final _searchFocus = FocusNode();

  @override
  void dispose() {
    _searchC.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _showParentsModal(BuildContext context, G g, J active) {
    final contacts = asList(active['parents']);
    final room = '${active['room_name'] ?? ''}';
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: g.elevated,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${active['student_name'] ?? 'Student'}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  if (room.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(room, style: TextStyle(fontSize: 12, color: g.muted)),
                  ],
                ]),
              ),
              GestureDetector(
                onTap: () => Navigator.pop(ctx),
                child: Container(width: 36, height: 36, decoration: BoxDecoration(color: g.surface, shape: BoxShape.circle), child: const Icon(Icons.close, size: 18)),
              ),
            ]),
            const SizedBox(height: 16),
            Text('PARENT / GUARDIAN CONTACTS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: .6, color: g.muted)),
            const SizedBox(height: 10),
            if (contacts.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(border: Border.all(color: g.border), borderRadius: BorderRadius.circular(16)),
                child: Text('No parent phone number linked for this student yet.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: g.muted)),
              ),
            for (final p in contacts)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: g.surface, border: Border.all(color: g.border), borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${p['name']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      Text('${p['relation'] ?? ''}${p['phone'] != null ? ' · ${p['phone']}' : ''}', style: TextStyle(fontSize: 12, color: g.muted)),
                    ]),
                  ),
                  if (p['phone'] != null)
                    GestureDetector(
                      onTap: () => launchUrl(Uri.parse('tel:${p['phone']}')),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(color: const Color(0xFF10B981).withValues(alpha: .15), shape: BoxShape.circle),
                        child: const Icon(Icons.call, size: 18, color: Color(0xFF059669)),
                      ),
                    ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final q = ref.watch(teacherSearchProvider).trim().toLowerCase();
    final threadsAsync = ref.watch(teacherThreadsProvider);
    final all = threadsAsync.maybeWhen(data: (d) => d, orElse: () => <J>[]);
    final tab = ref.watch(teacherChatTabProvider);
    final threads = all
        .where((t) {
          final isAdmin = t['recipient_type'] == 'ADMIN';
          final isPeer = t['recipient_type'] == 'PEER';
          final isClass = t['recipient_type'] == 'CLASS' || t['kind'] == 'CLASS';
          if (tab == 'admin') return isAdmin;
          if (tab == 'teachers') return isPeer;
          return !isAdmin && !isPeer && !isClass;
        })
        .where((t) => q.isEmpty || '${t['student_name'] ?? ''}'.toLowerCase().contains(q))
        .toList();

    final isAdminTab = tab == 'admin';
    final active = isAdminTab
        ? threads.firstOrNull
        : (_selected == null ? null : threads.where((t) => t['id'] == _selected).firstOrNull);

    // Full-screen chat view (when Admin tab is active, or when a Parent/Teacher thread is tapped)
    if (active != null) {
      return PopScope(
        canPop: isAdminTab,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !isAdminTab) setState(() => _selected = null);
        },
        child: Column(children: [
          if (isAdminTab) _header(g, tab),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: g.surfaceAlt,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: g.border),
                ),
                child: Column(children: [
                  Container(
                    height: 54,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(color: g.elevated, border: Border(bottom: BorderSide(color: g.border))),
                    child: Row(children: [
                      if (!isAdminTab) ...[
                        GestureDetector(
                          onTap: () => setState(() => _selected = null),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: g.surface,
                              shape: BoxShape.circle,
                              border: Border.all(color: g.border),
                            ),
                            child: const Icon(Icons.arrow_back, size: 17),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: GestureDetector(
                          onTap: tab == 'parent' ? () => _showParentsModal(context, g, active) : null,
                          child: Text(
                            '${active['student_name'] ?? 'Chat'}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ]),
                  ),
                  Expanded(
                    child: ChatThreadView(
                      key: ValueKey(active['id']),
                      messagesPath: '/messages/threads/${active['id']}/messages',
                      sendPath: '/messages/threads/${active['id']}/messages',
                      sendExtra: const {'topic': 'Teacher'},
                      placeholder: 'Message...',
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ]),
      );
    }

    // List view (Parent + Admin list or Teachers list)
    return Column(children: [
      _header(g, tab),
      Expanded(
        child: threadsAsync.isLoading && all.isEmpty
            ? const SkeletonRows()
            : threads.isEmpty
                ? Center(
                    child: Text(
                      q.isEmpty
                          ? (tab == 'teachers'
                              ? 'No other teachers found.'
                              : isAdminTab
                                  ? 'No admin chat yet.'
                                  : 'No parent + admin chats yet.')
                          : 'No chats matching "$q".',
                      style: TextStyle(fontSize: 12, color: g.muted),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(teacherThreadsProvider);
                      await ref.read(teacherThreadsProvider.future);
                    },
                    child: ListView(
                      padding: const EdgeInsets.all(14),
                      children: [
                        Container(
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: g.surfaceAlt,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: g.border),
                          ),
                          child: Column(
                            children: [
                              for (var i = 0; i < threads.length; i++) ...[
                                if (i > 0) Divider(height: 1, thickness: 1, color: g.border),
                                () {
                                  final t = threads[i];
                                  final last = ((t['messages'] as List?)?.firstOrNull is Map) ? '${(t['messages'] as List).first['body']}' : '';
                                  final sub = last.isNotEmpty
                                      ? (last.startsWith('[PHOTO:') ? '📷 Photo' : last)
                                      : ('${t['guardian_names'] ?? ''}'.isNotEmpty ? '${t['guardian_names']}' : 'No messages yet');
                                  final unread = (t['unread_count'] ?? 0) as int;
                                  return InkWell(
                                    onTap: () => setState(() => _selected = t['id'] as String),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                      child: Row(children: [
                                        Container(
                                          width: 34,
                                          height: 34,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFA855F7).withValues(alpha: .14),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            tab == 'teachers' ? Icons.badge_outlined : Icons.person_outline,
                                            size: 18,
                                            color: const Color(0xFF9333EA),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                            Row(children: [
                                              Expanded(child: Text('${t['student_name'] ?? 'Chat'}', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: g.text))),
                                              if (t['room_name'] != null) Text('${t['room_name']}', style: TextStyle(fontSize: 11, color: g.muted)),
                                            ]),
                                            if (tab != 'parent' && sub.isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: g.muted)),
                                            ],
                                          ]),
                                        ),
                                        if (unread > 0)
                                          Container(
                                            margin: const EdgeInsets.only(left: 6),
                                            constraints: const BoxConstraints(minWidth: 20),
                                            height: 20,
                                            alignment: Alignment.center,
                                            padding: const EdgeInsets.symmetric(horizontal: 6),
                                            decoration: BoxDecoration(color: const Color(0xFF10B981), borderRadius: BorderRadius.circular(999)),
                                            child: Text('$unread', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: Colors.white)),
                                          ),
                                        const SizedBox(width: 6),
                                        Icon(Icons.chevron_right, size: 18, color: g.muted),
                                      ]),
                                    ),
                                  );
                                }(),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
      ),
    ]);
  }

  Widget _header(G g, String tab) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: g.border))),
      child: Column(
        children: [
          if (_searchOpen)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TextField(
                controller: _searchC,
                focusNode: _searchFocus,
                autofocus: true,
                onChanged: (v) => ref.read(teacherSearchProvider.notifier).state = v,
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search...',
                  prefixIcon: Icon(Icons.search, size: 18, color: g.muted),
                  suffixIcon: IconButton(
                    icon: Icon(Icons.close, size: 18, color: g.muted),
                    onPressed: () {
                      _searchC.clear();
                      ref.read(teacherSearchProvider.notifier).state = '';
                      setState(() => _searchOpen = false);
                    },
                  ),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: g.border)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: g.border)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: g.primary)),
                ),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(999)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final c in [('admin', 'Admin'), ('parent', 'Parent + Admin'), ('teachers', 'Teachers')])
                          GestureDetector(
                            onTap: () {
                              ref.read(teacherChatTabProvider.notifier).state = c.$1;
                              setState(() => _selected = null);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                gradient: tab == c.$1 ? G.pillGradient : null,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                c.$2,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: tab == c.$1 ? Colors.white : g.muted,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (tab != 'admin')
                GestureDetector(
                  onTap: () {
                    setState(() => _searchOpen = true);
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      _searchFocus.requestFocus();
                    });
                  },
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: g.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: g.border),
                    ),
                    child: Icon(Icons.search, size: 18, color: g.muted),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
