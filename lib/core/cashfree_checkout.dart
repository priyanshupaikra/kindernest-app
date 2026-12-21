import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'theme.dart';

/// Opens Cashfree's hosted checkout (same JS SDK the web portal uses) inside a
/// WebView. Resolves to `null` when the checkout finished without an error, or
/// to an error message when it failed / was cancelled. The caller must still
/// confirm the payment server-side (`/subscription/verify`).
Future<String?> openCashfreeCheckout(
  BuildContext context, {
  required String paymentSessionId,
  required String mode,
}) async {
  final res = await Navigator.of(context).push<String?>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _CashfreeCheckoutPage(paymentSessionId: paymentSessionId, mode: mode),
    ),
  );
  if (res == null) return null; // success
  return res.startsWith('error:') ? res.substring(6) : res;
}

/// Razorpay Standard Checkout in a WebView. Returns the success payload
/// (`razorpay_order_id`, `razorpay_payment_id`, `razorpay_signature`) or an error message.
Future<({String? error, Map<String, dynamic>? data})> openRazorpayCheckout(
  BuildContext context, {
  required String keyId,
  required String orderId,
  required int amountMinor,
  required String currency,
  required String name,
  required String description,
}) async {
  final html = '''
<!DOCTYPE html><html><head>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>body{margin:0;background:#fff}</style>
<script src="https://checkout.razorpay.com/v1/checkout.js"></script>
</head><body><script>
function send(m){ Result.postMessage(m); }
window.addEventListener('load', function(){
  if (!window.Razorpay) { send('error:Unable to load Razorpay Checkout. Check your internet connection.'); return; }
  var rzp = new Razorpay({
    key: ${jsonEncode(keyId)},
    amount: $amountMinor,
    currency: ${jsonEncode(currency)},
    name: ${jsonEncode(name)},
    description: ${jsonEncode(description)},
    order_id: ${jsonEncode(orderId)},
    theme: { color: '#7c3aed' },
    handler: function(r){ send('ok:' + JSON.stringify(r)); },
    modal: { ondismiss: function(){ send('error:Payment cancelled.'); } }
  });
  rzp.on('payment.failed', function(r){ send('error:' + ((r && r.error && r.error.description) || 'Payment failed.')); });
  rzp.open();
});
</script></body></html>''';
  final res = await Navigator.of(context).push<String?>(
    MaterialPageRoute(fullscreenDialog: true, builder: (_) => _CheckoutPage(html: html, baseUrl: 'https://checkout.razorpay.com')),
  );
  if (res == null) return (error: 'Payment cancelled.', data: null);
  if (res.startsWith('ok:')) {
    try {
      return (error: null, data: Map<String, dynamic>.from(jsonDecode(res.substring(3))));
    } catch (_) {
      return (error: 'Could not read the payment response.', data: null);
    }
  }
  return (error: res.startsWith('error:') ? res.substring(6) : res, data: null);
}

class _CashfreeCheckoutPage extends StatelessWidget {
  const _CashfreeCheckoutPage({required this.paymentSessionId, required this.mode});
  final String paymentSessionId;
  final String mode;

  @override
  Widget build(BuildContext context) {
    final m = mode == 'production' ? 'production' : 'sandbox';
    final html = '''
<!DOCTYPE html><html><head>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>body{margin:0;font-family:sans-serif;background:#fff}</style>
<script src="https://sdk.cashfree.com/js/v3/cashfree.js"></script>
</head><body><script>
function send(m){ Result.postMessage(m); }
window.addEventListener('load', function(){
  if (!window.Cashfree) { send('error:Unable to load Cashfree Checkout. Check your internet connection.'); return; }
  var cf = Cashfree({ mode: ${jsonEncode(m)} });
  cf.checkout({ paymentSessionId: ${jsonEncode(paymentSessionId)}, redirectTarget: '_modal' })
    .then(function(r){
      if (r && r.error) send('error:' + (r.error.message || 'Cashfree payment failed or was cancelled.'));
      else send('ok');
    })
    .catch(function(e){ send('error:' + ((e && e.message) || 'Cashfree payment failed.')); });
});
</script></body></html>''';
    return _CheckoutPage(html: html, baseUrl: 'https://sdk.cashfree.com');
  }
}

class _CheckoutPage extends StatefulWidget {
  const _CheckoutPage({required this.html, required this.baseUrl});
  final String html, baseUrl;

  @override
  State<_CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<_CheckoutPage> {
  late final WebViewController _controller;
  bool _loading = true;
  bool _done = false;

  void _finish(String? error) {
    if (_done || !mounted) return;
    _done = true;
    Navigator.of(context).pop(error);
  }

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..addJavaScriptChannel('Result', onMessageReceived: (m) {
        final v = m.message;
        _finish(v == 'ok' ? null : v);
      })
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) {
          if (mounted) setState(() => _loading = false);
        },
      ))
      ..loadHtmlString(widget.html, baseUrl: widget.baseUrl);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish('Payment cancelled.');
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Secure payment', style: TextStyle(fontSize: 16)),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => _finish('Payment cancelled.'),
          ),
          backgroundColor: context.g.surface,
        ),
        body: Stack(children: [
          WebViewWidget(controller: _controller),
          if (_loading) const Center(child: CircularProgressIndicator()),
        ]),
      ),
    );
  }
}
