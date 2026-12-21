import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

class AdminStaffView extends ConsumerStatefulWidget {
  const AdminStaffView({super.key});
  @override
  ConsumerState<AdminStaffView> createState() => _AdminStaffViewState();
}

class _AdminStaffViewState extends ConsumerState<AdminStaffView> {
  String? _selectedStaffId;

  Future<void> _showAddTeacher(BuildContext context) async {
    final nameC = TextEditingController();
    final emailC = TextEditingController();
    final passC = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Teacher'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameC, decoration: const InputDecoration(hintText: 'Full Name')),
            const SizedBox(height: 10),
            TextField(controller: emailC, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(hintText: 'Email')),
            const SizedBox(height: 10),
            TextField(controller: passC, decoration: const InputDecoration(hintText: 'Password (optional)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
        ],
      ),
    );
    if (ok != true || nameC.text.trim().isEmpty) return;
    try {
      await ref.read(apiProvider).post('/staff', {
        'full_name': nameC.text.trim(),
        if (emailC.text.trim().isNotEmpty) 'email': emailC.text.trim(),
        if (passC.text.trim().isNotEmpty) 'password': passC.text.trim(),
        'role': 'TEACHER',
        'pin': '1234',
      });
      ref.invalidate(adminStaffProvider);
      ref.invalidate(adminOverviewProvider);
      if (context.mounted) toast(context, 'Teacher added.');
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _showEditTeacher(BuildContext context, J st, List<J> rooms) async {
    final nameC = TextEditingController(text: '${st['full_name'] ?? ''}');
    final selectedRooms = asList(st['assigned_rooms']).map((r) => '${r['id']}').toSet();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Edit Teacher / Assign Classes'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Full Name')),
                if (rooms.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Text('Assign Classes (leave empty for all)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  for (final r in rooms)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${r['name']}${r['class_code'] != null ? ' (${r['class_code']})' : ''}', style: const TextStyle(fontSize: 13)),
                      value: selectedRooms.contains('${r['id']}'),
                      onChanged: (v) => setS(() {
                        if (v == true) {
                          selectedRooms.add('${r['id']}');
                        } else {
                          selectedRooms.remove('${r['id']}');
                        }
                      }),
                    ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true || nameC.text.trim().isEmpty) return;
    try {
      await ref.read(apiProvider).patch('/staff/${st['id']}', {
        'full_name': nameC.text.trim(),
        'assigned_room_ids': selectedRooms.toList(),
      });
      ref.invalidate(adminStaffProvider);
      if (context.mounted) toast(context, 'Teacher updated.');
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _generateCredentials(BuildContext context, J st) async {
    try {
      final res = await ref.read(apiProvider).post('/staff/${st['id']}/generate-credentials', {});
      if (!context.mounted) return;
      final email = '${res['email'] ?? st['email'] ?? ''}';
      final pw = '${res['temporary_password'] ?? ''}';
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Credentials · ${st['full_name']}'),
          content: SelectableText('Email: $email\nPassword: $pw'),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: 'Email: $email\nPassword: $pw'));
                Navigator.pop(ctx);
                toast(context, 'Copied credentials.');
              },
              child: const Text('Copy'),
            ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ],
        ),
      );
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _toggleSuspendTeacher(BuildContext context, J st) async {
    final isSuspended = '${st['status'] ?? 'ACTIVE'}'.toUpperCase() == 'SUSPENDED';
    final nextStatus = isSuspended ? 'ACTIVE' : 'SUSPENDED';
    try {
      await ref.read(apiProvider).patch('/staff/${st['id']}', {'status': nextStatus});
      ref.invalidate(adminStaffProvider);
      if (context.mounted) {
        toast(context, isSuspended ? 'Activated ${st['full_name']}.' : 'Suspended ${st['full_name']}.');
      }
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _enterTeacherDashboard(BuildContext context, J st) async {
    try {
      final res = await ref.read(apiProvider).post('/staff/${st['id']}/enter', {});
      await ref.read(authControllerProvider).enterImpersonatedSession(Map<String, dynamic>.from(res));
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _confirmDeleteTeacher(BuildContext context, J st) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Teacher?'),
        content: Text('Remove ${st['full_name']} from this school branch?'),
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
      await ref.read(apiProvider).delete('/staff/${st['id']}');
      if (_selectedStaffId == st['id']) setState(() => _selectedStaffId = null);
      ref.invalidate(adminStaffProvider);
      ref.invalidate(adminOverviewProvider);
      if (context.mounted) toast(context, 'Teacher deleted.');
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final q = ref.watch(adminSearchProvider).trim().toLowerCase();
    final staffAsync = ref.watch(adminStaffProvider);
    final roomsList = ref.watch(adminRoomsProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);

    return AsyncBody<List<J>>(
      value: staffAsync,
      skeleton: const SkeletonList(),
      onRetry: () => ref.invalidate(adminStaffProvider),
      builder: (all) {
        final selected = _selectedStaffId == null ? null : all.where((s) => s['id'] == _selectedStaffId).firstOrNull;
        if (selected != null) {
          final assigned = asList(selected['assigned_rooms']);
          final isSusp = '${selected['status'] ?? 'ACTIVE'}'.toUpperCase() == 'SUSPENDED';
          final parts = '${selected['full_name'] ?? 'T'}'.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
          final initials = parts.length >= 2
              ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
              : (parts.isNotEmpty ? parts[0][0].toUpperCase() : 'T');

          return PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) setState(() => _selectedStaffId = null);
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: () => setState(() => _selectedStaffId = null),
                      child: const Text('← Back to Teachers', style: TextStyle(fontSize: 12)),
                    ),
                    const Spacer(),
                    OutlinedButton(
                      onPressed: () {
                        ref.read(adminMsgChannelProvider.notifier).state = 'STAFF';
                        ref.read(adminViewProvider.notifier).state = 'chats';
                      },
                      child: const Text('Message', style: TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(width: 8),
                    PillButton(
                      label: 'Edit Classes',
                      small: true,
                      onTap: () => _showEditTeacher(context, selected, roomsList),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                GCard(
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: g.primary.withValues(alpha: .16),
                        child: Text(initials, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: g.primary)),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    '${selected['full_name']}',
                                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: (isSusp ? G.warning : G.success).withValues(alpha: .16),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    isSusp ? 'Suspended' : 'Active',
                                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: isSusp ? G.warning : G.success),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text('${selected['email'] ?? 'No email'}', style: TextStyle(fontSize: 12, color: g.muted)),
                            if ('${selected['phone'] ?? ''}'.isNotEmpty)
                              Text('${selected['phone']}', style: TextStyle(fontSize: 12, color: g.muted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                GCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(child: Text('Connected Classes', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(999)),
                            child: Text('${assigned.length} ${assigned.length == 1 ? 'Class' : 'Classes'}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (assigned.isEmpty)
                        Text('Not restricted to specific classes (has access to all classes).', style: TextStyle(fontSize: 12, color: g.muted))
                      else
                        for (final rm in assigned)
                          () {
                            final detail = roomsList.where((x) => '${x['id']}' == '${rm['id']}').firstOrNull;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: g.elevated,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: g.border),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.meeting_room_outlined, size: 18, color: g.primary),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('${rm['name']}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                                        if (detail != null)
                                          Text('Age ${detail['age_band']} · Ratio 1:${detail['max_ratio']}', style: TextStyle(fontSize: 11.5, color: g.muted)),
                                      ],
                                    ),
                                  ),
                                  if (rm['classCode'] != null || rm['class_code'] != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(999)),
                                      child: Text('${rm['classCode'] ?? rm['class_code']}', style: TextStyle(fontSize: 11, fontFamily: 'monospace', fontWeight: FontWeight.w600, color: g.primary)),
                                    ),
                                ],
                              ),
                            );
                          }(),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        final list = all.where((st) {
          if (q.isEmpty) return true;
          return '${st['full_name']}'.toLowerCase().contains(q) ||
              '${st['email'] ?? ''}'.toLowerCase().contains(q);
        }).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Teachers (${list.length})', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                  PillButton(
                    label: '+ Add Teacher',
                    small: true,
                    onTap: () => _showAddTeacher(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(adminStaffProvider);
                  await ref.read(adminStaffProvider.future);
                },
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [
                    if (list.isEmpty)
                      const EmptyCard(
                        icon: Icons.badge_outlined,
                        title: 'No teachers yet',
                        subtitle: 'Add a teacher to assign classes and generate login credentials.',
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
                                final st = list[i];
                                final rooms = asList(st['assigned_rooms']);
                                return InkWell(
                                  onTap: () => setState(() => _selectedStaffId = '${st['id']}'),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Row(
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      '${st['full_name']}',
                                                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  if ('${st['status'] ?? 'ACTIVE'}'.toUpperCase() == 'SUSPENDED') ...[
                                                    const SizedBox(width: 6),
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: G.warning.withValues(alpha: .16),
                                                        borderRadius: BorderRadius.circular(999),
                                                      ),
                                                      child: const Text(
                                                        'SUSPENDED',
                                                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: G.warning),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                            PopupMenuButton<String>(
                                              icon: Icon(Icons.more_vert, color: g.muted, size: 20),
                                              onSelected: (action) {
                                                if (action == 'profile') {
                                                  setState(() => _selectedStaffId = '${st['id']}');
                                                } else if (action == 'edit') {
                                                  _showEditTeacher(context, st, roomsList);
                                                } else if (action == 'enter') {
                                                  _enterTeacherDashboard(context, st);
                                                } else if (action == 'pw') {
                                                  _generateCredentials(context, st);
                                                } else if (action == 'suspend') {
                                                  _toggleSuspendTeacher(context, st);
                                                } else if (action == 'delete') {
                                                  _confirmDeleteTeacher(context, st);
                                                }
                                              },
                                              itemBuilder: (_) {
                                                final isSusp = '${st['status'] ?? 'ACTIVE'}'.toUpperCase() == 'SUSPENDED';
                                                return [
                                                  const PopupMenuItem(value: 'profile', child: Text('View Profile')),
                                                  const PopupMenuItem(value: 'edit', child: Text('Edit / Assign Classes')),
                                                  if (!isSusp)
                                                    const PopupMenuItem(value: 'enter', child: Text('Enter Dashboard')),
                                                  const PopupMenuItem(value: 'pw', child: Text('Generate Password')),
                                                  PopupMenuItem(
                                                    value: 'suspend',
                                                    child: Text(isSusp ? 'Activate Teacher' : 'Suspend Teacher'),
                                                  ),
                                                  const PopupMenuItem(
                                                    value: 'delete',
                                                    child: Text('Delete Teacher', style: TextStyle(color: G.allergy)),
                                                  ),
                                                ];
                                              },
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text('${st['email'] ?? 'No email'}', style: TextStyle(fontSize: 12, color: g.muted)),
                                        const SizedBox(height: 8),
                                        if (rooms.isEmpty)
                                          Text('All Classes', style: TextStyle(fontSize: 11.5, color: g.muted))
                                        else
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 6,
                                            children: [
                                              for (final r in rooms)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                  decoration: BoxDecoration(
                                                    color: g.elevated,
                                                    borderRadius: BorderRadius.circular(999),
                                                    border: Border.all(color: g.border),
                                                  ),
                                                  child: Text(
                                                    '${r['name']}${r['classCode'] != null || r['class_code'] != null ? ' (${r['classCode'] ?? r['class_code']})' : ''}',
                                                    style: const TextStyle(fontSize: 11),
                                                  ),
                                                ),
                                            ],
                                          ),
                                      ],
                                    ),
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
