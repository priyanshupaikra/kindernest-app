import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api.dart';
import '../../../core/cashfree_checkout.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

const _cycles = [
  ('MONTHLY', 'Monthly', 'month'),
  ('SIX_MONTH', '6 Months', '6 months'),
  ('YEARLY', 'Yearly', 'year'),
];

String _inr(num n) {
  final s = n.round().toString();
  if (s.length <= 3) return '₹$s';
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '₹${parts.join(',')},$last3';
}

class AdminSubscriptionView extends ConsumerStatefulWidget {
  const AdminSubscriptionView({super.key});
  @override
  ConsumerState<AdminSubscriptionView> createState() => _AdminSubscriptionViewState();
}

class _AdminSubscriptionViewState extends ConsumerState<AdminSubscriptionView> {
  String _cycle = 'MONTHLY';
  final _couponCtrl = TextEditingController();
  J? _coupon; // {coupon_code, discount_type, discount_value}
  String? _payingPlanId;

  @override
  void dispose() {
    _couponCtrl.dispose();
    super.dispose();
  }

  num _priceFor(J p) => switch (_cycle) {
        'SIX_MONTH' => p['six_month_price_inr'] ?? 0,
        'YEARLY' => p['yearly_price_inr'] ?? 0,
        _ => p['monthly_price_inr'] ?? 0,
      };

  num _discount(num raw) {
    final c = _coupon;
    if (c == null) return 0;
    final v = (c['discount_value'] ?? 0) as num;
    if (c['discount_type'] == 'PERCENT') return (raw * v.clamp(0, 100) / 100).round();
    return v < raw ? v : raw;
  }

