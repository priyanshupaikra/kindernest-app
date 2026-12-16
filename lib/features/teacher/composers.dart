import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import 'teacher_data.dart';

const _types = ['NOTE', 'MEAL', 'NAP', 'POTTY', 'MEDS', 'HEALTH'];

Future<void> showActivityComposer(BuildContext context, WidgetRef ref, Future<void> Function() onSync) async {
  final rooms = await ref.read(roomsProvider.future);
  if (!context.mounted || rooms.isEmpty) return;
  final g = context.g;
  String room = ref.read(activeRoomIdProvider) ?? rooms.first['id'] as String;
  String type = 'NOTE';
  final notes = TextEditingController();
  final picked = <String>{};
  bool busy = false;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: g.elevated,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Consumer(builder: (ctx, ref, _) {
        final roster = ref.watch(rosterProvider(room));
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Log activity', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: room,
                decoration: const InputDecoration(hintText: 'Room'),
                items: [for (final r in rooms) DropdownMenuItem(value: r['id'] as String, child: Text('${r['name']}'))],
                onChanged: (v) => set(() { room = v!; picked.clear(); }),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [for (final t in _types) FilterPill(label: t, icon: Icons.label_outline, active: type == t, onTap: () => set(() => type = t))]),
              const SizedBox(height: 12),
              TextField(controller: notes, maxLines: 3, decoration: const InputDecoration(hintText: 'Notes')),
              const SizedBox(height: 12),
              Row(children: [
                const Text('Children', style: TextStyle(fontWeight: FontWeight.w700)),
                const Spacer(),
                roster.maybeWhen(
                  data: (l) => TextButton(
                    onPressed: () => set(() {
                      if (picked.length == l.length) { picked.clear(); } else { picked..clear()..addAll(l.map((s) => s['student_id'] as String)); }
                    }),
                    child: Text(picked.length == l.length ? 'Clear' : 'Select all'),
                  ),
                  orElse: () => const SizedBox(),
                ),
              ]),
              roster.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text('$e'),
                data: (l) => Wrap(spacing: 6, runSpacing: 4, children: [
                  for (final s in l)
                    FilterChip(
                      label: Text('${s['first_name']}'),
                      selected: picked.contains(s['student_id']),
                      onSelected: (v) => set(() => v ? picked.add(s['student_id']) : picked.remove(s['student_id'])),
                    ),
                ]),
              ),
              const SizedBox(height: 16),
              PillButton(
                label: busy ? 'Saving…' : 'Save for ${picked.length} child(ren)',
                expand: true,
                onTap: busy || picked.isEmpty
                    ? null
                    : () async {
                        set(() => busy = true);
                        final q = ref.read(offlineQueueProvider);
                        for (final id in picked) {
                          await q.enqueue('ACTIVITY', {
                            'student_id': id,
                            'room_id': room,
                            'type': type,
                            'data': {'notes': notes.text.trim(), 'title': type == 'NOTE' ? 'Class Update' : type},
                          });
                        }
                        await onSync();
                        ref.invalidate(activitiesProvider);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
              ),
            ]),
          ),
        );
      }),
    ),
  );
}

Future<void> showIncidentComposer(BuildContext context, WidgetRef ref) async {
  final rooms = await ref.read(roomsProvider.future);
  final students = <J>[];
  for (final r in rooms) {
    students.addAll(await ref.read(rosterProvider(r['id'] as String).future));
  }
  if (!context.mounted) return;
  final g = context.g;
  String? sid = students.isEmpty ? null : students.first['student_id'] as String;
  final type = TextEditingController(text: 'Minor injury');
  final desc = TextEditingController();
  final action = TextEditingController();
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: g.elevated,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Report Incident', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: sid,
              decoration: const InputDecoration(hintText: 'Child'),
              items: [for (final s in students) DropdownMenuItem(value: s['student_id'] as String, child: Text('${s['first_name']} ${s['last_name'] ?? ''}'))],
              onChanged: (v) => set(() => sid = v),
            ),
            const SizedBox(height: 10),
            TextField(controller: type, decoration: const InputDecoration(hintText: 'Type')),
            const SizedBox(height: 10),
            TextField(controller: desc, maxLines: 3, decoration: const InputDecoration(hintText: 'What happened')),
            const SizedBox(height: 10),
            TextField(controller: action, maxLines: 2, decoration: const InputDecoration(hintText: 'Action taken')),
            const SizedBox(height: 16),
            PillButton(
              label: 'Submit report',
              expand: true,
              onTap: () async {
                if (sid == null || desc.text.trim().isEmpty || action.text.trim().isEmpty || type.text.trim().isEmpty) {
                  toast(ctx, 'Fill every field.', error: true);
                  return;
                }
                try {
                  await ref.read(apiProvider).post('/incidents', {
                    'student_id': sid,
                    'type': type.text.trim(),
                    'description': desc.text.trim(),
                    'action_taken': action.text.trim(),
                  });
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) toast(context, 'Incident reported.');
                } on ApiError catch (e) {
                  if (ctx.mounted) toast(ctx, e.message, error: true);
                }
              },
            ),
          ]),
        ),
      ),
    ),
  );
}
