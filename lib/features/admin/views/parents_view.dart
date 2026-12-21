import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api.dart';
import '../../../core/format.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

class AdminParentsView extends ConsumerWidget {
  const AdminParentsView({super.key});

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

  Future<void> _verifyParent(BuildContext context, WidgetRef ref, String guardianshipId) async {
    try {
      await ref.read(apiProvider).post('/admin/guardian-requests/$guardianshipId/approve', {});
      ref.invalidate(adminStudentsProvider);
      ref.invalidate(adminGuardianRequestsProvider);
      if (context.mounted) toast(context, 'Parent verified.');
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _unlinkParent(
    BuildContext context,
    WidgetRef ref,
    String studentId,
    String guardianshipId,
    String parentName,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unlink Parent?'),
        content: Text('Remove $parentName as a guardian for this student?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: G.allergy),
            child: const Text('Unlink'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiProvider).delete('/admin/students/$studentId/guardians/$guardianshipId');
      ref.invalidate(adminStudentsProvider);
      if (context.mounted) toast(context, 'Parent unlinked.');
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  void _showParentsSheet(BuildContext context, WidgetRef ref, J s) {
    final g = context.g;
    final studentId = '${s['id']}';
    final studentName = '${s['first_name']} ${s['last_name'] ?? ''}'.trim();
    final room = (s['room'] as Map?)?['name'] ?? 'Unassigned';
    final parents = asList(s['parents']);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: g.elevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.82),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(color: g.border, borderRadius: BorderRadius.circular(999)),
                  ),
                ),
                Text(studentName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text('${s['student_code'] ?? ''} · $room', style: TextStyle(fontSize: 13, color: g.muted)),
                const SizedBox(height: 16),
                Text('Parents & Guardians', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: g.text)),
                const SizedBox(height: 10),
                if (parents.isEmpty)
                  Text('No parents linked yet.', style: TextStyle(fontSize: 14, color: g.muted))
                else
                  ...parents.map((p) {
                    final pName = '${p['full_name'] ?? 'Parent'}';
                    final relation = '${p['relation'] ?? 'Parent'}';
                    final email = '${p['email'] ?? ''}'.trim();
                    final phone = '${p['phone'] ?? ''}'.trim();
                    final verified = p['approved_by_admin'] != false;
                    final guardianshipId = '${p['guardianship_id'] ?? ''}';

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: g.surfaceAlt,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: g.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: g.surface,
                                child: Text(initials(pName), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: g.primary)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(pName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: g.primary.withValues(alpha: .12),
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                          child: Text(relation, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: g.primary)),
                                        ),
                                        if (!verified) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: G.warning.withValues(alpha: .15),
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: const Text('Pending', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: G.warning)),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (phone.isNotEmpty) ...[
                            const SizedBox(height: 10),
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
                                  child: Text(email, style: TextStyle(fontSize: 14, color: g.muted), overflow: TextOverflow.ellipsis),
                                ),
                              ],
                            ),
                          ],
                          if (guardianshipId.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                PillButton(
                                  label: 'Enter Portal',
                                  icon: Icons.login,
                                  small: true,
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    _enterParentPortal(context, ref, studentId, guardianshipId);
                                  },
                                ),
                                if (!verified)
                                  PillButton(
                                    label: 'Verify',
                                    icon: Icons.verified_outlined,
                                    small: true,
                                    onTap: () {
                                      Navigator.pop(ctx);
                                      _verifyParent(context, ref, guardianshipId);
                                    },
                                  ),
                                TextButton.icon(
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    _unlinkParent(context, ref, studentId, guardianshipId, pName);
                                  },
                                  style: TextButton.styleFrom(foregroundColor: G.allergy),
                                  icon: const Icon(Icons.link_off, size: 16),
                                  label: const Text('Unlink'),
                                ),
                              ],
                            ),
                          ],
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
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.g;
    final q = ref.watch(adminSearchProvider).trim().toLowerCase();
    final studentsAsync = ref.watch(adminStudentsProvider);

    return AsyncBody<List<J>>(
      value: studentsAsync,
      skeleton: const SkeletonList(),
      onRetry: () => ref.invalidate(adminStudentsProvider),
      builder: (students) {
        final list = students.where((s) {
          final parents = asList(s['parents']);
          if (parents.isEmpty) return false;
          if (q.isEmpty) return true;
          final sName = '${s['first_name']} ${s['last_name'] ?? ''}'.toLowerCase();
          if (sName.contains(q)) return true;
          return parents.any((p) =>
              '${p['full_name'] ?? ''}'.toLowerCase().contains(q) ||
              '${p['email'] ?? ''}'.toLowerCase().contains(q) ||
              '${p['phone'] ?? ''}'.toLowerCase().contains(q));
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
                  Text('Parents (${list.length})', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                  PillButton(
                    label: 'Students',
                    icon: Icons.child_care_outlined,
                    small: true,
                    onTap: () => ref.read(adminViewProvider.notifier).state = 'students',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const EmptyCard(
                  icon: Icons.family_restroom_outlined,
                  title: 'No parents found',
                  subtitle: 'Link parents from the Students page or clear your search filter.',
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
                          final sName = '${s['first_name']} ${s['last_name'] ?? ''}'.trim();
                          final parents = asList(s['parents']);

                          return ListTile(
                            onTap: () => _showParentsSheet(context, ref, s),
                            leading: CircleAvatar(
                              backgroundColor: g.surface,
                              child: Text(initials(sName), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: g.primary)),
                            ),
                            title: Text(sName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: parents.map((p) {
                                  final rel = '${p['relation'] ?? 'Parent'}';
                                  final label = rel[0].toUpperCase() + rel.substring(1).toLowerCase();
                                  return Text(
                                    '$label: ${p['full_name'] ?? 'Parent'}',
                                    style: TextStyle(fontSize: 12.5, color: g.muted),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  );
                                }).toList(),
                              ),
                            ),
                            trailing: Icon(Icons.chevron_right, size: 18, color: g.muted),
                          );
                        }(),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
