import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/shell.dart';
import 'teacher_data.dart';
import 'views/chats_view.dart';
import 'views/classes_view.dart';
import 'views/home_view.dart';
import 'views/media_view.dart';
import 'views/roster_view.dart';

class TeacherShell extends ConsumerStatefulWidget {
  const TeacherShell({super.key});
  @override
  ConsumerState<TeacherShell> createState() => _TeacherShellState();
}

class _TeacherShellState extends ConsumerState<TeacherShell>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _sync();
  }

  Future<void> _sync() async {
    final left =
        await ref.read(offlineQueueProvider).flush(ref.read(apiProvider));
    if (mounted) ref.read(pendingSyncProvider.notifier).state = left;
  }

  Future<void> _join() async {
    final c = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Join class'),
        content: TextField(
            controller: c,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(hintText: 'Class ID (XORB9874)')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () =>
                  Navigator.pop(context, c.text.trim().toUpperCase()),
              child: const Text('Join')),
        ],
      ),
    );
    if (code == null || code.isEmpty) return;
    try {
      await ref
          .read(apiProvider)
          .post('/teacher/join-class', {'class_code': code});
      ref.invalidate(roomsProvider);
      if (mounted) toast(context, 'Joined class.');
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final view = ref.watch(teacherViewProvider);
    final pending = ref.watch(pendingSyncProvider);
    final rooms =
        ref.watch(roomsProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);
    final activeId = ref.watch(activeRoomIdProvider) ??
        (rooms.isEmpty ? null : rooms.first['id'] as String);
    final role = ref.watch(authStateProvider).session!.role == 'STAFF'
        ? 'Staff'
        : 'Teacher';
    void go(String v) => ref.read(teacherViewProvider.notifier).state = v;

    final body = switch (view) {
      'classes' => const ClassesView(),
      'roster' => RosterView(onSync: _sync),
      'media' => MediaView(onSync: _sync),
      'chats' => const ChatsView(),
      _ => const HomeView(),
    };

    return PopScope(
        canPop: view == 'home',
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) ref.read(teacherViewProvider.notifier).state = 'home';
        },
        child: NotebookShell(
          portalName: 'Teacher & Staff',
          roleBadge: role,
          searchHint: 'Find a child...',
          onSearch: (view == 'home' || view == 'roster')
              ? null
              : (v) => ref.read(teacherSearchProvider.notifier).state = v,
          leftTitle: 'Rooms',
          flush: view == 'chats' || view == 'roster',
          fullBleed: view == 'chats',
          extraHeader: pending > 0
              ? GestureDetector(
                  onTap: _sync,
                  child: Container(
                    width: double.infinity,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    color: const Color(0xFFFEF3C7),
                    child: Row(children: [
                      const Icon(Icons.sync_problem,
                          size: 16, color: Color(0xFF92400E)),
                      const SizedBox(width: 8),
                      Text('$pending change(s) waiting to sync — tap to retry',
                          style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF92400E),
                              fontWeight: FontWeight.w500)),
                    ]),
                  ),
                )
              : null,
          leftRail:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Builder(
                builder: (ctx) => RailItem(
                    item: const NavItem('home', 'Home', Icons.home_outlined),
                    active: view == 'home',
                    onTap: () {
                      Navigator.pop(ctx);
                      go('home');
                    })),
            const SizedBox(height: 10),
            Padding(
                padding: const EdgeInsets.only(left: 8, bottom: 6),
                child: Text('My Rooms',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: g.muted))),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () {
                  Navigator.pop(context);
                  _join();
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                      border: Border.all(color: g.border),
                      borderRadius: BorderRadius.circular(999)),
                  child: Row(children: [
                    Icon(Icons.add, size: 16, color: g.primary),
                    const SizedBox(width: 6),
                    Text('Join with Class ID',
                        style: TextStyle(fontSize: 12, color: g.muted))
                  ]),
                ),
              ),
            ),
            for (final r in rooms)
              Builder(
                  builder: (ctx) => RailItem(
                        item: NavItem('room-${r['id']}', '${r['name']}',
                            Icons.meeting_room_outlined),
                        active: view == 'roster' && activeId == r['id'],
                        trailing: Icon(Icons.chevron_right,
                            size: 18,
                            color: view == 'roster' && activeId == r['id']
                                ? Colors.white
                                : g.muted),
                        onTap: () {
                          Navigator.pop(ctx);
                          ref.read(activeRoomIdProvider.notifier).state =
                              r['id'] as String;
                          go('roster');
                        },
                      )),
            const SizedBox(height: 6),
            Builder(
                builder: (ctx) => RailItem(
                    item: const NavItem(
                        'classes', 'Classes', Icons.school_outlined),
                    active: view == 'classes',
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () {
                      Navigator.pop(ctx);
                      go('classes');
                    })),
            Builder(
                builder: (ctx) => RailItem(
                    item: const NavItem('media', 'Photos & Videos',
                        Icons.photo_library_outlined),
                    active: view == 'media',
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () {
                      Navigator.pop(ctx);
                      go('media');
                    })),
            Builder(
                builder: (ctx) => RailItem(
                    item: const NavItem(
                        'chats', 'Parent Chats', Icons.forum_outlined),
                    active: view == 'chats',
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () {
                      Navigator.pop(ctx);
                      go('chats');
                    })),
          ]),
          body: body,
        ));
  }
}
