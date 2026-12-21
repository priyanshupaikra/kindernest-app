import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api.dart';
import '../../../core/format.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

class AdminRoomsView extends ConsumerWidget {
  const AdminRoomsView({super.key});

  Future<void> _showAddRoom(BuildContext context, WidgetRef ref) async {
    final nameC = TextEditingController();
    final ageC = TextEditingController(text: '2-3 yrs');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Class'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameC, decoration: const InputDecoration(hintText: 'Class Name (e.g. Junior Champs)')),
            const SizedBox(height: 10),
            TextField(controller: ageC, decoration: const InputDecoration(hintText: 'Age Band (e.g. 2-3 yrs)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
        ],
      ),
    );
    if (ok != true || nameC.text.trim().isEmpty) return;
    try {
      await ref.read(apiProvider).post('/admin/rooms', {
        'name': nameC.text.trim(),
        'age_band': ageC.text.trim().isEmpty ? '2-4 yrs' : ageC.text.trim(),
      });
      ref.invalidate(adminRoomsProvider);
      ref.invalidate(adminOverviewProvider);
      if (context.mounted) toast(context, 'Class created.');
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.g;
    final q = ref.watch(adminSearchProvider).trim().toLowerCase();
    final roomsAsync = ref.watch(adminRoomsProvider);

    return AsyncBody<List<J>>(
      value: roomsAsync,
      skeleton: const SkeletonList(),
      onRetry: () => ref.invalidate(adminRoomsProvider),
      builder: (all) {
        final list = all.where((r) => q.isEmpty || '${r['name']}'.toLowerCase().contains(q)).toList();

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminRoomsProvider);
            await ref.read(adminRoomsProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Classes & Programs (${list.length})', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                  PillButton(
                    label: '+ Add Class',
                    small: true,
                    onTap: () => _showAddRoom(context, ref),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const EmptyCard(
                  icon: Icons.meeting_room_outlined,
                  title: 'No classes yet',
                  subtitle: 'Create a class to assign students and teachers.',
                )
              else
                ...list.map((r) {
                  final code = '${r['class_code'] ?? ''}';
                  final feeItems = (r['fee_items'] as List?) ?? const [];
                  final totalMinor = (r['total_fee_minor'] ?? r['base_fee_minor'] ?? 0) as num;
                  final ageBand = '${r['age_band'] ?? ''}'.trim();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: g.elevated,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: g.border),
                      boxShadow: g.cardShadow,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text('${r['name']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                                  if (ageBand.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                      decoration: BoxDecoration(gradient: G.pillGradient, borderRadius: BorderRadius.circular(999)),
                                      child: Text(ageBand, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white)),
                                    ),
                                  if (code.isNotEmpty)
                                    GestureDetector(
                                      onTap: () {
                                        Clipboard.setData(ClipboardData(text: code));
                                        toast(context, 'Copied class code $code');
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: g.surface,
                                          borderRadius: BorderRadius.circular(999),
                                          border: Border.all(color: g.border),
                                        ),
                                        child: Text(code, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: g.primary)),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Ratio 1:${r['max_ratio'] ?? 6} · ${feeItems.length} curriculum/activity fee items',
                          style: TextStyle(fontSize: 12, color: g.muted),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Total Fee: ${fmtMoney(totalMinor)}',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: g.text),
                        ),
                      ],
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
