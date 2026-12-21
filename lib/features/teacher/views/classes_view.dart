import '../../../widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../teacher_data.dart';

/// Web "Classes & Student Directory": first shows all classes, tap one to open its detail view.
class ClassesView extends ConsumerStatefulWidget {
  const ClassesView({super.key});
  @override
  ConsumerState<ClassesView> createState() => _ClassesViewState();
}

class _ClassesViewState extends ConsumerState<ClassesView> {
  String? _selectedRoomId;
  String _studentQuery = '';

  void _contact(BuildContext context, J s, String room) {
    final g = context.g;
    final contacts = asList(s['parents']).isNotEmpty ? asList(s['parents']) : asList(s['approved_pickups']).where((p) => p['phone'] != null).toList();
    final badges = asList(s['allergy_badges']);
    final status = switch ('${s['attendance_status']}') { 'CHECK_IN' || 'TRANSFER_IN' => 'Checked In', 'CHECK_OUT' => 'Checked Out', 'ABSENT' => 'Absent', _ => 'Not Checked In' };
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
                  Text('${s['first_name']} ${s['last_name'] ?? ''}'.trim(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text('$room · $status', style: TextStyle(fontSize: 12, color: g.muted)),
                    if (badges.isNotEmpty) AllergyBadge(badges.map((b) => b['label']).join(', ')),
                  ]),
                ]),
              ),
              GestureDetector(onTap: () => Navigator.pop(ctx), child: Container(width: 36, height: 36, decoration: BoxDecoration(color: g.surface, shape: BoxShape.circle), child: const Icon(Icons.close, size: 18))),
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
    return AsyncBody<List<J>>(
      value: ref.watch(roomsProvider),
      onRetry: () => ref.invalidate(roomsProvider),
      builder: (rooms) {
        if (rooms.isEmpty) return const EmptyCard(icon: Icons.school_outlined, title: 'No classes yet');
        final selectedRoom = _selectedRoomId == null
            ? null
            : rooms.where((r) => r['id'] == _selectedRoomId).firstOrNull;

        if (selectedRoom == null) {
          return ListView(padding: const EdgeInsets.all(16), children: [
            const Text('Classes', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            for (final r in rooms)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () {
                    ref.read(activeRoomIdProvider.notifier).state = r['id'] as String;
                    setState(() {
                      _selectedRoomId = r['id'] as String;
                      _studentQuery = '';
                    });
                  },
                  child: GCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text('${r['name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                              if (r['ageBand'] != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                  decoration: BoxDecoration(gradient: G.pillGradient, borderRadius: BorderRadius.circular(999)),
                                  child: Text('${r['ageBand']}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white)),
                                ),
                            ],
                          ),
                        ),
                        if (r['classCode'] != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(999)),
                            child: Text('${r['classCode']}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: g.primary)),
                          ),
                      ]),
                      const SizedBox(height: 10),
                      Divider(height: 1, color: g.border),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            r['maxRatio'] != null ? 'Max Ratio 1:${r['maxRatio']}' : 'Classroom Roster',
                            style: TextStyle(fontSize: 12, color: g.muted),
                          ),
                          Row(children: [
                            Text('Open', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: g.primary)),
                            const SizedBox(width: 2),
                            Icon(Icons.chevron_right, size: 16, color: g.primary),
                          ]),
                        ],
                      ),
                    ]),
                  ),
                ),
              ),
          ]);
        }

        final activeId = selectedRoom['id'] as String;
        final room = selectedRoom;
        final roster = ref.watch(rosterProvider(activeId)).maybeWhen(data: (d) => d, orElse: () => <J>[]);
        final rosterLoading = ref.watch(rosterProvider(activeId)).isLoading;
        final sq = _studentQuery.trim().toLowerCase();
        final visible = roster.where((s) => '${s['first_name']} ${s['last_name']}'.toLowerCase().contains(sq)).toList();

        return ListView(padding: const EdgeInsets.all(16), children: [
          // Class details with Back button
          GCard(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                GestureDetector(
                  onTap: () => setState(() => _selectedRoomId = null),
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
                Expanded(child: Text('${room['name']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
              ]),
              const SizedBox(height: 4),
              Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (room['ageBand'] != null) Text('Age Band: ${room['ageBand']}', style: TextStyle(fontSize: 12, color: g.muted)),
                if (room['classCode'] != null)
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: '${room['classCode']}'));
                      toast(context, 'Class code copied.');
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: const Color(0xFFA855F7).withValues(alpha: .1), borderRadius: BorderRadius.circular(999)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('Code: ${room['classCode']}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, fontFamily: 'monospace', color: g.dark ? const Color(0xFFD8B4FE) : const Color(0xFF7E22CE))),
                        const SizedBox(width: 5),
                        Icon(Icons.copy, size: 13, color: g.dark ? const Color(0xFFD8B4FE) : const Color(0xFF7E22CE)),
                      ]),
                    ),
                  ),
              ]),
            ]),
          ),
          const SizedBox(height: 16),
          // Student directory
          GCard(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Students in ${room['name']} (${visible.length})', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              TextField(
                onChanged: (v) => setState(() => _studentQuery = v),
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search student...',
                  prefixIcon: Icon(Icons.search, size: 18, color: g.muted),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: g.border)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: g.border)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: g.primary)),
                ),
              ),
              const SizedBox(height: 12),
              if (rosterLoading)
                const SizedBox(height: 240, child: SkeletonRows())
              else if (visible.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(border: Border.all(color: g.border), borderRadius: BorderRadius.circular(16)),
                  child: Text('No students found in this class.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: g.muted)),
                )
              else
                for (final s in visible)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GestureDetector(
                      onTap: () => _contact(context, s, '${room['name']}'),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: g.surface, border: Border.all(color: g.border), borderRadius: BorderRadius.circular(16)),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                                Text('${s['first_name']} ${s['last_name'] ?? ''}'.trim(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                if (asList(s['allergy_badges']).isNotEmpty) AllergyBadge(asList(s['allergy_badges']).map((b) => b['label']).join(', ')),
                              ]),
                              const SizedBox(height: 2),
                              Text(switch ('${s['attendance_status']}') { 'CHECK_IN' || 'TRANSFER_IN' => 'Checked In', 'CHECK_OUT' => 'Checked Out', 'ABSENT' => 'Absent', _ => 'Not Checked In' }, style: TextStyle(fontSize: 11, color: g.muted)),
                            ]),
                          ),
                          Container(width: 32, height: 32, decoration: BoxDecoration(color: const Color(0xFF10B981).withValues(alpha: .15), shape: BoxShape.circle), child: const Icon(Icons.call, size: 16, color: Color(0xFF059669))),
                        ]),
                      ),
                    ),
                  ),
            ]),
          ),
        ]);
      },
    );
  }
}
