import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../family_data.dart';

class BillingTab extends ConsumerWidget {
  const BillingTab({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.g;
    return AsyncBody<J>(
      value: ref.watch(invoicesProvider),
      onRetry: () => ref.invalidate(invoicesProvider),
      builder: (d) {
        final invoices = asList(d['invoices']);
        final fees = asList(d['fee_distribution']);
        final open = invoices.where((i) => i['status'] != 'PAID' && ((i['balance_minor'] ?? i['total_minor'] ?? 0) as num) > 0).toList();
        num bal(J i) => (i['balance_minor'] ?? i['total_minor'] ?? 0) as num;
        final due = open.fold<num>(0, (a, i) => a + bal(i));
        final paid = invoices.fold<num>(0, (a, i) => a + ((i['paid_minor'] ?? (i['status'] == 'PAID' ? i['total_minor'] : 0) ?? 0) as num));
        final history = [
          for (final inv in invoices)
            for (final p in asList(inv['payments']).where((p) => p['status'] == 'SETTLED'))
              {'p': p, 'inv': inv}
        ]..sort((a, b) => '${(b['p'] as J)['created_at']}'.compareTo('${(a['p'] as J)['created_at']}'));

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(invoicesProvider),
          child: ListView(children: [
            const HeroBanner(title: 'Fees & Payments', compact: true),
            const SizedBox(height: 14),
            GCard(
              padding: const EdgeInsets.all(16),
              child: IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(child: _Amount(label: 'Balance Due', value: fmtMoney(due), sub: 'Due: ${open.isEmpty ? 'All cleared' : '${open.first['due_date']}'}', color: G.warning)),
                  Container(width: 1, margin: const EdgeInsets.symmetric(horizontal: 14), color: g.border),
                  Expanded(child: _Amount(label: 'Total Paid', value: fmtMoney(paid), sub: '${history.length} receipts', color: const Color(0xFF16A34A))),
                ]),
              ),
            ),
            if (fees.isNotEmpty) ...[
              const SizedBox(height: 12),
              GCard(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Fee Distribution', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  for (final f in fees)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: g.hover, borderRadius: BorderRadius.circular(999)),
                          child: Text('${f['category']}', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: g.primary)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text('${f['title']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500))),
                        Text(fmtMoney(((f['amount'] ?? 0) as num) * 100), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, fontFamily: 'monospace')),
                      ]),
                    ),
                ]),
              ),
            ],
            const SizedBox(height: 12),
            GCard(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Open Invoices', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                if (open.isEmpty) Text('No pending invoices 🎉', style: TextStyle(fontSize: 12, color: g.muted)),
                for (final i in open)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(16)),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(asList(i['lines']).firstOrNull?['description'] ?? 'School Fee', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                          Text('Due ${i['due_date']}', style: TextStyle(fontSize: 11, color: g.muted, fontFamily: 'monospace')),
                        ]),
                      ),
                      Text(fmtMoney(bal(i)), style: const TextStyle(fontWeight: FontWeight.w700, fontFamily: 'monospace')),
                    ]),
                  ),
                if (open.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('Online payment in the app is coming soon — please pay via the web portal.', style: TextStyle(fontSize: 11, color: g.muted)),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            GCard(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Payment History', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                if (history.isEmpty) Text('No payments yet.', style: TextStyle(fontSize: 12, color: g.muted)),
                for (final h in history)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(16)),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(asList((h['inv'] as J)['lines']).firstOrNull?['description'] ?? 'School Fee Payment', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                          Text('${(h['p'] as J)['created_at']}'.substring(0, 10), style: TextStyle(fontSize: 11, color: g.muted, fontFamily: 'monospace')),
                        ]),
                      ),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(fmtMoney((h['p'] as J)['amount_minor'] as num), style: const TextStyle(fontWeight: FontWeight.w700, fontFamily: 'monospace')),
                        Container(
                          margin: const EdgeInsets.only(top: 2),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                          decoration: BoxDecoration(color: const Color(0xFF10B981).withValues(alpha: .15), borderRadius: BorderRadius.circular(999)),
                          child: Text('Paid', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: g.dark ? const Color(0xFF6EE7B7) : const Color(0xFF047857))),
                        ),
                      ]),
                    ]),
                  ),
              ]),
            ),
          ]),
        );
      },
    );
  }
}

class _Amount extends StatelessWidget {
  const _Amount({required this.label, required this.value, required this.sub, required this.color});
  final String label, value, sub;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final g = context.g;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: g.muted)),
      const SizedBox(height: 6),
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: color))),
      const SizedBox(height: 4),
      Text(sub, style: TextStyle(fontSize: 11, color: g.muted)),
    ]);
  }
}
