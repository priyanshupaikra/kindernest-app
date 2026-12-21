import '../../../widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../family_data.dart';

class WeeklyScheduleTab extends ConsumerStatefulWidget {
  const WeeklyScheduleTab({super.key});
  @override
  ConsumerState<WeeklyScheduleTab> createState() => _WeeklyScheduleTabState();
}

class _WeeklyScheduleTabState extends ConsumerState<WeeklyScheduleTab> {
  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  late String _day;

  @override
  void initState() {
    super.initState();
    final wd = DateTime.now().weekday;
    _day = wd >= 1 && wd <= 6 ? _days[wd - 1] : 'Mon';
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final sched = ref.watch(classScheduleProvider);
    final learn = ref.watch(learningProvider);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(classScheduleProvider);
        ref.invalidate(learningProvider);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          sched.when(
            loading: () => const SkeletonLines(),
            error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(classScheduleProvider)),
            data: (d) {
              final roomName = '${d['room_name'] ?? 'Class'}';
              final allSched = asList(d['schedules']);
              int toMins(String t) {
                final m24 = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(t.trim());
                if (m24 != null) return int.parse(m24.group(1)!) * 60 + int.parse(m24.group(2)!);
                final m12 = RegExp(r'^(\d{1,2}):(\d{2})\s*(AM|PM)$', caseSensitive: false).firstMatch(t.trim());
                if (m12 != null) {
                  var h = int.parse(m12.group(1)!) % 12;
                  if (m12.group(3)!.toUpperCase() == 'PM') h += 12;
                  return h * 60 + int.parse(m12.group(2)!);
                }
                return 9999;
              }

              String fmtT(String t) {
                final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(t.trim());
                if (m == null) return t;
                final h24 = int.parse(m.group(1)!);
                final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
                return '${h12.toString().padLeft(2, '0')}:${m.group(2)} ${h24 >= 12 ? 'PM' : 'AM'}';
              }

              final daySched = allSched.where((s) => '${s['day'] ?? 'Mon'}' == _day).toList()
                ..sort((a, b) => toMins('${a['time'] ?? ''}').compareTo(toMins('${b['time'] ?? ''}')));

              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$roomName — Weekly Schedule', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _days.map((day) {
                      final active = _day == day;
                      final count = allSched.where((s) => '${s['day'] ?? 'Mon'}' == day).length;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () => setState(() => _day = day),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              gradient: active ? G.pillGradient : null,
                              color: active ? null : g.surfaceAlt,
                              border: active ? null : Border.all(color: g.border),
                            ),
                            child: Text(
                              count > 0 ? '$day $count' : day,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: active ? Colors.white : g.text,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),
                if (daySched.isEmpty)
                  EmptyCard(
                    icon: Icons.schedule_outlined,
                    title: 'No activities on $_day',
                    subtitle: 'Schedule blocks for $roomName on $_day will appear here.',
                  )
                else
                  for (final s in daySched)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: GCard(
                        child: Row(children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(color: g.primary.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
                            child: Text(
                              '${fmtT('${s['time'] ?? ''}')}'
                              '${'${s['end_time'] ?? ''}'.isNotEmpty ? '–${fmtT('${s['end_time']}')}' : ''}',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: g.primary),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Text('${s['block'] ?? ''}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
                        ]),
                      ),
                    ),
              ]);
            },
          ),
          Divider(height: 24, thickness: 1, color: g.border),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Learning This Week', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            learn.when(
              loading: () => const SkeletonLines(),
              error: (e, _) => ErrorView(error: e),
              data: (l) => l.isEmpty
                  ? Text('No milestones logged yet.', style: TextStyle(fontSize: 13, color: g.muted))
                  : Column(children: [
                      for (final it in l)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(children: [
                            const Icon(Icons.emoji_events_outlined, color: G.warning),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('${(it['data'] is Map ? it['data']['title'] : null) ?? 'Milestone'}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                Text('${(it['data'] is Map ? it['data']['domain'] : null) ?? ''}  ${fmtDate(it['occurredAt'])}', style: TextStyle(fontSize: 12, color: g.muted)),
                              ]),
                            ),
                          ]),
                        ),
                    ]),
            ),
          ]),
        ],
      ),
    );
  }
}
