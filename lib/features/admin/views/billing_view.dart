import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

class AdminBillingView extends ConsumerWidget {
  const AdminBillingView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.g;
    final q = ref.watch(adminSearchProvider).trim().toLowerCase();
    final invAsync = ref.watch(adminInvoicesProvider);

    return AsyncBody<List<J>>(
      value: invAsync,
      skeleton: const SkeletonList(),
      onRetry: () => ref.invalidate(adminInvoicesProvider),
      builder: (all) {
        final list = all.where((inv) {
          if (q.isEmpty) return true;
          final student = '${(inv['student'] as Map?)?['first_name'] ?? ''} ${(inv['student'] as Map?)?['last_name'] ?? ''} ${inv['student_name'] ?? ''}'.toLowerCase();
          final status = '${inv['status'] ?? ''}'.toLowerCase();
          return student.contains(q) || status.contains(q);
        }).toList();

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminInvoicesProvider);
            await ref.read(adminInvoicesProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Fees & Invoices (${list.length})', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const EmptyCard(
                  icon: Icons.receipt_long_outlined,
                  title: 'No invoices yet',
                  subtitle: 'Invoices and fee records will appear here.',
                )
              else
                ...list.map((inv) {
                  final status = '${inv['status'] ?? 'OPEN'}'.toUpperCase();
                  final isPaid = status == 'PAID';
                  final isOverdue = status == 'OVERDUE';
                  final badgeColor = isPaid
                      ? G.success
                      : isOverdue
                          ? G.allergy
                          : G.warning;
                  final student = inv['student_name'] ??
                      '${(inv['student'] as Map?)?['first_name'] ?? ''} ${(inv['student'] as Map?)?['last_name'] ?? ''}'.trim();
                  final total = inv['total_minor'] as num? ?? inv['amount_minor'] as num? ?? 0;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: g.surfaceAlt,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: g.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(color: g.surface, shape: BoxShape.circle),
                          child: Icon(Icons.receipt_long_outlined, color: g.primary, size: 19),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$student'.isEmpty ? 'Invoice' : '$student',
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Due ${fmtDate(inv['due_date'])}',
                                style: TextStyle(fontSize: 12, color: g.muted),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(fmtMoney(total), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: .14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                status,
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: badgeColor),
                              ),
                            ),
                          ],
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
