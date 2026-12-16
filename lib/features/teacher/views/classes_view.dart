import '../../../widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../teacher_data.dart';

/// Web "Classes & Student Directory".
class ClassesView extends ConsumerWidget {
  const ClassesView({super.key});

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
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.g;
    final q = ref.watch(teacherSearchProvider).trim().toLowerCase();
    return AsyncBody<List<J>>(
      value: ref.watch(roomsProvider),
      onRetry: () => ref.invalidate(roomsProvider),
      builder: (rooms) {
        if (rooms.isEmpty) return const EmptyCard(icon: Icons.school_outlined, title: 'No classes yet');
        final activeId = rooms.any((r) => r['id'] == ref.watch(activeRoomIdProvider)) ? ref.watch(activeRoomIdProvider)! : rooms.first['id'] as String;
        final room = rooms.firstWhere((r) => r['id'] == activeId);
        final roster = ref.watch(rosterProvider(activeId)).maybeWhen(data: (d) => d, orElse: () => <J>[]);
        final rosterLoading = ref.watch(rosterProvider(activeId)).isLoading;
        final inCount = roster.where((s) => isIn(s['attendance_status'] as String?)).length;
        final outCount = roster.where((s) => s['attendance_status'] == 'CHECK_OUT').length;
        final allergyCount = roster.where((s) => asList(s['allergy_badges']).isNotEmpty).length;
        final visible = roster.where((s) => '${s['first_name']} ${s['last_name']}'.toLowerCase().contains(q)).toList();

        return ListView(children: [
          // Hero with room pills
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(gradient: g.heroGradient, borderRadius: BorderRadius.circular(24), border: Border.all(color: g.border.withValues(alpha: .6))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Classes & Student Directory', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -.3, color: g.dark ? Colors.white : const Color(0xFF1E293B))),
              const SizedBox(height: 4),
              Text('Select a class to view class details, student roster, and call parents directly.', style: TextStyle(fontSize: 12, color: g.dark ? const Color(0xFFCBD5E1) : const Color(0xFF475569))),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final r in rooms)
                  GestureDetector(
                    onTap: () => ref.read(activeRoomIdProvider.notifier).state = r['id'] as String,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: r['id'] == activeId ? G.pillGradient : null,
                        color: r['id'] == activeId ? null : g.elevated,
                        border: r['id'] == activeId ? null : Border.all(color: g.border),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text('${r['name']}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: r['id'] == activeId ? Colors.white : g.text)),
                    ),
                  ),
              ]),
            ]),
          ),
          const SizedBox(height: 16),
          // Class details
          GCard(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${room['name']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (room['ageBand'] != null) Text('Age Band: ${room['ageBand']}', style: TextStyle(fontSize: 12, color: g.muted)),
                if (room['classCode'] != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    decoration: BoxDecoration(color: const Color(0xFFA855F7).withValues(alpha: .1), borderRadius: BorderRadius.circular(999)),
                    child: Text('Code: ${room['classCode']}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, fontFamily: 'monospace', color: g.dark ? const Color(0xFFD8B4FE) : const Color(0xFF7E22CE))),
                  ),
                if (room['maxRatio'] != null) Text('Max Ratio: 1:${room['maxRatio']}', style: TextStyle(fontSize: 12, color: g.muted)),
              ]),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: g.border))),
                child: GestureDetector(
                  onTap: () => ref.read(teacherViewProvider.notifier).state = 'roster',
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(color: g.surface, border: Border.all(color: g.border), borderRadius: BorderRadius.circular(999)),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [Text('Open Classroom Feed', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600))]),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.9,
                children: [
                  _Box('Checked In', '$inCount / ${roster.length}', const Color(0xFF10B981), g.dark ? const Color(0xFF6EE7B7) : const Color(0xFF047857)),
                  _Box('Checked Out', '$outCount', const Color(0xFF64748B), g.dark ? const Color(0xFFCBD5E1) : const Color(0xFF334155)),
                  _Box('Allergies', '$allergyCount', const Color(0xFFF59E0B), g.dark ? const Color(0xFFFCD34D) : const Color(0xFFB45309)),
                  _Box('Total Students', '${roster.length}', const Color(0xFFA855F7), g.dark ? const Color(0xFFD8B4FE) : const Color(0xFF7E22CE)),
                ],
              ),
            ]),
          ),
          const SizedBox(height: 16),
          // Student directory
          GCard(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Students in ${room['name']} (${visible.length})', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('Tap a student to view parent & call', style: TextStyle(fontSize: 12, color: g.muted)),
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

class _Box extends StatelessWidget {
  const _Box(this.label, this.value, this.color, this.labelColor);
  final String label, value;
  final Color color, labelColor;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(16)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: labelColor)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, fontFamily: 'monospace')),
        ]),
      );
}
