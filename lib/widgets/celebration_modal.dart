import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import 'common.dart';

/// Displays a warm celebratory bottom sheet modeled after the MyJio-style modal:
/// floating top badge, bold headline, colorful 3D-style illustration, dashed info box,
/// and a full-width primary pill button.
Future<void> showCelebrationModal(
  BuildContext context, {
  required String title,
  required String highlightText,
  required String subText,
  String buttonLabel = 'Done',
  bool birthday = false,
  String? shareLabel,
  VoidCallback? onShare,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final topColor = birthday ? const Color(0xFFFFF5FA) : const Color(0xFFFFFDF2);
      final bottomColor = birthday ? const Color(0xFFFCE2F3) : const Color(0xFFFCEFC7);
      final badgeColor = birthday ? const Color(0xFFEC4899) : const Color(0xFF34A853);
      final btnColor = birthday ? const Color(0xFF7C3AED) : const Color(0xFF1D4ED8);

      return SafeArea(
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 28),
              padding: const EdgeInsets.fromLTRB(24, 46, 24, 24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [topColor, bottomColor],
                ),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF111827),
                      height: 1.18,
                    ),
                  ),
                  const SizedBox(height: 22),
                  birthday ? const _Birthday3DIllustration() : const _Wallet3DIllustration(),
                  const SizedBox(height: 24),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .55),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFF9CA3AF), width: 1.2),
                    ),
                    child: Column(
                      children: [
                        Text(
                          subText,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13, color: Color(0xFF4B5563), fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          highlightText,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 15.5, color: Color(0xFF111827), fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  if (onShare != null) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          onShare();
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: btnColor,
                          side: BorderSide(color: btnColor),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                        ),
                        icon: const Icon(Icons.share_outlined, size: 18),
                        label: Text(shareLabel ?? 'Share with Parents', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: btnColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                        elevation: 0,
                      ),
                      child: Text(buttonLabel, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 0,
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: badgeColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 4),
                  boxShadow: [BoxShadow(color: badgeColor.withValues(alpha: .35), blurRadius: 12, offset: const Offset(0, 4))],
                ),
                child: Icon(
                  birthday ? Icons.cake_rounded : Icons.check_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Interactive Admin Collect Fee bottom sheet that transitions into [showCelebrationModal].
Future<bool> showCollectFeeSheet(
  BuildContext context, {
  required Api api,
  required Map<String, dynamic> invoice,
  String? studentNameOverride,
  List<Map<String, dynamic>> parents = const [],
  String schoolName = 'Play School',
}) async {
  final g = context.g;
  final balMinor = (invoice['balance_minor'] ?? invoice['total_minor'] ?? 0) as num;
  final amtC = TextEditingController(text: '${(balMinor / 100).round()}');
  var method = 'CASH';
  var busy = false;
  var collected = false;
  final studentName = studentNameOverride ?? '${invoice['student_name'] ?? 'Student'}';

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: g.elevated,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(color: g.border, borderRadius: BorderRadius.circular(999)),
                ),
              ),
              Text('Collect Fee · $studentName', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                '${invoice['invoice_number'] ?? invoice['title'] ?? 'Invoice'} · Balance: ${fmtMoney(balMinor)}',
                style: TextStyle(fontSize: 12.5, color: g.muted),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: amtC,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Amount (INR)', prefixText: '₹ '),
              ),
              const SizedBox(height: 14),
              Text('Payment Method', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: g.muted)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in [
                    ('CASH', 'Cash', Icons.payments_outlined),
                    ('UPI', 'UPI', Icons.qr_code_2),
                    ('BANK_TRANSFER', 'Bank', Icons.account_balance_outlined),
                    ('CARD', 'Card', Icons.credit_card_outlined),
                  ])
                    FilterPill(
                      label: m.$2,
                      icon: m.$3,
                      active: method == m.$1,
                      onTap: () => setS(() => method = m.$1),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: PillButton(
                  label: busy ? 'Collecting...' : 'Collect Payment',
                  icon: Icons.check_circle_outline,
                  onTap: busy
                      ? null
                      : () async {
                          final payMinor = (int.tryParse(amtC.text.trim()) ?? 0) * 100;
                          if (payMinor <= 0) {
                            toast(ctx, 'Enter a valid amount.', error: true);
                            return;
                          }
                          setS(() => busy = true);
                          try {
                            await api.post('/billing/invoices/${invoice['id']}/collect', {
                              'amount_minor': payMinor,
                              'method': method,
                            });
                            collected = true;
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              await showCelebrationModal(
                                context,
                                title: 'Fee collected\nsuccessfully!',
                                subText: '$studentName · Paid via $method',
                                highlightText: '${fmtMoney(payMinor)} received',
                                buttonLabel: 'Done',
                                shareLabel: 'Share Receipt with Parents',
                                onShare: () => showSharePaymentLinkSheet(
                                  context,
                                  invoice: invoice,
                                  studentName: studentName,
                                  parents: parents,
                                  schoolName: schoolName,
                                  isReceipt: true,
                                  paidMinor: payMinor,
                                  paidMethod: method,
                                ),
                              );
                            }
                          } on ApiError catch (e) {
                            setS(() => busy = false);
                            if (ctx.mounted) toast(ctx, e.message, error: true);
                          }
                        },
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return collected;
}