  Future<void> _applyCoupon() async {
    final code = _couponCtrl.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => _coupon = null);
      return;
    }
    try {
      final r = await ref
          .read(apiProvider)
          .post('/subscription/validate-coupon', {'base_price_inr': 1000, 'coupon_code': code});
      if (!mounted) return;
      setState(() => _coupon = Map<String, dynamic>.from(r));
      toast(context, 'Coupon ${r['coupon_code']} applied.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _coupon = null);
      toast(context, e is ApiError ? e.message : 'Invalid coupon code.', error: true);
    }
  }

  void _refresh() {
    ref.invalidate(adminSubscriptionStatusProvider);
    ref.invalidate(adminSubscriptionPlansProvider);
  }

  Future<void> _pay(J plan) async {
    final api = ref.read(apiProvider);
    final planId = '${plan['id']}';
    final couponCode = _coupon?['coupon_code'];
    setState(() => _payingPlanId = planId);
    try {
      final checkout = await api.post('/subscription/checkout', {
        'plan_id': planId,
        'cycle': _cycle,
        if (couponCode != null) 'coupon_code': couponCode,
      });
      if (!mounted) return;

      if (checkout['free_activated'] == true) {
        _refresh();
        toast(context, 'Plan activated!');
        return;
      }

      final sessionId = checkout['payment_session_id'];
      final orderId = checkout['order_id'];
      if (sessionId == null || orderId == null) {
        throw ApiError('PAYMENT', 'Could not initialize Cashfree checkout.');
      }

      final err = await openCashfreeCheckout(
        context,
        paymentSessionId: '$sessionId',
        mode: '${checkout['mode'] ?? 'sandbox'}',
      );
      if (!mounted) return;
      if (err != null) throw ApiError('PAYMENT', err);

      await api.post('/subscription/verify', {
        'order_id': orderId,
        'plan_id': planId,
        'cycle': _cycle,
        if (couponCode != null) 'coupon_code': couponCode,
      });
      if (!mounted) return;
      _refresh();
      toast(context, 'Subscription renewed successfully!');
    } catch (e) {
      if (!mounted) return;
      toast(context, e is ApiError ? e.message : 'Subscription payment failed or was cancelled.', error: true);
    } finally {
      if (mounted) setState(() => _payingPlanId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final statusAsync = ref.watch(adminSubscriptionStatusProvider);
    final plansAsync = ref.watch(adminSubscriptionPlansProvider);

    return AsyncBody<J>(
      value: statusAsync,
      skeleton: const SkeletonList(),
      onRetry: _refresh,
      builder: (status) {
        final plans = plansAsync.maybeWhen(data: (d) => d, orElse: () => <J>[]);
        final readOnly = status['read_only'] == true;
        final hasPlan = status['has_plan'] == true;
        final seatsUsed = status['seats_used'] ?? 0;
        final seatLimit = status['seat_limit'] ?? 100;
        final planName = status['plan_name'] ?? 'Up to $seatLimit Users';
        final expires = DateTime.tryParse('${status['expires_at'] ?? ''}')?.toLocal();
        final cycleSuffix = _cycles.firstWhere((c) => c.$1 == _cycle).$3;

        return RefreshIndicator(
          onRefresh: () async => _refresh(),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('Subscription & Plan', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text('Upgrade or renew your school plan. Combined seats include Admins, Teachers & Students.',
                  style: TextStyle(fontSize: 12, color: g.muted)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: g.surfaceAlt,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: readOnly ? G.warning : g.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('$planName', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text('Combined Seats: $seatsUsed / $seatLimit',
                              style: TextStyle(fontSize: 12, color: g.muted)),
                          if (expires != null)
                            Text(
                              '${readOnly ? 'Expired' : 'Renews / expires'} on ${expires.day.toString().padLeft(2, '0')}/${expires.month.toString().padLeft(2, '0')}/${expires.year}',
                              style: TextStyle(fontSize: 12, color: g.muted),
                            ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: (readOnly ? G.allergy : G.success).withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        readOnly ? 'EXPIRED · READ-ONLY' : 'ACTIVE',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: readOnly ? G.allergy : G.success,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // Cycle selector + coupon
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: g.surfaceAlt,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: g.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final c in _cycles)
                        GestureDetector(
                          onTap: () => setState(() => _cycle = c.$1),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              gradient: _cycle == c.$1 ? G.pillGradient : null,
                              color: _cycle == c.$1 ? null : g.surface,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(c.$2,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _cycle == c.$1 ? Colors.white : g.text,
                                )),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: TextField(
                          controller: _couponCtrl,
                          textCapitalization: TextCapitalization.characters,
                          style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
                          decoration: InputDecoration(
                            hintText: 'Coupon Code',
                            isDense: true,
                            filled: true,
                            fillColor: g.elevated,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(999),
                              borderSide: BorderSide(color: g.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(999),
                              borderSide: BorderSide(color: g.border),
                            ),
                          ),
                          onSubmitted: (_) => _applyCoupon(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      PillButton(label: 'Apply', small: true, onTap: _applyCoupon),
                      if (_coupon != null)
                        IconButton(
                          tooltip: 'Clear coupon',
                          icon: Icon(Icons.close, size: 18, color: g.muted),
                          onPressed: () => setState(() {
                            _coupon = null;
                            _couponCtrl.clear();
                          }),
                        ),
                    ]),
                    if (_coupon != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          '${_coupon!['coupon_code']} · ${_coupon!['discount_type'] == 'PERCENT' ? '${_coupon!['discount_value']}% off' : '${_inr(_coupon!['discount_value'])} off'}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: G.success),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (plansAsync.isLoading && plans.isEmpty) const SkeletonList(),
              ...plans.map((p) {
                final raw = _priceFor(p);
                final discount = _discount(raw);
                final finalPrice = (raw - discount).clamp(0, double.infinity);
                final isCurrent = hasPlan &&
                    !readOnly &&
                    (status['plan_id'] == p['id'] || status['seat_limit'] == p['seat_limit']) &&
                    status['cycle'] == _cycle;
                final features = (p['features'] as List? ?? const []);
                final badge = p['badge'];
                final paying = _payingPlanId == p['id'];
                final busy = _payingPlanId != null;
                final label = paying
                    ? 'Processing...'
                    : isCurrent
                        ? 'Your current plan'
                        : readOnly
                            ? 'Renew Plan'
                            : finalPrice == 0
                                ? 'Activate Free Offer'
                                : 'Upgrade';

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: badge != null || isCurrent ? g.elevated : g.surfaceAlt,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: badge != null || isCurrent ? g.primary : g.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text('${p['name']}',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          ),
                          if (badge != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                gradient: G.pillGradient,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text('$badge'.toUpperCase(),
                                  style: const TextStyle(
                                      fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white)),
                            ),
                        ],
                      ),
                      if ('${p['description'] ?? ''}'.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text('${p['description']}', style: TextStyle(fontSize: 12, color: g.muted)),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          if (discount > 0) ...[
                            Text(_inr(raw),
                                style: TextStyle(
                                    fontSize: 14,
                                    color: g.muted,
                                    decoration: TextDecoration.lineThrough,
                                    fontFamily: 'monospace')),
                            const SizedBox(width: 8),
                          ],
                          Text(_inr(finalPrice),
                              style: const TextStyle(
                                  fontSize: 24, fontWeight: FontWeight.w700, fontFamily: 'monospace')),
                          const SizedBox(width: 6),
                          Text('/ $cycleSuffix', style: TextStyle(fontSize: 12, color: g.muted)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      PillButton(
                        label: label,
                        expand: true,
                        onTap: (isCurrent || busy) ? null : () => _pay(p),
                      ),
                      if (features.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Divider(height: 1, color: g.border),
                        const SizedBox(height: 10),
                        ...features.map((f) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.check_circle_outline, size: 15, color: g.primary),
                                  const SizedBox(width: 6),
                                  Expanded(child: Text('$f', style: const TextStyle(fontSize: 12))),
                                ],
                              ),
                            )),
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
