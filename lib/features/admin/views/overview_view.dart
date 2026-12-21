import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

class AdminOverviewView extends ConsumerWidget {
  const AdminOverviewView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.g;
    final overviewAsync = ref.watch(adminOverviewProvider);

    return AsyncBody<J>(
      value: overviewAsync,
      skeleton: const SkeletonOverview(),
      onRetry: () => ref.invalidate(adminOverviewProvider),
      builder: (data) {
        final kpis = (data['kpis'] as Map?) ?? {};
        final roomsCount = kpis['rooms'] ?? kpis['classes'] ?? 0;
        final staffCount = kpis['staff'] ?? kpis['teachers'] ?? 0;
        final openInvoices = kpis['open_invoices'] ?? kpis['invoices_due'] ?? 0;
        final dueMinor = (kpis['outstanding_minor'] ?? 0) as num;
        final paidMinor = (kpis['paid_minor'] ?? 0) as num;
        final totalFeeMinor = paidMinor + dueMinor;
        final feePct = totalFeeMinor > 0 ? (paidMinor / totalFeeMinor).clamp(0.0, 1.0) : 0.0;
        final upcomingEvents = asList(data['upcoming_events']);
        final roomsPreview = asList(data['rooms_preview']);

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminOverviewProvider);
            await ref.read(adminOverviewProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Classes & Teachers in one row
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 104,
                      child: _StatCard(
                        label: 'Classes',
                        value: '$roomsCount',
                        sub: 'Active rooms',
                        icon: Icons.meeting_room_outlined,
                        kind: 'purple',
                        onTap: () => ref.read(adminViewProvider.notifier).state = 'rooms',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 104,
                      child: _StatCard(
                        label: 'Teachers',
                        value: '$staffCount',
                        sub: 'Staff members',
                        icon: Icons.school_outlined,
                        kind: 'green',
                        onTap: () => ref.read(adminViewProvider.notifier).state = 'staff',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 104,
                child: _StatCard(
                  label: 'Pending Dues',
                  value: fmtMoney(dueMinor),
                  sub: '$openInvoices due',
                  icon: Icons.receipt_long_outlined,
                  kind: 'amber',
                  onTap: () => ref.read(adminViewProvider.notifier).state = 'billing',
                ),
              ),
              const SizedBox(height: 16),

              // Fee Collection summary card
              InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => ref.read(adminViewProvider.notifier).state = 'billing',
                child: GCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Fee Collection', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                          Text(
                            '${(feePct * 100).round()}% collected',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: g.primary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: feePct,
                          minHeight: 8,
                          backgroundColor: g.surface,
                          valueColor: AlwaysStoppedAnimation<Color>(g.primary),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Collected: ${fmtMoney(paidMinor)}', style: TextStyle(fontSize: 12, color: g.muted)),
                          Text('Pending: ${fmtMoney(dueMinor)}', style: TextStyle(fontSize: 12, color: g.muted)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Upcoming Events card
              GCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Upcoming Events', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                        Icon(Icons.event_outlined, size: 18, color: g.muted),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (upcomingEvents.isEmpty)
                      Text('No upcoming events scheduled.', style: TextStyle(fontSize: 13, color: g.muted))
                    else
                      ...upcomingEvents.map((ev) {
                        final title = '${ev['title'] ?? 'Event'}';
                        final dateStr = fmtDate('${ev['date'] ?? ev['start_date'] ?? ''}');
                        final desc = '${ev['description'] ?? ev['category'] ?? ''}'.trim();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: g.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  dateStr.isNotEmpty ? dateStr : 'Soon',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: g.primary),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                                    if (desc.isNotEmpty)
                                      Text(desc, style: TextStyle(fontSize: 12, color: g.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Classes Snapshot card
              InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => ref.read(adminViewProvider.notifier).state = 'rooms',
                child: GCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Classes Snapshot', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                          Text('View all', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: g.primary)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (roomsPreview.isEmpty)
                        Text('No classes created yet.', style: TextStyle(fontSize: 13, color: g.muted))
                      else
                        ...roomsPreview.map((room) {
                          final name = '${room['name'] ?? 'Class'}';
                          final count = room['student_count'] ?? room['_count']?['students'] ?? 0;
                          final cap = room['capacity'];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis),
                                ),
                                Text(
                                  cap != null ? '$count / $cap students' : '$count students',
                                  style: TextStyle(fontSize: 12, color: g.muted),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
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
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value, maxLines: 1, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                ),
                if (sub != null)
                  Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: g.muted)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
