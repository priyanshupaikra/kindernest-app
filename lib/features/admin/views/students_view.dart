import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api.dart';
import '../../../core/format.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

class AdminStudentsView extends ConsumerWidget {
  const AdminStudentsView({super.key});

  Future<void> _showAddStudent(BuildContext context, WidgetRef ref) async {
    final firstC = TextEditingController();
    final lastC = TextEditingController();
    final rooms = ref.read(adminRoomsProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);
    String? selectedRoomId = rooms.isNotEmpty ? '${rooms.first['id']}' : null;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Add Student'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: firstC, decoration: const InputDecoration(hintText: 'First Name')),
              const SizedBox(height: 10),
              TextField(controller: lastC, decoration: const InputDecoration(hintText: 'Last Name')),
              if (rooms.isNotEmpty) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedRoomId,
                  items: rooms
                      .map((r) => DropdownMenuItem(value: '${r['id']}', child: Text('${r['name']}')))
                      .toList(),
                  onChanged: (v) => setS(() => selectedRoomId = v),
                  decoration: const InputDecoration(labelText: 'Class'),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
          ],
        ),
      ),
    );
    if (ok != true || firstC.text.trim().isEmpty) return;
    try {
      await ref.read(apiProvider).post('/admin/students', {
        'first_name': firstC.text.trim(),
        'last_name': lastC.text.trim(),
        if (selectedRoomId != null) 'room_id': selectedRoomId,
      });
      ref.invalidate(adminStudentsProvider);
      ref.invalidate(adminOverviewProvider);
      if (context.mounted) toast(context, 'Student added.');
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  void _showStudentDetail(BuildContext context, J s) {
    final g = context.g;
    final parents = asList(s['parents']);
    final allergies = asList(s['allergies']);
    showModalBottomSheet(
      context: context,
      backgroundColor: g.elevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${s['first_name']} ${s['last_name']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              '${s['student_code'] ?? ''} · ${(s['room'] as Map?)?['name'] ?? 'Unassigned'}',
              style: TextStyle(fontSize: 12, color: g.muted),
            ),
            if (allergies.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: allergies
                    .map((a) => Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: G.allergy.withValues(alpha: .12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Allergy: ${a['allergen'] ?? a['label'] ?? ''}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: G.allergy),
                          ),
                        ))
                    .toList(),
              ),
            ],
            const SizedBox(height: 14),
            Text('Parents & Guardians', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: g.muted)),
            const SizedBox(height: 6),
            if (parents.isEmpty)
              Text('No parents linked yet.', style: TextStyle(fontSize: 13, color: g.muted))
            else
              ...parents.map((p) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: g.surface,
                          child: Text(initials('${p['full_name']}'), style: TextStyle(fontSize: 11, color: g.primary)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${p['full_name']} (${p['relation'] ?? 'Parent'})', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                              Text(
                                [p['email'], p['phone']].where((e) => e != null && '$e'.isNotEmpty).join(' · '),
                                style: TextStyle(fontSize: 11, color: g.muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.g;
    final q = ref.watch(adminSearchProvider).trim().toLowerCase();
    final studentsAsync = ref.watch(adminStudentsProvider);

    return AsyncBody<List<J>>(
      value: studentsAsync,
      skeleton: const SkeletonList(),
      onRetry: () => ref.invalidate(adminStudentsProvider),
      builder: (all) {
        final list = all.where((s) {
          if (q.isEmpty) return true;
          final name = '${s['first_name']} ${s['last_name']}'.toLowerCase();
          final code = '${s['student_code'] ?? ''}'.toLowerCase();
          return name.contains(q) || code.contains(q);
        }).toList();

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminStudentsProvider);
            await ref.read(adminStudentsProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Students (${list.length})', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                  PillButton(
                    label: '+ Add Student',
                    small: true,
                    onTap: () => _showAddStudent(context, ref),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const EmptyCard(
                  icon: Icons.child_care_outlined,
                  title: 'No students found',
                  subtitle: 'Add a student or clear your search filter.',
                )
              else
                ...list.map((s) {
                  final name = '${s['first_name']} ${s['last_name']}'.trim();
                  final room = (s['room'] as Map?)?['name'] ?? 'Unassigned';
                  final parents = asList(s['parents']);
                  final allergies = asList(s['allergies']);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: g.surfaceAlt,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: g.border),
                    ),
                    child: ListTile(
                      onTap: () => _showStudentDetail(context, s),
                      leading: CircleAvatar(
                        backgroundColor: g.surface,
                        child: Text(initials(name), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: g.primary)),
                      ),
                      title: Row(
                        children: [
                          Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w600))),
                          if (allergies.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(color: G.allergy.withValues(alpha: .12), borderRadius: BorderRadius.circular(999)),
                              child: const Text('Allergy', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: G.allergy)),
                            ),
                        ],
                      ),
                      subtitle: Text(
                        '$room · ${parents.length} ${parents.length == 1 ? 'parent' : 'parents'}',
                        style: TextStyle(fontSize: 12, color: g.muted),
                      ),
                      trailing: Icon(Icons.chevron_right, color: g.muted),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}
