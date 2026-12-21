import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api.dart';
import '../../../core/cashfree_checkout.dart';
import '../../../core/format.dart';
import '../../../core/payu_checkout.dart';
import '../../../core/providers.dart';
import '../../../widgets/celebration_modal.dart';
import '../../../widgets/common.dart';
import '../family_data.dart';
import '../family_style.dart';
import '../receipt_pdf.dart';

/// Invoice id currently being paid (disables the other Pay buttons).
final _payingInvoiceProvider = StateProvider<String?>((_) => null);

/// Asks how much to pay (partial payments allowed, min ₹1, max the balance).
Future<int?> _askAmount(BuildContext context, num balanceMinor) {
  final c = TextEditingController(text: (balanceMinor / 100).toStringAsFixed(2));
  String? err;
  return showDialog<int>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: const Text('Pay fee'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Balance due: ${fmtMoney(balanceMinor)}'),
          const SizedBox(height: 10),
          TextField(
            controller: c,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'Amount (₹)', errorText: err),
          ),
          const SizedBox(height: 4),
          const Text('You can pay part of the balance now and the rest later.', style: TextStyle(fontSize: 12)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(c.text.trim());
              final minor = v == null ? 0 : (v * 100).round();
              if (minor < 100 || minor > balanceMinor.round()) {
                set(() => err = 'Enter between ₹1 and ${fmtMoney(balanceMinor)}');
                return;
              }
              Navigator.pop(ctx, minor);
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    ),
  );
}

/// Pays an invoice in-app: create order -> gateway checkout -> server-side verify.
/// Mirrors the web portal flow, so the invoice flips to PAID for both parents.
Future<void> _payInvoice(BuildContext context, WidgetRef ref, J inv, num balanceMinor) async {
  final api = ref.read(apiProvider);
  final id = '${inv['id']}';
  final chosen = await _askAmount(context, balanceMinor);
  if (chosen == null || !context.mounted) return;
  balanceMinor = chosen;
  final label = asList(inv['lines']).firstOrNull?['description'] ?? 'School Fee';
  ref.read(_payingInvoiceProvider.notifier).state = id;
  try {
    final gw = await api.get('/family/billing/gateway');
    final order = Map<String, dynamic>.from(
      await api.post('/family/billing/invoices/$id/payment/order', {
        'amount_minor': balanceMinor.round(),
        if (gw['gateway'] == 'payu') 'return_url': payuReturnUrl,
      }),
    );
    if (!context.mounted) return;

    if (order['gateway'] == 'payu') {
      final err = await openPayuCheckout(
        context,
        actionUrl: '${order['action_url']}',
        fields: Map<String, dynamic>.from(order['fields'] as Map),
      );
      if (err != null) throw ApiError('PAYMENT', err);
      // PayU is asked directly; this fails with "not completed" if the parent didn't pay.
      await api.post('/family/billing/invoices/$id/payment/verify', {
        'gateway': 'payu',
        'txnid': order['txnid'],
      });
    } else if (order['gateway'] == 'cashfree') {
      final err = await openCashfreeCheckout(
        context,
        paymentSessionId: '${order['payment_session_id']}',
        mode: '${order['mode'] ?? 'sandbox'}',
      );
      if (err != null) throw ApiError('PAYMENT', err);
      await api.post('/family/billing/invoices/$id/payment/verify', {
        'gateway': 'cashfree',
        'order_id': order['order_id'],
        'amount_minor': order['amount_minor'],
      });
    } else {
      final r = await openRazorpayCheckout(
        context,
        keyId: '${order['key_id']}',
        orderId: '${order['order_id']}',
        amountMinor: (order['amount_minor'] as num).round(),
        currency: '${order['currency'] ?? 'INR'}',
        name: 'Kindernest',
        description: '$label',
      );
      if (r.error != null) throw ApiError('PAYMENT', r.error!);
      await api.post('/family/billing/invoices/$id/payment/verify', {
        'gateway': 'razorpay',
        'razorpay_order_id': r.data!['razorpay_order_id'],
        'razorpay_payment_id': r.data!['razorpay_payment_id'],
        'razorpay_signature': r.data!['razorpay_signature'],
        'amount_minor': order['amount_minor'],
      });
    }
    ref.invalidate(invoicesProvider);
    if (context.mounted) {
      showCelebrationModal(
        context,
        title: 'Fee payment\nconfirmed!',
        subText: '$label',
        highlightText: '${fmtMoney(order['amount_minor'] as num)} Paid',
        buttonLabel: 'Done',
      );
    }
  } catch (e) {
    if (context.mounted) toast(context, e is ApiError ? e.message : 'Payment failed. Please try again.', error: true);
  } finally {
    ref.read(_payingInvoiceProvider.notifier).state = null;
  }
}

