import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../teacher_data.dart';

class RoomStats {
  RoomStats(this.total, this.checkedIn, this.checkedOut, this.allergies);
  final int total, checkedIn, checkedOut, allergies;
}

final roomStatsProvider = FutureProvider.autoDispose<Map<String, RoomStats>>((ref) async {
  final rooms = await ref.watch(roomsProvider.future);
  final out = <String, RoomStats>{};
  for (final r in rooms) {
    final id = r['id'] as String;
    final l = await ref.watch(rosterProvider(id).future);
    out[id] = RoomStats(
      l.length,
      l.where((s) => isIn(s['attendance_status'] as String?)).length,
      l.where((s) => s['attendance_status'] == 'CHECK_OUT').length,
      l.where((s) => asList(s['allergy_badges']).isNotEmpty).length,
    );
  }
  return out;
});

class HomeView extends ConsumerWidget {
  const HomeView({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.g;
    final rooms = ref.watch(roomsProvider);
    final stats = ref.watch(roomStatsProvider).maybeWhen(data: (d) => d, orElse: () => <String, RoomStats>{});
    final name = ref.watch(authStateProvider).session!.fullName.split(' ').first;

    return AsyncBody<List<J>>(
      value: rooms,
      onRetry: () => ref.invalidate(roomsProvider),
      builder: (list) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(roomsProvider);
          ref.invalidate(roomStatsProvider);
        },
        child: ListView(children: [
          HeroBanner(bordered: false, title: 'Welcome back, $name 👋', subtitle: 'Here\'s what\'s happening in your classrooms today.'),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('My Classrooms', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              if (list.isEmpty) Text('No rooms assigned yet. Use "Join with Class ID" in the Rooms menu.', style: TextStyle(fontSize: 12, color: g.muted)),
              for (final r in list)
                GestureDetector(
                  onTap: () {
                    ref.read(activeRoomIdProvider.notifier).state = r['id'] as String;
                    ref.read(teacherViewProvider.notifier).state = 'roster';
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: g.border)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text('${r['name']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                        Text('${r['classCode'] ?? ''}', style: TextStyle(fontSize: 11, color: g.muted, fontFamily: 'monospace')),
                      ]),
                      Text('${r['ageBand'] ?? ''}', style: TextStyle(fontSize: 11, color: g.muted)),
                      const SizedBox(height: 10),
                      Row(children: [
                        _Mini('In', '${stats[r['id']]?.checkedIn ?? '–'}', const Color(0xFF059669)),
                        const SizedBox(width: 6),
                        _Mini('Out', '${stats[r['id']]?.checkedOut ?? '–'}', g.muted),
                        const SizedBox(width: 6),
                        _Mini('Total', '${stats[r['id']]?.total ?? '–'}', g.primary),
                      ]),
                    ]),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini(this.label, this.value, this.color);
  final String label, value;
  final Color color;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(12)),
          child: Column(children: [
            Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color)),
            Text(label, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w500, color: color)),
          ]),
        ),
      );
}
