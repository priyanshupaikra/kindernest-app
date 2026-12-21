import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api.dart';
import '../../../core/format.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/celebration_modal.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

class AdminBillingView extends ConsumerStatefulWidget {
  const AdminBillingView({super.key});

  @override
  ConsumerState<AdminBillingView> createState() => _AdminBillingViewState();
}

class _AdminBillingViewState extends ConsumerState<AdminBillingView> {
  String _tab = 'dues'; // dues | history | generate
  late String _month = () {
    final d = DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}';
  }();
  String _scope = 'ALL'; // ALL | ROOM | STUDENT
  String? _roomId;
  String? _studentId;
  final _customAmtC = TextEditingController();
  final _descC = TextEditingController();
  bool _generating = false;

  @override
  void dispose() {
    _customAmtC.dispose();
    _descC.dispose();
    super.dispose();
  }

  Future<void> _showEditAmountDialog(J inv, String studentLabel) async {
    final totalMinor = (inv['total_minor'] as num?)?.toInt() ?? 0;
    final paidMinor = (inv['paid_minor'] as num?)?.toInt() ?? 0;
    final amtC = TextEditingController(text: '${(totalMinor / 100).round()}');
    final reasonC = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit / Discount Invoice'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(studentLabel, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            if (paidMinor > 0)
              Text('Already paid: ${fmtMoney(paidMinor)}', style: TextStyle(fontSize: 11, color: context.g.muted)),
            const SizedBox(height: 10),
            TextField(
              controller: amtC,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'New Total Amount (₹)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: reasonC,
              decoration: const InputDecoration(labelText: 'Discount / Reason (Optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;
    final newMinor = ((int.tryParse(amtC.text.trim()) ?? 0) * 100).clamp(0, 999999999);
    try {
      await ref.read(apiProvider).patch('/billing/invoices/${inv['id']}', {
        'total_minor': newMinor,
        if (reasonC.text.trim().isNotEmpty) 'discount_reason': reasonC.text.trim(),
      });
      ref.invalidate(adminInvoicesProvider);
      ref.invalidate(adminOverviewProvider);
      if (mounted) toast(context, 'Updated invoice amount.');
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  /// Creates a per-student payment link, then notifies parents / opens WhatsApp / copies it.
  Future<void> _paymentLink(J inv, String mode) async {
    final sid = '${inv['student_id'] ?? ''}';
    if (sid.isEmpty) return;
    try {
      final res = await ref
          .read(apiProvider)
          .post('/billing/students/$sid/payment-link', {'send_notification': mode == 'notify'});
      if (!mounted) return;
      final url = '${res['url']}';
      final text = '${res['share_text']}';
      switch (mode) {
        case 'notify':
          toast(context, (res['outstanding_minor'] ?? 0) > 0
              ? 'Payment link sent to ${res['student_name']}\'s parents.'
              : 'No fees are due for ${res['student_name']}.');
        case 'whatsapp':
          final students = ref.read(adminStudentsProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);
          final st = students.where((x) => '${x['id']}' == sid).firstOrNull;
          final parents = st != null ? asList(st['parents']) : <J>[];
          await showSharePaymentLinkSheet(
            context,
            invoice: inv,
            studentName: '${res['student_name'] ?? inv['student_name'] ?? 'Student'}',
            parents: parents,
            schoolName: ref.read(authStateProvider).session?.orgName ?? 'Play School',
            customMessage: text,
          );
        default:
          await Clipboard.setData(ClipboardData(text: url));
          if (mounted) toast(context, 'Payment link copied.');
      }
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _showCollectDialog(J inv, String studentLabel) async {
    final sid = '${inv['student_id'] ?? ''}';
    final students = ref.read(adminStudentsProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);
    final st = students.where((x) => '${x['id']}' == sid).firstOrNull;
    final parents = st != null ? asList(st['parents']) : <J>[];
    final ok = await showCollectFeeSheet(
      context,
      api: ref.read(apiProvider),
      invoice: inv,
      studentNameOverride: studentLabel,
      parents: parents,
      schoolName: ref.read(authStateProvider).session?.orgName ?? 'Play School',
    );
    if (ok) {
      ref.invalidate(adminInvoicesProvider);
      ref.invalidate(adminOverviewProvider);
    }
  }

  Future<void> _generateInvoices() async {
    setState(() => _generating = true);
    try {
      final body = <String, dynamic>{
        'month': _month,
        'due_date': '$_month-10',
        if (_scope == 'ROOM' && _roomId != null) 'room_id': _roomId,
        if (_scope == 'STUDENT' && _studentId != null) ...{
          'student_id': _studentId,
          if (_customAmtC.text.trim().isNotEmpty)
            'custom_amount_minor': (int.tryParse(_customAmtC.text.trim()) ?? 0) * 100,
          if (_descC.text.trim().isNotEmpty) 'description': _descC.text.trim(),
        },
      };
      final res = await ref.read(apiProvider).post('/billing/invoices/generate-monthly', body);
      ref.invalidate(adminInvoicesProvider);
      ref.invalidate(adminOverviewProvider);
      if (mounted) {
        setState(() => _tab = 'dues');
        toast(context, 'Generated ${res['generated_count'] ?? 0} invoice(s).');
      }
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final q = ref.watch(adminSearchProvider).trim().toLowerCase();
    final invAsync = ref.watch(adminInvoicesProvider);
    final students = ref.watch(adminStudentsProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);
    final rooms = ref.watch(adminRoomsProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);

    String studentNameFor(J inv) {
      final sid = '${inv['student_id'] ?? ''}';
      final match = students.where((s) => '${s['id']}' == sid).firstOrNull;
      if (match != null) return '${match['first_name']} ${match['last_name']}'.trim();
      return '${inv['student_name'] ?? 'Student'}';
    }

    return AsyncBody<List<J>>(
      value: invAsync,
      skeleton: const SkeletonList(),
      onRetry: () => ref.invalidate(adminInvoicesProvider),
      builder: (all) {
        final dues = all.where((inv) => '${inv['status'] ?? ''}'.toUpperCase() != 'PAID').toList();
        String paidDateOf(J inv) {
          final payments = asList(inv['payments']);
          final pDate = payments.isNotEmpty ? (payments.first['created_at'] ?? payments.first['paid_at']) : null;
          return '${inv['paid_at'] ?? pDate ?? inv['updated_at'] ?? inv['due_date'] ?? ''}';
        }
        String payModeLabel(J inv) {
          final payments = asList(inv['payments']);
          final raw = '${inv['payment_method'] ?? inv['method'] ?? (payments.isNotEmpty ? (payments.first['method'] ?? payments.first['provider'] ?? '') : '')}'.toUpperCase();
          if (raw.isEmpty || raw == 'CASH') return raw == 'CASH' ? 'Cash' : 'Paid';
          return 'Online ($raw)';
        }
        final history = all.where((inv) => '${inv['status'] ?? ''}'.toUpperCase() == 'PAID').toList()
          ..sort((a, b) => paidDateOf(b).compareTo(paidDateOf(a)));
        final totalDueMinor = dues.fold<int>(
          0,
          (sum, inv) => sum + ((inv['balance_minor'] as num?)?.toInt() ?? (inv['total_minor'] as num?)?.toInt() ?? 0),
        );

        final activeList = (_tab == 'dues' ? dues : history).where((inv) {
          if (q.isEmpty) return true;
          return studentNameFor(inv).toLowerCase().contains(q) ||
              '${inv['status'] ?? ''}'.toLowerCase().contains(q);
        }).toList();

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminInvoicesProvider);
            await ref.read(adminInvoicesProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Fee Collect', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: G.warning.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Dues: ${fmtMoney(totalDueMinor)}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: G.warning),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text('Dues (${dues.length})'),
                    selected: _tab == 'dues',
                    onSelected: (_) => setState(() => _tab = 'dues'),
                  ),
                  ChoiceChip(
                    label: Text('History (${history.length})'),
                    selected: _tab == 'history',
                    onSelected: (_) => setState(() => _tab = 'history'),
                  ),
                  ChoiceChip(
                    label: const Text('Generate'),
                    selected: _tab == 'generate',
                    onSelected: (_) => setState(() => _tab = 'generate'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_tab == 'generate')
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: g.surfaceAlt,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: g.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Generate Monthly / Custom Invoices', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: _scope,
                        items: const [
                          DropdownMenuItem(value: 'ALL', child: Text('All Active Students')),
                          DropdownMenuItem(value: 'ROOM', child: Text('Specific Class')),
                          DropdownMenuItem(value: 'STUDENT', child: Text('Particular Student')),
                        ],
                        onChanged: (v) => setState(() => _scope = v ?? 'ALL'),
                        decoration: const InputDecoration(labelText: 'Generate For'),
                      ),
                      if (_scope == 'ROOM' && rooms.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: _roomId ?? '${rooms.first['id']}',
                          items: rooms
                              .map((r) => DropdownMenuItem(value: '${r['id']}', child: Text('${r['name']}')))
                              .toList(),
                          onChanged: (v) => setState(() => _roomId = v),
                          decoration: const InputDecoration(labelText: 'Class'),
                        ),
                      ],
                      if (_scope == 'STUDENT' && students.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: _studentId ?? '${students.first['id']}',
                          items: students
                              .map((s) => DropdownMenuItem(value: '${s['id']}', child: Text('${s['first_name']} ${s['last_name']}')))
                              .toList(),
                          onChanged: (v) => setState(() => _studentId = v),
                          decoration: const InputDecoration(labelText: 'Student'),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _customAmtC,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Custom Fee ₹ (Optional)'),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _descC,
                          decoration: const InputDecoration(labelText: 'Description (Optional)'),
                        ),
                      ],
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: PillButton(
                          label: _generating ? 'Generating...' : 'Generate for $_month',
                          icon: Icons.receipt_long_outlined,
                          onTap: _generating ? () {} : _generateInvoices,
                        ),
                      ),
                    ],
                  ),
                )
              else if (activeList.isEmpty)
                EmptyCard(
                  icon: Icons.receipt_long_outlined,
                  title: _tab == 'dues' ? 'No pending dues' : 'No payment history',
                  subtitle: _tab == 'dues' ? 'Generate monthly invoices or check History.' : 'Collected payments will appear here.',
                )
              else
                ...activeList.map((inv) {
                  final status = '${inv['status'] ?? 'OPEN'}'.toUpperCase();
                  final isPaid = status == 'PAID';
                  final student = studentNameFor(inv);
                  final dueMinor = (inv['balance_minor'] as num?)?.toInt() ?? (inv['total_minor'] as num?)?.toInt() ?? 0;
                  final totalMinor = (inv['total_minor'] as num?)?.toInt() ?? 0;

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
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(student, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                  Text(
                                    isPaid
                                        ? 'Paid ${fmtDate(paidDateOf(inv))} · ${payModeLabel(inv)}'
                                        : 'Due ${fmtDate(inv['due_date'])}',
                                    style: TextStyle(fontSize: 11.5, color: g.muted),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              fmtMoney(isPaid ? totalMinor : dueMinor),
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                            if (isPaid)
                              IconButton(
                                icon: Icon(Icons.share_outlined, size: 18, color: g.primary),
                                tooltip: 'Share receipt with parents',
                                onPressed: () {
                                  final sid = '${inv['student_id'] ?? ''}';
                                  final st = students.where((x) => '${x['id']}' == sid).firstOrNull;
                                  showSharePaymentLinkSheet(
                                    context,
                                    invoice: inv,
                                    studentName: student,
                                    parents: st != null ? asList(st['parents']) : <J>[],
                                    schoolName: ref.read(authStateProvider).session?.orgName ?? 'Play School',
                                    isReceipt: true,
                                    paidMinor: totalMinor,
                                  );
                                },
                              ),
                          ],
                        ),
                        if (!isPaid) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _showEditAmountDialog(inv, student),
                                icon: const Icon(Icons.edit_outlined, size: 14),
                                label: const Text('Edit / Discount', style: TextStyle(fontSize: 11)),
                                style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
                              ),
                              const SizedBox(width: 8),
                              PopupMenuButton<String>(
                                tooltip: 'Payment link',
                                onSelected: (m) => _paymentLink(inv, m),
                                itemBuilder: (_) => const [
                                  PopupMenuItem(value: 'notify', child: Text('Send link to parents')),
                                  PopupMenuItem(value: 'whatsapp', child: Text('Share on WhatsApp')),
                                  PopupMenuItem(value: 'copy', child: Text('Copy link')),
                                ],
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: g.border),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                                    Icon(Icons.link, size: 14, color: g.primary),
                                    const SizedBox(width: 4),
                                    const Text('Pay link', style: TextStyle(fontSize: 11)),
                                  ]),
                                ),
                              ),
                              const SizedBox(width: 8),
                              PillButton(
                                label: 'Collect',
                                small: true,
                                onTap: () => _showCollectDialog(inv, student),
                              ),
                            ],
                          ),
                        ],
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