class BillingTab extends ConsumerWidget {
  const BillingTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paying = ref.watch(_payingInvoiceProvider);
    final session = ref.watch(authStateProvider).session;
    final kids = ref.watch(childrenProvider).maybeWhen(data: (l) => l, orElse: () => <J>[]);
    final child = kids.isEmpty ? null : kids.first;
    return AsyncBody<J>(
      value: ref.watch(invoicesProvider),
      onRetry: () => ref.invalidate(invoicesProvider),
      builder: (d) {
        final invoices = asList(d['invoices']);
        num bal(J i) => (i['balance_minor'] ?? i['total_minor'] ?? 0) as num;
        final open = invoices.where((i) => i['status'] != 'PAID' && bal(i) > 0).toList();
        final due = open.fold<num>(0, (a, i) => a + bal(i));
        final className = '${d['room_name'] ?? child?['room'] ?? 'Class'}';
        final studentName = child == null ? '' : '${child['first_name']} ${child['last_name'] ?? ''}'.trim();
        final history = [
          for (final inv in invoices)
            for (final p in asList(inv['payments']).where((p) => p['status'] == 'SETTLED')) {'p': p, 'inv': inv}
        ]..sort((a, b) => '${(b['p'] as J)['created_at']}'.compareTo('${(a['p'] as J)['created_at']}'));

        String dueOf(J i) {
          final dt = DateTime.tryParse('${i['due_date']}');
          return dt == null ? '${i['due_date']}' : fmtDate(dt.toIso8601String());
        }

        void payPick() {
          if (open.length == 1) {
            _payInvoice(context, ref, open.first, bal(open.first));
            return;
          }
          showModalBottomSheet(
            context: context,
            backgroundColor: K.bg,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
            builder: (ctx) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Which fee?', style: K.h2()),
                const SizedBox(height: 12),
                for (final i in open)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: KCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () {
                        Navigator.pop(ctx);
                        _payInvoice(context, ref, i, bal(i));
                      },
                      child: Row(children: [
                        Expanded(child: Text('$className · Due ${dueOf(i)}', style: K.strong(14))),
                        Text(fmtMoney(bal(i)), style: K.strong(15)),
                      ]),
                    ),
                  ),
              ]),
            ),
          );
        }

        ReceiptData receipt(J p) => ReceiptData(
              school: session?.orgName.isNotEmpty == true ? session!.orgName : (session?.branchName ?? 'Play School'),
              className: className,
              student: studentName.isEmpty ? '-' : studentName,
              parent: session?.fullName ?? '',
              amountMinor: p['amount_minor'] as num,
              paidAt: DateTime.tryParse('${p['created_at']}')?.toLocal() ?? DateTime.now(),
              mode: '${p['mode'] ?? 'ONLINE'}',
              method: '${p['method'] ?? 'ONLINE'}',
              receiptNo: 'R-${'${p['id']}'.replaceAll('-', '').substring(0, 8).toUpperCase()}',
            );

        return RefreshIndicator(
          color: K.purple,
          onRefresh: () async => ref.invalidate(invoicesProvider),
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 28), children: [
            Text('Fees', style: K.h1()),
            const SizedBox(height: 16),
            KCard(
              color: K.yellow,
              padding: const EdgeInsets.all(22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(className, style: K.strong(15)),
                const SizedBox(height: 2),
                Text(open.isEmpty ? 'All cleared' : 'Balance due · by ${dueOf(open.first)}', style: K.body(const Color(0xFF4A3B00))),
                const SizedBox(height: 6),
                Text(fmtMoney(due), style: K.h1().copyWith(fontSize: 38)),
                const SizedBox(height: 16),
                KButton(paying != null ? 'Processing…' : (open.isEmpty ? 'Nothing to pay' : 'Pay now'), onTap: open.isEmpty || paying != null ? null : payPick),
              ]),
            ),
            const SizedBox(height: 22),
            Text('Payments', style: K.h2()),
            const SizedBox(height: 12),
            if (history.isEmpty)
              const KCard(dashed: true, child: Center(child: Text('No payments yet. Receipts will appear here.', textAlign: TextAlign.center, style: TextStyle(fontFamily: K.font, fontSize: 13, color: K.muted))))
            else
              for (final h in history)
                Builder(builder: (_) {
                  final p = h['p'] as J;
                  final offline = p['mode'] == 'OFFLINE';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: KCard(
                      padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(className, style: K.strong(15)),
                            const SizedBox(height: 2),
                            Text(fmtMoney(p['amount_minor'] as num), style: K.strong(18)),
                            const SizedBox(height: 8),
                            Row(children: [
                              const KTag('Paid', bg: Color(0xFFD7F4EA), fg: Color(0xFF065F46)),
                              const SizedBox(width: 6),
                              KTag(offline ? 'Offline' : 'Online', bg: offline ? const Color(0xFFFFE0D9) : K.lilac, fg: offline ? const Color(0xFF9A2F14) : K.purple),
                            ]),
                          ]),
                        ),
                        IconButton(
                          tooltip: 'Receipt',
                          icon: const Icon(Icons.download_rounded, color: K.purple, size: 26),
                          onPressed: () => showReceiptPreview(context, receipt(p)),
                        ),
                      ]),
                    ),
                  );
                }),
          ]),
        );
      },
    );
  }
}
