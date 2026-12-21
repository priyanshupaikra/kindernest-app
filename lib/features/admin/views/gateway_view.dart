import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

/// Admin: the school's own Cashfree / Razorpay keys, so parent fees go to the school's account.
class AdminGatewayView extends ConsumerStatefulWidget {
  const AdminGatewayView({super.key});
  @override
  ConsumerState<AdminGatewayView> createState() => _AdminGatewayViewState();
}

class _AdminGatewayViewState extends ConsumerState<AdminGatewayView> {
  final _cfApp = TextEditingController();
  final _cfSecret = TextEditingController();
  final _rzKey = TextEditingController();
  final _rzSecret = TextEditingController();
  final _puKey = TextEditingController();
  final _puSalt = TextEditingController();
  String _cfEnv = 'sandbox';
  String _puEnv = 'test';
  bool _seeded = false;
  String? _busy;

  @override
  void dispose() {
    for (final c in [_cfApp, _cfSecret, _rzKey, _rzSecret, _puKey, _puSalt]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run(String label, Future<void> Function() fn) async {
    setState(() => _busy = label);
    try {
      await fn();
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _save(String provider) => _run('save-$provider', () async {
        final body = provider == 'cashfree'
            ? {
                'cashfree': {
                  'app_id': _cfApp.text.trim(),
                  'env': _cfEnv,
                  if (_cfSecret.text.trim().isNotEmpty) 'secret_key': _cfSecret.text.trim(),
                }
              }
            : provider == 'razorpay'
                ? {
                    'razorpay': {
                      'key_id': _rzKey.text.trim(),
                      if (_rzSecret.text.trim().isNotEmpty) 'key_secret': _rzSecret.text.trim(),
                    }
                  }
                : {
                    'payu': {
                      'merchant_key': _puKey.text.trim(),
                      'env': _puEnv,
                      if (_puSalt.text.trim().isNotEmpty) 'salt': _puSalt.text.trim(),
                    }
                  };
        await ref.read(apiProvider).put('/billing/gateway-settings', body);
        _cfSecret.clear();
        _rzSecret.clear();
        _puSalt.clear();
        ref.invalidate(adminGatewaySettingsProvider);
        if (mounted) toast(context, 'Saved.');
      });

  Future<void> _test(String provider) => _run('test-$provider', () async {
        final r = await ref.read(apiProvider).post('/billing/gateway-settings/$provider/test', {});
        if (mounted) toast(context, '${r['message']}', error: r['ok'] != true);
      });

  Future<void> _makeActive(String provider) => _run('active-$provider', () async {
        await ref.read(apiProvider).put('/billing/gateway-settings', {'active': provider});
        ref.invalidate(adminGatewaySettingsProvider);
        if (mounted) toast(context, 'Now used for fee payments.');
      });

  Future<void> _remove(String provider) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove payment details?'),
        content: const Text('Parents will not be able to pay through this gateway.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true) return;
    await _run('remove-$provider', () async {
      await ref.read(apiProvider).delete('/billing/gateway-settings/$provider');
      _seeded = false;
      ref.invalidate(adminGatewaySettingsProvider);
    });
  }

  Widget _field(TextEditingController c, String hint, {bool secret = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          controller: c,
          obscureText: secret,
          autocorrect: false,
          enableSuggestions: false,
          style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
          decoration: InputDecoration(hintText: hint, isDense: true),
        ),
      );

  Widget _card(String provider, String title, J info, bool active, List<Widget> fields, bool canSave) {
    final g = context.g;
    final configured = info['configured'] == true;
    final platform = info['using_platform_default'] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: g.surfaceAlt,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: active ? g.primary : g.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.account_balance_outlined, size: 18, color: g.primary),
          const SizedBox(width: 8),
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          if (active) ...[
            const SizedBox(width: 8),
            const Text('IN USE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: G.success)),
          ],
          const Spacer(),
          Text(configured ? 'Your account' : platform ? 'Platform default' : 'Not set up',
              style: TextStyle(fontSize: 11, color: g.muted)),
        ]),
        const SizedBox(height: 12),
        ...fields,
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 8, children: [
          PillButton(
            label: _busy == 'save-$provider' ? 'Saving...' : 'Save',
            small: true,
            onTap: (!canSave || _busy != null) ? null : () => _save(provider),
          ),
          if (configured || platform)
            OutlinedButton(
              onPressed: _busy != null ? null : () => _test(provider),
              style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
              child: Text(_busy == 'test-$provider' ? 'Testing...' : 'Test connection', style: const TextStyle(fontSize: 12)),
            ),
          if (!active && (configured || platform))
            OutlinedButton(
              onPressed: _busy != null ? null : () => _makeActive(provider),
              style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
              child: const Text('Use for fees', style: TextStyle(fontSize: 12)),
            ),
          if (configured)
            TextButton(
              onPressed: _busy != null ? null : () => _remove(provider),
              child: const Text('Remove', style: TextStyle(fontSize: 12, color: G.allergy)),
            ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    return AsyncBody<J>(
      value: ref.watch(adminGatewaySettingsProvider),
      skeleton: const SkeletonList(),
      onRetry: () => ref.invalidate(adminGatewaySettingsProvider),
      builder: (d) {
        final cf = Map<String, dynamic>.from(d['cashfree'] ?? {});
        final rz = Map<String, dynamic>.from(d['razorpay'] ?? {});
        final pu = Map<String, dynamic>.from(d['payu'] ?? {});
        if (!_seeded) {
          _seeded = true;
          _cfApp.text = '${cf['app_id'] ?? ''}';
          _cfEnv = '${cf['env'] ?? 'sandbox'}';
          _rzKey.text = '${rz['key_id'] ?? ''}';
          _puKey.text = '${pu['merchant_key'] ?? ''}';
          _puEnv = '${pu['env'] ?? 'test'}';
        }
        final active = '${d['active']}';
        return ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Payment Gateways', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
            "Enter your school's own gateway keys so parent fee payments go straight to your account. Secret keys are encrypted and never shown again.",
            style: TextStyle(fontSize: 12, color: g.muted),
          ),
          const SizedBox(height: 14),
          _card(
            'cashfree',
            'Cashfree',
            cf,
            active == 'cashfree',
            [
              _field(_cfApp, 'App ID'),
              _field(_cfSecret, cf['configured'] == true ? 'Secret key (${cf['secret_masked']}) — blank to keep' : 'Secret key', secret: true),
              DropdownButtonFormField<String>(
                initialValue: _cfEnv,
                isDense: true,
                items: const [
                  DropdownMenuItem(value: 'sandbox', child: Text('Sandbox (testing)')),
                  DropdownMenuItem(value: 'production', child: Text('Production (live money)')),
                ],
                onChanged: (v) => setState(() => _cfEnv = v ?? 'sandbox'),
              ),
              const SizedBox(height: 8),
            ],
            _cfApp.text.trim().isNotEmpty && (_cfSecret.text.trim().isNotEmpty || cf['configured'] == true),
          ),
          _card(
            'razorpay',
            'Razorpay',
            rz,
            active == 'razorpay',
            [
              _field(_rzKey, 'Key ID (rzp_...)'),
              _field(_rzSecret, rz['configured'] == true ? 'Key secret (${rz['secret_masked']}) — blank to keep' : 'Key secret', secret: true),
            ],
            _rzKey.text.trim().isNotEmpty && (_rzSecret.text.trim().isNotEmpty || rz['configured'] == true),
          ),
          _card(
            'payu',
            'PayU',
            pu,
            active == 'payu',
            [
              _field(_puKey, 'Merchant key'),
              _field(_puSalt, pu['configured'] == true ? 'Salt (${pu['secret_masked']}) — blank to keep' : 'Merchant salt', secret: true),
              DropdownButtonFormField<String>(
                initialValue: _puEnv,
                isDense: true,
                items: const [
                  DropdownMenuItem(value: 'test', child: Text('Test (no real money)')),
                  DropdownMenuItem(value: 'production', child: Text('Production (live money)')),
                ],
                onChanged: (v) => setState(() => _puEnv = v ?? 'test'),
              ),
              const SizedBox(height: 8),
            ],
            _puKey.text.trim().isNotEmpty && (_puSalt.text.trim().isNotEmpty || pu['configured'] == true),
          ),
          Text('Cashfree, Razorpay and PayU are supported. Fees go to your own account; Kindernest only receives the school subscription.',
              style: TextStyle(fontSize: 11, color: g.muted)),
        ]);
      },
    );
  }
}
