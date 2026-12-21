import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

const _stages = [
  ('NEW_INQUIRY', 'New Inquiry'),
  ('TOUR_SCHEDULED', 'Tour Scheduled'),
  ('WAITLISTED', 'Waitlisted'),
  ('OFFER_SENT', 'Offer Sent'),
  ('ENROLLED', 'Enrolled'),
  ('ARCHIVED', 'Archived'),
];

String _stageLabel(String s) => _stages.where((e) => e.$1 == s).firstOrNull?.$2 ?? s;

class AdminEnquiryView extends ConsumerWidget {
  const AdminEnquiryView({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final parent = TextEditingController();
    final phone = TextEditingController();
    final student = TextEditingController();
    final notes = TextEditingController();
    var sibling = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('New enquiry'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: parent, decoration: const InputDecoration(hintText: 'Parent name')),
              const SizedBox(height: 8),
              TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(hintText: 'Parent phone (optional)')),
              const SizedBox(height: 8),
              TextField(controller: student, decoration: const InputDecoration(hintText: 'Child name')),
              const SizedBox(height: 8),
              TextField(controller: notes, maxLines: 2, decoration: const InputDecoration(hintText: 'Notes (optional)')),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: sibling,
                onChanged: (v) => setS(() => sibling = v ?? false),
                title: const Text('Sibling already enrolled', style: TextStyle(fontSize: 13)),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
          ],
        ),
      ),
    );
    if (ok != true || parent.text.trim().isEmpty || student.text.trim().isEmpty) return;
    try {
      await ref.read(apiProvider).post('/admissions/inquiries', {
        'parent_name': parent.text.trim(),
        if (phone.text.trim().length >= 6) 'parent_phone': phone.text.trim(),
        'student_name': student.text.trim(),
        if (notes.text.trim().isNotEmpty) 'description': notes.text.trim(),
        'sibling_enrolled': sibling,
      });
      ref.invalidate(adminInquiriesProvider);
      if (context.mounted) toast(context, 'Enquiry added.');
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.g;
    final q = ref.watch(adminSearchProvider).trim().toLowerCase();
    return AsyncBody<List<J>>(
      value: ref.watch(adminInquiriesProvider),
      skeleton: const SkeletonList(),
      onRetry: () => ref.invalidate(adminInquiriesProvider),
      builder: (all) {
        final items = all.where((i) => q.isEmpty || '${i['parentName']} ${i['studentName']}'.toLowerCase().contains(q)).toList();
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(adminInquiriesProvider),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              Expanded(child: Text('Enquiry (${all.length})', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
              PillButton(label: 'New', small: true, icon: Icons.add, onTap: () => _add(context, ref)),
            ]),
            const SizedBox(height: 12),
            if (items.isEmpty) const EmptyCard(icon: Icons.group_add_outlined, title: 'No enquiries', subtitle: 'New admission enquiries will appear here.'),
            for (final i in items)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: g.surfaceAlt, borderRadius: BorderRadius.circular(18), border: Border.all(color: g.border)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${i['studentName']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      Text('${i['parentName']}${i['parentPhone'] != null ? ' · ${i['parentPhone']}' : ''}', style: TextStyle(fontSize: 12, color: g.muted)),
                      if ('${i['description'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${i['description']}', style: const TextStyle(fontSize: 12))),
                      if (i['siblingEnrolled'] == true) const Padding(padding: EdgeInsets.only(top: 4), child: Text('Sibling enrolled', style: TextStyle(fontSize: 11, color: G.success, fontWeight: FontWeight.w600))),
                    ]),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Change stage',
                    onSelected: (stage) async {
                      try {
                        await ref.read(apiProvider).patch('/admissions/inquiries/${i['id']}/stage', {'stage': stage});
                        ref.invalidate(adminInquiriesProvider);
                      } on ApiError catch (e) {
                        if (context.mounted) toast(context, e.message, error: true);
                      }
                    },
                    itemBuilder: (_) => [for (final s in _stages) PopupMenuItem(value: s.$1, child: Text(s.$2))],
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: g.primary.withValues(alpha: .12), borderRadius: BorderRadius.circular(999)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(_stageLabel('${i['stage']}'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: g.primary)),
                        Icon(Icons.arrow_drop_down, size: 16, color: g.primary),
                      ]),
                    ),
                  ),
                ]),
              ),
          ]),
        );
      },
    );
  }
}