/// Bottom sheet to share a student's fee payment link or paid receipt via WhatsApp to Father / Mother.
Future<void> showSharePaymentLinkSheet(
  BuildContext context, {
  required Map<String, dynamic> invoice,
  required String studentName,
  required List<Map<String, dynamic>> parents,
  String schoolName = 'Play School',
  String? customMessage,
  bool isReceipt = false,
  num? paidMinor,
  String? paidMethod,
}) {
  final g = context.g;
  final balMinor = paidMinor ?? (invoice['balance_minor'] ?? invoice['total_minor'] ?? 0) as num;
  final invLabel = '${invoice['invoice_number'] ?? invoice['title'] ?? 'Fee Invoice'}';
  final amtText = fmtMoney(balMinor);
  final msg = (customMessage != null && customMessage.trim().isNotEmpty)
      ? customMessage
      : isReceipt
          ? 'Hello! Fee payment receipt from $schoolName for $studentName.\n'
              'Invoice: $invLabel\n'
              'Amount Paid: $amtText${paidMethod != null ? ' ($paidMethod)' : ''}\n'
              'Status: PAID. Thank you!'
          : 'Hello! Fee payment reminder from $schoolName for $studentName.\n'
              'Invoice: $invLabel\n'
              'Amount Due: $amtText\n'
              'Please pay via the Family Portal: https://xorbay.app/family';

  String normalizeWaPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 10) return '91$digits';
    return digits;
  }

  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: g.elevated,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(color: g.border, borderRadius: BorderRadius.circular(999)),
              ),
            ),
            Text(
              '${isReceipt ? 'Share Receipt' : 'Share Payment Link'} · $studentName',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              isReceipt ? '$invLabel · $amtText paid' : '$invLabel · $amtText due',
              style: TextStyle(fontSize: 12.5, color: g.muted),
            ),
            const SizedBox(height: 14),
            if (parents.isEmpty)
              Text('No parents linked to this student.', style: TextStyle(fontSize: 13, color: g.muted))
            else
              ...parents.map((p) {
                final pName = '${p['full_name'] ?? 'Parent'}';
                final rel = '${p['relation'] ?? 'Parent'}';
                final phone = '${p['phone'] ?? ''}'.trim();
                final waPhone = normalizeWaPhone(phone);
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: g.surfaceAlt,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: g.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('$pName ($rel)', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                            Text(
                              phone.isNotEmpty ? phone : 'No phone number connected',
                              style: TextStyle(fontSize: 12, color: g.muted),
                            ),
                          ],
                        ),
                      ),
                      PillButton(
                        label: 'WhatsApp',
                        icon: Icons.chat_outlined,
                        small: true,
                        onTap: waPhone.isEmpty
                            ? null
                            : () async {
                                final uri = Uri.parse('https://wa.me/$waPhone?text=${Uri.encodeComponent(msg)}');
                                final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
                                if (!ok && ctx.mounted) {
                                  toast(ctx, 'Could not open WhatsApp.', error: true);
                                }
                              },
                      ),
                    ],
                  ),
                );
              }),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: msg));
                  Navigator.pop(ctx);
                  toast(context, 'Payment reminder copied to clipboard.');
                },
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Copy Payment Message'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Wallet3DIllustration extends StatelessWidget {
  const _Wallet3DIllustration();
  @override
  Widget build(BuildContext context) {
    Widget coin(double size) => Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(colors: [Color(0xFFFDE047), Color(0xFFEAB308)]),
            border: Border.all(color: const Color(0xFFCA8A04), width: 1.5),
            boxShadow: [BoxShadow(color: const Color(0xFFCA8A04).withValues(alpha: .35), blurRadius: 6, offset: const Offset(0, 3))],
          ),
          child: Text('₹', style: TextStyle(fontSize: size * 0.55, fontWeight: FontWeight.w800, color: const Color(0xFF854D0E))),
        );

    return SizedBox(
      width: 170,
      height: 130,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFDE68A).withValues(alpha: .55),
            ),
          ),
          Positioned(top: 10, left: 14, child: coin(24)),
          Positioned(top: 18, right: 16, child: coin(22)),
          Positioned(bottom: 14, right: 20, child: coin(26)),
          Container(
            width: 82,
            height: 92,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFFFFFF), Color(0xFFF3F4F6)],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFFB923C), width: 2.5),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .12), blurRadius: 14, offset: const Offset(0, 6))],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 58,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFFF97316), Color(0xFFEA580C)]),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 22),
                ),
                const SizedBox(height: 10),
                Container(
                  width: 24,
                  height: 24,
                  decoration: const BoxDecoration(color: Color(0xFF22C55E), shape: BoxShape.circle),
                  child: const Icon(Icons.check, color: Colors.white, size: 15),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Birthday3DIllustration extends StatelessWidget {
  const _Birthday3DIllustration();
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      height: 130,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 116,
            height: 116,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFBCFE8).withValues(alpha: .55),
            ),
          ),
          const Positioned(top: 10, left: 18, child: Icon(Icons.auto_awesome, color: Color(0xFFF59E0B), size: 24)),
          const Positioned(top: 16, right: 18, child: Icon(Icons.celebration, color: Color(0xFF8B5CF6), size: 24)),
          const Positioned(bottom: 14, left: 22, child: Icon(Icons.star_rounded, color: Color(0xFFEC4899), size: 22)),
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFEC4899), Color(0xFF8B5CF6)],
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: const Color(0xFFEC4899).withValues(alpha: .35), blurRadius: 16, offset: const Offset(0, 6))],
            ),
            child: const Icon(Icons.cake_rounded, color: Colors.white, size: 48),
          ),
        ],
      ),
    );
  }
}
