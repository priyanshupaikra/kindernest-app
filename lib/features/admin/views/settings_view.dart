import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';
import 'gateway_view.dart';

/// Academy settings (parity with the web Settings tab) plus Expenses and Paperwork lists,
/// which the backend stores inside the same `/admin/settings` document.
class AdminSettingsView extends ConsumerStatefulWidget {
  const AdminSettingsView({super.key, this.section = 'academy'});
  final String section; // academy | expenses | paperwork
  @override
  ConsumerState<AdminSettingsView> createState() => _AdminSettingsViewState();
}

class _AdminSettingsViewState extends ConsumerState<AdminSettingsView> {
  static const _fields = [
    ('school_name', 'School name'),
    ('branch_name', 'Branch name'),
    ('tagline', 'Tagline'),
    ('owner_name', 'Owner / principal'),
    ('email', 'Email'),
    ('phone', 'Phone'),
    ('website', 'Website'),
    ('address', 'Address'),
    ('academic_year', 'Academic year'),
  ];
  final _ctrls = {for (final f in _fields) f.$1: TextEditingController()};
  bool _seeded = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _patch(Map<String, dynamic> body, String okMsg) async {
    setState(() => _saving = true);
    try {
      await ref.read(apiProvider).patch('/admin/settings', body);
      ref.invalidate(adminSettingsProvider);
      if (mounted) toast(context, okMsg);
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _id() => '${DateTime.now().millisecondsSinceEpoch}${Random().nextInt(999)}';

  Future<Map<String, String>?> _ask(String title, List<(String, String, bool)> fields) async {
    final cs = {for (final f in fields) f.$1: TextEditingController()};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final f in fields)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TextField(controller: cs[f.$1], keyboardType: f.$3 ? TextInputType.number : TextInputType.text, decoration: InputDecoration(hintText: f.$2)),
            ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
        ],
      ),
    );
    if (ok != true) return null;
    return {for (final e in cs.entries) e.key: e.value.text.trim()};
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    return AsyncBody<J>(
      value: ref.watch(adminSettingsProvider),
      skeleton: const SkeletonList(),
      onRetry: () => ref.invalidate(adminSettingsProvider),
      builder: (d) {
        final s = Map<String, dynamic>.from(d['settings'] ?? {});
        if (!_seeded) {
          _seeded = true;
          for (final f in _fields) {
            final v = f.$1 == 'school_name' ? d['school_name'] : f.$1 == 'branch_name' ? d['branch_name'] : s[f.$1];
            _ctrls[f.$1]!.text = '${v ?? ''}';
          }
        }

        if (widget.section == 'expenses') {
          final items = asList(s['expenses']);
          final total = items.fold<num>(0, (a, e) => a + ((e['amount'] ?? 0) as num));
          return ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              const Expanded(child: Text('Expenses', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
              PillButton(
                label: 'Add',
                small: true,
                icon: Icons.add,
                onTap: _saving
                    ? null
                    : () async {
                        final r = await _ask('Add expense', [('title', 'Title', false), ('category', 'Category', false), ('amount', 'Amount (₹)', true)]);
                        if (r == null || r['title']!.isEmpty) return;
                        final now = DateTime.now();
                        await _patch({
                          'expenses': [
                            ...items,
                            {
                              'id': _id(),
                              'title': r['title'],
                              'category': r['category']!.isEmpty ? 'General' : r['category'],
                              'amount': num.tryParse(r['amount']!) ?? 0,
                              'date': '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
                            }
                          ]
                        }, 'Expense added.');
                      },
              ),
            ]),
            const SizedBox(height: 4),
            Text('Total: ₹${total.toStringAsFixed(0)}', style: TextStyle(fontSize: 12, color: g.muted)),
            const SizedBox(height: 12),
            if (items.isEmpty) const EmptyCard(icon: Icons.account_balance_wallet_outlined, title: 'No expenses recorded'),
            for (final e in items)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                tileColor: g.surfaceAlt,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                title: Text('${e['title']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: Text('${e['category']} · ${e['date']}', style: TextStyle(fontSize: 11, color: g.muted)),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('₹${e['amount']}', style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700)),
                  IconButton(icon: const Icon(Icons.delete_outline, size: 20), onPressed: _saving ? null : () => _patch({'expenses': items.where((x) => x['id'] != e['id']).toList()}, 'Expense removed.')),
                ]),
              ),
          ]);
        }

        if (widget.section == 'paperwork') {
          final items = asList(s['paperwork']);
          return ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              const Expanded(child: Text('Paperwork', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
              PillButton(
                label: 'Add',
                small: true,
                icon: Icons.add,
                onTap: _saving
                    ? null
                    : () async {
                        final r = await _ask('Add paperwork', [('title', 'Form / document', false), ('pct', 'Completion % (0-100)', true)]);
                        if (r == null || r['title']!.isEmpty) return;
                        await _patch({
                          'paperwork': [
                            ...items,
                            {'id': _id(), 'title': r['title'], 'completion_pct': (int.tryParse(r['pct']!) ?? 0).clamp(0, 100)}
                          ]
                        }, 'Paperwork added.');
                      },
              ),
            ]),
            const SizedBox(height: 12),
            if (items.isEmpty) const EmptyCard(icon: Icons.folder_open_outlined, title: 'No paperwork tracked'),
            for (final p in items)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: g.surfaceAlt, borderRadius: BorderRadius.circular(16)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('${p['title']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
                    Text('${p['completion_pct']}%', style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700)),
                    IconButton(icon: const Icon(Icons.delete_outline, size: 20), onPressed: _saving ? null : () => _patch({'paperwork': items.where((x) => x['id'] != p['id']).toList()}, 'Paperwork removed.')),
                  ]),
                  LinearProgressIndicator(value: ((p['completion_pct'] ?? 0) as num) / 100, minHeight: 6, borderRadius: BorderRadius.circular(99)),
                ]),
              ),
          ]);
        }

        return ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Play School & Academy Settings', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 14),
          for (final f in _fields)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TextField(
                controller: _ctrls[f.$1],
                maxLines: f.$1 == 'address' ? 2 : 1,
                decoration: InputDecoration(labelText: f.$2, isDense: true),
              ),
            ),
          const SizedBox(height: 6),
          PillButton(
            label: _saving ? 'Saving...' : 'Save Settings',
            expand: true,
            onTap: _saving ? null : () => _patch({for (final f in _fields) f.$1: _ctrls[f.$1]!.text.trim()}, 'Settings saved.'),
          ),
          const SizedBox(height: 20),
          // Same place as the web: payment gateway setup lives under Settings.
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            tileColor: g.surfaceAlt,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: g.border)),
            leading: Icon(Icons.account_balance_outlined, color: g.primary),
            title: const Text('Payment gateway', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            subtitle: Text('Add your Razorpay / Cashfree keys to receive fees', style: TextStyle(fontSize: 12, color: g.muted)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('Payment gateway')),
                body: const AdminGatewayView(),
              ),
            )),
          ),
        ]);
      },
    );
  }
}
