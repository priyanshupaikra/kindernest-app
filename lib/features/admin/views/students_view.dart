import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api.dart';
import '../../../core/format.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';
import 'student_detail_view.dart';

class AdminStudentsView extends ConsumerStatefulWidget {
  const AdminStudentsView({super.key});
  @override
  ConsumerState<AdminStudentsView> createState() => _AdminStudentsViewState();
}

class _AdminStudentsViewState extends ConsumerState<AdminStudentsView> {
  String? _selectedStudentId;

  Future<void> _showAddStudent(BuildContext context, WidgetRef ref) async {
    final firstC = TextEditingController();
    final lastC = TextEditingController();
    final rooms = ref.read(adminRoomsProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);
    String? selectedRoomId = rooms.isNotEmpty ? '${rooms.first['id']}' : null;
    // Backend requires `dob` (CreateStudentSchema); default to ~3 years old like the web form.
    var dob = DateTime(DateTime.now().year - 3, 6, 15);
    String two(int n) => n.toString().padLeft(2, '0');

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
              const SizedBox(height: 10),
              InkWell(
                onTap: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: dob,
                    firstDate: DateTime(DateTime.now().year - 18),
                    lastDate: DateTime.now(),
                  );
                  if (d != null) setS(() => dob = d);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Date of birth'),
                  child: Text('${dob.year}-${two(dob.month)}-${two(dob.day)}'),
                ),
              ),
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
        'dob': '${dob.year}-${two(dob.month)}-${two(dob.day)}',
        if (selectedRoomId != null) 'room_id': selectedRoomId,
      });
      ref.invalidate(adminStudentsProvider);
      ref.invalidate(adminOverviewProvider);
      if (context.mounted) toast(context, 'Student added.');
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _updateStudentStatus(BuildContext context, WidgetRef ref, J s, String status) async {
    try {
      await ref.read(apiProvider).patch('/admin/students/${s['id']}', {'status': status});
      ref.invalidate(adminStudentsProvider);
      ref.invalidate(adminOverviewProvider);
      if (context.mounted) toast(context, 'Updated ${s['first_name']} to $status.');
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _confirmDeleteStudent(BuildContext context, WidgetRef ref, J s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Student?'),
        content: Text('Permanently delete ${s['first_name']} ${s['last_name']}? If they have recorded payments, suspend or deactivate instead.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: G.allergy),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiProvider).delete('/admin/students/${s['id']}');
      ref.invalidate(adminStudentsProvider);
      ref.invalidate(adminOverviewProvider);
      if (context.mounted) toast(context, 'Student deleted.');
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _enterParentPortal(
    BuildContext context,
    WidgetRef ref,
    String studentId,
    String guardianshipId,
  ) async {
    try {
      final res = await ref
          .read(apiProvider)
          .post('/admin/students/$studentId/guardians/$guardianshipId/enter', {});
      await ref.read(authControllerProvider).enterImpersonatedSession(Map<String, dynamic>.from(res));
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  void _showStudentDetail(BuildContext context, WidgetRef ref, J s) {
    final g = context.g;
    final parents = asList(s['parents']);
    final allergies = asList(s['allergies']);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: g.elevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.8),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(color: g.border, borderRadius: BorderRadius.circular(999)),
                  ),
                ),
                Text('${s['first_name']} ${s['last_name']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  '${s['student_code'] ?? ''} · ${(s['room'] as Map?)?['name'] ?? 'Unassigned'}',
                  style: TextStyle(fontSize: 13, color: g.muted),
                ),
                if (allergies.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: allergies
                        .map((a) => Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: G.allergy.withValues(alpha: .12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Allergy: ${a['allergen'] ?? a['label'] ?? ''}',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: G.allergy),
                              ),
                            ))
                        .toList(),
                  ),
                ],
                const SizedBox(height: 18),
                Text('Parents & Guardians', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: g.text)),
                const SizedBox(height: 10),
                if (parents.isEmpty)
                  Text('No parents linked yet.', style: TextStyle(fontSize: 14, color: g.muted))
                else
                  ...parents.map((p) {
                    final email = '${p['email'] ?? ''}'.trim();
                    final phone = '${p['phone'] ?? ''}'.trim();
                    final relation = '${p['relation'] ?? 'Parent'}';
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: g.surfaceAlt,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: g.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: g.surface,
                            child: Text(
                              initials('${p['full_name']}'),
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: g.primary),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${p['full_name'] ?? 'Parent'}',
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: g.primary.withValues(alpha: .12),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        relation,
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: g.primary),
                                      ),
                                    ),
                                  ],
                                ),
                                if (phone.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Icon(Icons.phone_outlined, size: 15, color: g.muted),
                                      const SizedBox(width: 6),
                                      Text(phone, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                                    ],
                                  ),
                                ],
                                if (email.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(Icons.email_outlined, size: 15, color: g.muted),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          email,
                                          style: TextStyle(fontSize: 14, color: g.muted),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                if ('${p['guardianship_id'] ?? ''}'.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: PillButton(
                                      label: 'Enter Portal',
                                      icon: Icons.login,
                                      small: true,
                                      onTap: () {
                                        Navigator.pop(ctx);
                                        _enterParentPortal(
                                          context,
                                          ref,
                                          '${s['id']}',
                                          '${p['guardianship_id']}',
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedStudentId != null) {
      return AdminStudentDetailView(
        key: ValueKey(_selectedStudentId),
        studentId: _selectedStudentId!,
        onBack: () => setState(() => _selectedStudentId = null),
      );
    }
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

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Row(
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
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(adminStudentsProvider);
                  await ref.read(adminStudentsProvider.future);
                },
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [
                    if (list.isEmpty)
                      const EmptyCard(
                        icon: Icons.child_care_outlined,
                        title: 'No students found',
                        subtitle: 'Add a student or clear your search filter.',
                      )
                    else
                      Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: g.surfaceAlt,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: g.border),
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < list.length; i++) ...[
                              if (i > 0) Divider(height: 1, thickness: 1, color: g.border),
                              () {
                                final s = list[i];
                                final name = '${s['first_name']} ${s['last_name']}'.trim();
                                final room = (s['room'] as Map?)?['name'] ?? 'Unassigned';
                                final parents = asList(s['parents']);
                                final allergies = asList(s['allergies']);
                                final status = '${s['status'] ?? 'ACTIVE'}'.toUpperCase();

                                return ListTile(
                                  onTap: () => setState(() => _selectedStudentId = '${s['id']}'),
                                  leading: CircleAvatar(
                                    backgroundColor: g.surface,
                                    child: Text(initials(name), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: g.primary)),
                                  ),
                                  title: Row(
                                    children: [
                                      Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w600))),
                                      if (status != 'ACTIVE')
                                        Container(
                                          margin: const EdgeInsets.only(right: 4),
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: (status == 'SUSPENDED' ? G.warning : status == 'WITHDRAWN' ? G.allergy : g.muted).withValues(alpha: .14),
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            status,
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w700,
                                              color: status == 'SUSPENDED' ? G.warning : status == 'WITHDRAWN' ? G.allergy : g.muted,
                                            ),
                                          ),
                                        ),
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
                                  trailing: PopupMenuButton<String>(
                                    icon: Icon(Icons.more_vert, color: g.muted, size: 20),
                                    onSelected: (action) {
                                      if (action == 'view') {
                                        setState(() => _selectedStudentId = '${s['id']}');
                                      } else if (action == 'enter') {
                                        if (parents.length == 1 && '${parents.first['guardianship_id'] ?? ''}'.isNotEmpty) {
                                          _enterParentPortal(context, ref, '${s['id']}', '${parents.first['guardianship_id']}');
                                        } else {
                                          _showStudentDetail(context, ref, s);
                                        }
                                      } else if (action == 'delete') {
                                        _confirmDeleteStudent(context, ref, s);
                                      } else {
                                        _updateStudentStatus(context, ref, s, action);
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      const PopupMenuItem(value: 'view', child: Text('View Details')),
                                      if (parents.isNotEmpty)
                                        const PopupMenuItem(value: 'enter', child: Text('Enter Parent Portal')),
                                      if (status != 'ACTIVE')
                                        const PopupMenuItem(value: 'ACTIVE', child: Text('Activate Student')),
                                      if (status != 'SUSPENDED')
                                        const PopupMenuItem(value: 'SUSPENDED', child: Text('Suspend Student')),
                                      if (status != 'INACTIVE')
                                        const PopupMenuItem(value: 'INACTIVE', child: Text('Deactivate Student')),
                                      if (status != 'WITHDRAWN')
                                        const PopupMenuItem(value: 'WITHDRAWN', child: Text('Mark Withdrawn')),
                                      const PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Delete Student', style: TextStyle(color: G.allergy)),
                                      ),
                                    ],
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
          ],
        );
      },
    );
  }
}
