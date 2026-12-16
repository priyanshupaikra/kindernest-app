import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/format.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

class AdminOverviewView extends ConsumerWidget {
  const AdminOverviewView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.g;
    final session = ref.watch(authStateProvider).session;
    final overviewAsync = ref.watch(adminOverviewProvider);

    return AsyncBody<J>(
      value: overviewAsync,
      skeleton: const SkeletonGrid(),
      onRetry: () => ref.invalidate(adminOverviewProvider),
      builder: (data) {
        final kpis = (data['kpis'] as Map?) ?? {};
        final checkedIn = kpis['checked_in_students'] ?? kpis['checked_in'] ?? 0;
        final totalStudents = kpis['total_students'] ?? kpis['students'] ?? 0;
        final roomsCount = kpis['rooms'] ?? kpis['classes'] ?? 0;
        final staffCount = kpis['staff'] ?? kpis['teachers'] ?? 0;
        final openInvoices = kpis['open_invoices'] ?? kpis['invoices_due'] ?? 0;
        final dueMinor = kpis['outstanding_minor'] ?? 0;

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminOverviewProvider);
            await ref.read(adminOverviewProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Hero greeting card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: g.heroGradient,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: g.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session?.orgName.isNotEmpty == true ? session!.orgName : 'School Overview',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${session?.branchName.isNotEmpty == true ? '${session!.branchName} · ' : ''}Live campus snapshot',
                      style: TextStyle(fontSize: 13, color: g.muted),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        PillButton(
                          label: 'Students',
                          icon: Icons.child_care_outlined,
                          small: true,
                          onTap: () => ref.read(adminViewProvider.notifier).state = 'students',
                        ),
                        PillButton(
                          label: 'Teachers',
                          icon: Icons.badge_outlined,
                          small: true,
                          onTap: () => ref.read(adminViewProvider.notifier).state = 'staff',
                        ),
                        PillButton(
                          label: 'Messages',
                          icon: Icons.forum_outlined,
                          small: true,
                          onTap: () => ref.read(adminViewProvider.notifier).state = 'chats',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2-column KPI grid
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.45,
                children: [
                  _StatCard(
                    label: 'Checked In',
                    value: '$checkedIn / $totalStudents',
                    icon: Icons.how_to_reg_outlined,
                    kind: 'green',
                    onTap: () => ref.read(adminViewProvider.notifier).state = 'students',
                  ),
                  _StatCard(
                    label: 'Classes',
                    value: '$roomsCount',
                    icon: Icons.meeting_room_outlined,
                    kind: 'purple',
                    onTap: () => ref.read(adminViewProvider.notifier).state = 'rooms',
                  ),
                  _StatCard(
                    label: 'Teachers',
                    value: '$staffCount',
                    icon: Icons.school_outlined,
                    kind: 'purple',
                    onTap: () => ref.read(adminViewProvider.notifier).state = 'staff',
                  ),
                  _StatCard(
                    label: 'Open Invoices',
                    value: '$openInvoices',
                    sub: dueMinor is num && dueMinor > 0 ? '${fmtMoney(dueMinor)} due' : null,
                    icon: Icons.receipt_long_outlined,
                    kind: 'amber',
                    onTap: () => ref.read(adminViewProvider.notifier).state = 'billing',
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.kind,
    this.sub,
    this.onTap,
  });
  final String label, value, kind;
  final String? sub;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: g.statGradient(kind),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: g.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(label, style: TextStyle(fontSize: 12, color: g.muted, fontWeight: FontWeight.w500)),
                Icon(icon, size: 18, color: g.primary),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                if (sub != null)
                  Text(sub!, style: TextStyle(fontSize: 11, color: g.muted)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
