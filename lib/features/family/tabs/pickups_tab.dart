import '../../../widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../family_data.dart';
import '../family_style.dart';

class PickupsTab extends ConsumerStatefulWidget {
  const PickupsTab({super.key, required this.child});
  final J? child;
  @override
  ConsumerState<PickupsTab> createState() => _PickupsTabState();
}

class _PickupsTabState extends ConsumerState<PickupsTab> {
  Future<void> _remove(String sid, String id) async {
    try {
      await ref.read(apiProvider).delete('/family/students/$sid/pickups/$id');
      ref.invalidate(pickupsProvider(sid));
      if (mounted) toast(context, 'Pickup person removed.');
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  void _add(String sid) {
    final name = TextEditingController(), rel = TextEditingController(), phone = TextEditingController();
    bool oneTime = false;
    final g = context.g;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: g.elevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Add Pickup Person', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
            const SizedBox(height: 14),
            TextField(controller: name, decoration: const InputDecoration(hintText: 'Full name')),
            const SizedBox(height: 10),
            TextField(controller: rel, decoration: const InputDecoration(hintText: 'Relation (e.g. Uncle)')),
            const SizedBox(height: 10),
            TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(hintText: 'Phone (optional)')),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: oneTime,
              onChanged: (v) => set(() => oneTime = v ?? false),
              title: const Text('For today only', style: TextStyle(fontSize: 14)),
            ),
            const SizedBox(height: 6),
            PillButton(
              label: 'Save',
              expand: true,
              onTap: () async {
                if (name.text.trim().isEmpty || rel.text.trim().isEmpty) return;
                final body = {
                  'full_name': name.text.trim(),
                  'relation': rel.text.trim(),
                  if (phone.text.trim().isNotEmpty) 'phone': phone.text.trim(),
                  if (oneTime) 'valid_date': DateTime.now().toIso8601String().substring(0, 10),
                };
                try {
                  await ref.read(apiProvider).post('/family/students/$sid/pickups${oneTime ? '/one-time' : ''}', body);
                  ref.invalidate(pickupsProvider(sid));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) toast(context, 'Pickup person added.');
                } on ApiError catch (e) {
                  if (ctx.mounted) toast(ctx, e.message, error: true);
                }
              },
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sid = widget.child?['student_id'] as String?;
    if (sid == null) return const EmptyCard(icon: Icons.child_care, title: 'No linked child');
    final pk = ref.watch(pickupsProvider(sid));
    return RefreshIndicator(
      color: K.purple,
      onRefresh: () async => ref.invalidate(pickupsProvider(sid)),
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 28), children: [
        Row(children: [
          Expanded(child: Text('Pickup', style: K.h1())),
          KButton('Add person', expand: false, small: true, onTap: () => _add(sid)),
        ]),
        const SizedBox(height: 16),
        pk.when(
          skipLoadingOnReload: true,
          loading: () => const SkeletonLines(),
          error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(pickupsProvider(sid))),
          data: (l) => l.isEmpty
              ? const KCard(dashed: true, child: Center(child: Text('No pickup people yet.', style: TextStyle(fontFamily: K.font, fontSize: 12, color: K.muted))))
              : Column(children: [
                  for (final p in l)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: KCard(
                        padding: const EdgeInsets.all(16),
                        child: Row(children: [
                          KAvatar('${p['fullName']}', size: 46, bg: '${p['relation']}'.toLowerCase().contains('mother') ? const Color(0xFFFFE0D9) : K.lilac, fg: '${p['relation']}'.toLowerCase().contains('mother') ? const Color(0xFF9A2F14) : K.purple),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${p['fullName']}', style: K.strong(16)),
                              Text('${p['relation']}${p['phone'] != null ? ' · ${p['phone']}' : ''}${p['isOneTime'] == true ? ' · Today only' : ''}', style: K.body()),
                            ]),
                          ),
                          const SizedBox(width: 8),
                          const KTag('Approved', bg: Color(0xFFD7F4EA), fg: Color(0xFF065F46)),
                          if (p['isPermanent'] != true)
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: GestureDetector(onTap: () => _remove(sid, '${p['id']}'), child: const Icon(Icons.delete_outline, color: G.allergy)),
                            ),
                        ]),
                      ),
                    ),
                ]),
        ),
      ]),
    );
  }
}
