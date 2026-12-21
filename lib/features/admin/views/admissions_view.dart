import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

class AdminAdmissionsView extends ConsumerWidget {
  const AdminAdmissionsView({super.key});

  Future<void> _showNewInquiry(BuildContext context, WidgetRef ref) async {
    final childC = TextEditingController();
    final parentC = TextEditingController();
    final phoneC = TextEditingController();
    final emailC = TextEditingController();
    final notesC = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Admission Inquiry'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: childC, decoration: const InputDecoration(hintText: 'Child Name')),
              const SizedBox(height: 10),
              TextField(controller: parentC, decoration: const InputDecoration(hintText: 'Parent Name')),
              const SizedBox(height: 10),
              TextField(controller: phoneC, keyboardType: TextInputType.phone, decoration: const InputDecoration(hintText: 'Parent Phone')),
              const SizedBox(height: 10),
              TextField(controller: emailC, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(hintText: 'Parent Email (optional)')),
              const SizedBox(height: 10),
              TextField(controller: notesC, maxLines: 2, decoration: const InputDecoration(hintText: 'Notes / Program interest')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit')),
        ],
      ),
    );
    if (ok != true || childC.text.trim().isEmpty || parentC.text.trim().isEmpty) return;
    try {
      await ref.read(apiProvider).post('/admissions/inquiries', {
        'student_name': childC.text.trim(),
        'parent_name': parentC.text.trim(),
        if (phoneC.text.trim().isNotEmpty) 'parent_phone': phoneC.text.trim(),
        if (emailC.text.trim().isNotEmpty) 'parent_email': emailC.text.trim(),
        if (notesC.text.trim().isNotEmpty) 'description': notesC.text.trim(),
      });
      ref.invalidate(adminAdmissionsProvider);
      if (context.mounted) toast(context, 'Inquiry created.');
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _decideGuardian(BuildContext context, WidgetRef ref, String id, bool approve) async {
    try {
      await ref.read(apiProvider).post('/admin/guardian-requests/$id/${approve ? 'approve' : 'reject'}', {});
      ref.invalidate(adminGuardianRequestsProvider);
      ref.invalidate(adminStudentsProvider);
      if (context.mounted) toast(context, approve ? 'Parent approved.' : 'Request declined.');
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.g;
    final admAsync = ref.watch(adminAdmissionsProvider);
    final reqAsync = ref.watch(adminGuardianRequestsProvider);

    return AsyncBody<J>(
      value: admAsync,
      skeleton: const SkeletonList(),
      onRetry: () {
        ref.invalidate(adminAdmissionsProvider);
        ref.invalidate(adminGuardianRequestsProvider);
      },
      builder: (data) {
        final inquiries = asList(data['inquiries'] ?? data['items']);
        final requests = reqAsync.maybeWhen(data: (d) => d, orElse: () => <J>[]);

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminAdmissionsProvider);
            ref.invalidate(adminGuardianRequestsProvider);
            await ref.read(adminAdmissionsProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Enquiry (${inquiries.length})', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                  PillButton(label: '+ New Inquiry', small: true, onTap: () => _showNewInquiry(context, ref)),
                ],
              ),
              if (requests.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('Parent Verification Requests (${requests.length})', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: g.muted)),
                const SizedBox(height: 8),
                ...requests.map((r) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: GCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${r['guardian_name'] ?? 'Parent'} (${r['relation'] ?? 'Parent'})',
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                  Text('Student: ${r['student_name'] ?? ''} ${r['student_code'] ?? ''}',
                                      style: TextStyle(fontSize: 12, color: g.muted)),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () => _decideGuardian(context, ref, '${r['id']}', false),
                              style: TextButton.styleFrom(foregroundColor: G.allergy),
                              child: const Text('Decline'),
                            ),
                            PillButton(
                              label: 'Confirm',
                              small: true,
                              onTap: () => _decideGuardian(context, ref, '${r['id']}', true),
                            ),
                          ],
                        ),
                      ),
                    )),
              ],
              const SizedBox(height: 14),
              if (inquiries.isEmpty)
                const EmptyCard(
                  icon: Icons.person_add_alt_1_outlined,
                  title: 'No inquiries yet',
                  subtitle: 'Tap + New Inquiry to log a prospective family.',
                )
              else
                ...inquiries.map((inq) {
                  final stage = '${inq['stage'] ?? 'NEW'}';
                  final student = '${inq['studentName'] ?? inq['student_name'] ?? 'Child'}';
                  final parent = '${inq['parentName'] ?? inq['parent_name'] ?? ''}';
                  final phone = '${inq['parentPhone'] ?? inq['parent_phone'] ?? ''}';
                  final desc = '${inq['description'] ?? ''}'.trim();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: GCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(child: Text(student, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: g.primary.withValues(alpha: .12),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(stage, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: g.primary)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [parent, phone].where((s) => s.isNotEmpty).join(' · '),
                            style: TextStyle(fontSize: 12.5, color: g.muted),
                          ),
                          if (desc.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(desc, style: const TextStyle(fontSize: 13)),
                          ],
                        ],
                      ),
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
