import '../../../widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../family_data.dart';

class PickupsTab extends ConsumerStatefulWidget {
  const PickupsTab({super.key, required this.child});
  final J? child;
  @override
  ConsumerState<PickupsTab> createState() => _PickupsTabState();
}

class _PickupsTabState extends ConsumerState<PickupsTab> {
  String? _pin;

  Future<void> _code(String sid) async {
    try {
      final r = await ref.read(apiProvider).get('/family/students/$sid/checkin-code');
      setState(() => _pin = '${r['pin']}');
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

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
    final g = context.g;
    final sid = widget.child?['student_id'] as String?;
    if (sid == null) return const EmptyCard(icon: Icons.child_care, title: 'No linked child');
    final pk = ref.watch(pickupsProvider(sid));
    return ListView(children: [
      HeroBanner(
        compact: true,
        title: 'Pickups',
        subtitle: 'Only approved people can collect your child',
        trailing: PillButton(label: 'Add Pickup', icon: Icons.person_add_alt, small: true, onTap: () => _add(sid)),
      ),
      const SizedBox(height: 14),
      GCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Check-In Code', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (_pin != null)
            Center(child: Text(_pin!, style: TextStyle(fontSize: 34, letterSpacing: 8, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: g.primary)))
          else
            Text('Reveal your one-time code to show at the front desk (valid 5 minutes).', style: TextStyle(fontSize: 12, color: g.muted)),
          const SizedBox(height: 10),
          PillButton(label: _pin == null ? 'Show code' : 'New code', icon: Icons.qr_code_2, small: true, onTap: () => _code(sid)),
        ]),
      ),
      const SizedBox(height: 12),
      GCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Approved Pickup People', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          pk.when(
            loading: () => const SkeletonLines(),
            error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(pickupsProvider(sid))),
            data: (l) => l.isEmpty
                ? Text('No pickup people yet.', style: TextStyle(fontSize: 12, color: g.muted))
                : Column(children: [
                    for (final p in l)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(16)),
                        child: Row(children: [
                          Avatar('${p['fullName']}'),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${p['fullName']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                              Text('${p['relation']}${p['phone'] != null ? ' · ${p['phone']}' : ''}${p['isOneTime'] == true ? ' · Today only' : ''}', style: TextStyle(fontSize: 12, color: g.muted)),
                            ]),
                          ),
                          if (p['isPermanent'] != true)
                            IconButton(icon: const Icon(Icons.delete_outline, color: G.allergy), onPressed: () => _remove(sid, '${p['id']}')),
                        ]),
                      ),
                  ]),
          ),
        ]),
      ),
    ]);
  }
}
