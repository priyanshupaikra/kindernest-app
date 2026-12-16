import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

class AdminStaffView extends ConsumerWidget {
  const AdminStaffView({super.key});

  Future<void> _showAddTeacher(BuildContext context, WidgetRef ref) async {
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
      });
      ref.invalidate(adminStaffProvider);
      ref.invalidate(adminOverviewProvider);
      if (context.mounted) toast(context, 'Teacher added.');
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _generateCredentials(BuildContext context, WidgetRef ref, J st) async {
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.g;
    final q = ref.watch(adminSearchProvider).trim().toLowerCase();
    final staffAsync = ref.watch(adminStaffProvider);

    return AsyncBody<List<J>>(
      value: staffAsync,
      skeleton: const SkeletonList(),
      onRetry: () => ref.invalidate(adminStaffProvider),
      builder: (all) {
        final list = all.where((st) {
          if (q.isEmpty) return true;
          return '${st['full_name']}'.toLowerCase().contains(q) ||
              '${st['email'] ?? ''}'.toLowerCase().contains(q);
        }).toList();

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminStaffProvider);
            await ref.read(adminStaffProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Teachers (${list.length})', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                  PillButton(
                    label: '+ Add Teacher',
                    small: true,
                    onTap: () => _showAddTeacher(context, ref),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const EmptyCard(
                  icon: Icons.badge_outlined,
                  title: 'No teachers yet',
                  subtitle: 'Add a teacher to assign classes and generate login credentials.',
                )
              else
                ...list.map((st) {
                  final rooms = asList(st['assigned_rooms']).map((r) => '${r['name']}').join(', ');
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: g.surfaceAlt,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: g.border),
                    ),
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
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(gradient: G.pillGradient, borderRadius: BorderRadius.circular(999)),
                                    child: Text(
                                      '${st['role'] ?? 'TEACHER'}'.replaceAll('_', ' '),
                                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.white),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${st['email'] ?? 'No email'} · ${rooms.isEmpty ? 'All Classes' : rooms}',
                          style: TextStyle(fontSize: 12, color: g.muted),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => _generateCredentials(context, ref, st),
                          icon: const Icon(Icons.key_outlined, size: 15),
                          label: const Text('Generate Password', style: TextStyle(fontSize: 12)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: g.text,
                            side: BorderSide(color: g.border),
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          ),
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
