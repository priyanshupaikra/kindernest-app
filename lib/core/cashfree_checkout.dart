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
  return Navigator.of(context).push<String?>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _CashfreeCheckoutPage(paymentSessionId: paymentSessionId, mode: mode),
    ),
  );
}

class _CashfreeCheckoutPage extends StatefulWidget {
  const _CashfreeCheckoutPage({required this.paymentSessionId, required this.mode});
  final String paymentSessionId;
  final String mode;

  @override
  State<_CashfreeCheckoutPage> createState() => _CashfreeCheckoutPageState();
}

class _CashfreeCheckoutPageState extends State<_CashfreeCheckoutPage> {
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
    final mode = widget.mode == 'production' ? 'production' : 'sandbox';
    final html = '''
<!DOCTYPE html><html><head>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>body{margin:0;font-family:sans-serif;background:#fff}</style>
<script src="https://sdk.cashfree.com/js/v3/cashfree.js"></script>
</head><body><script>
function send(m){ Result.postMessage(m); }
window.addEventListener('load', function(){
  if (!window.Cashfree) { send('error:Unable to load Cashfree Checkout. Check your internet connection.'); return; }
  var cf = Cashfree({ mode: ${jsonEncode(mode)} });
  cf.checkout({ paymentSessionId: ${jsonEncode(widget.paymentSessionId)}, redirectTarget: '_modal' })
    .then(function(r){
      if (r && r.error) send('error:' + (r.error.message || 'Cashfree payment failed or was cancelled.'));
      else send('ok');
    })
    .catch(function(e){ send('error:' + ((e && e.message) || 'Cashfree payment failed.')); });
});
</script></body></html>''';

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..addJavaScriptChannel('Result', onMessageReceived: (m) {
        final v = m.message;
        _finish(v == 'ok' ? null : (v.startsWith('error:') ? v.substring(6) : v));
      })
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) {
          if (mounted) setState(() => _loading = false);
        },
      ))
      ..loadHtmlString(html, baseUrl: 'https://sdk.cashfree.com');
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
