import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../widgets/chat.dart';
import '../../../widgets/common.dart';
import '../family_data.dart';

class ChatTab extends ConsumerStatefulWidget {
  const ChatTab({super.key, required this.child});
  final J? child;
  @override
  ConsumerState<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends ConsumerState<ChatTab> {
  String? _channel; // ADMIN | TEACHER_STAFF

  J? _find(List<J> l, String ch) {
    final sid = widget.child?['student_id'];
    bool ok(J t) => ch == 'ADMIN' ? t['kind'] == 'ADMIN' : t['kind'] == 'TEACHER' || t['kind'] == 'STAFF';
    return l.where((t) => ok(t) && (sid == null || t['studentId'] == null || t['studentId'] == sid)).firstOrNull ?? l.where(ok).firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    return AsyncBody<List<J>>(
      value: ref.watch(familyThreadsProvider),
      onRetry: () => ref.invalidate(familyThreadsProvider),
      builder: (threads) {
        if (_channel == null) {
          return ListView(padding: const EdgeInsets.all(12), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
              child: Text('Chats', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: g.text)),
            ),
            _Row(icon: Icons.admin_panel_settings_outlined, title: 'School Admin', sub: _last(_find(threads, 'ADMIN')), onTap: () => setState(() => _channel = 'ADMIN')),
            _Row(icon: Icons.school_outlined, title: 'Admin & Teacher', sub: _last(_find(threads, 'TEACHER_STAFF')), onTap: () => setState(() => _channel = 'TEACHER_STAFF')),
          ]);
        }
        final t = _find(threads, _channel!);
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 12, 8),
            child: Row(children: [
              InkResponse(
                radius: 22,
                onTap: () => setState(() => _channel = null),
                child: Padding(padding: const EdgeInsets.all(10), child: Icon(Icons.arrow_back_ios_new, size: 18, color: g.text)),
              ),
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(gradient: G.pillGradient, shape: BoxShape.circle),
                child: Icon(_channel == 'ADMIN' ? Icons.admin_panel_settings_outlined : Icons.school_outlined, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(_channel == 'ADMIN' ? 'School Admin' : 'Admin & Teacher', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: g.text, height: 1.15)),
                  Text(
                    _channel == 'ADMIN' ? 'Both parents & Admin' : 'Both parents, Admin & Teacher',
                    style: const TextStyle(fontSize: 11, color: G.success),
                  ),
                ]),
              ),
            ]),
          ),
          Expanded(
            child: t == null
                ? const Center(child: Text('Chat thread is not ready yet.'))
                : ChatThreadView(
                    messagesPath: '/family/threads/${t['id']}/messages',
                    sendPath: '/family/threads/${t['id']}/messages',
                    sendExtra: {'topic': _channel == 'ADMIN' ? 'Admin' : 'Admin & Teacher'},
                  ),
          ),
        ]);
      },
    );
  }

  String _last(J? t) {
    final m = (t?['messages'] as List?)?.firstOrNull;
    return m is Map ? '${m['body']}' : 'No messages yet';
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, required this.sub, required this.onTap});
  final IconData icon;
  final String title, sub;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final g = context.g;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            Container(width: 40, height: 40, decoration: BoxDecoration(color: g.hover, shape: BoxShape.circle), child: Icon(icon, color: g.primary, size: 20)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: g.muted)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
