import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'config.dart';
import 'theme.dart';

/// URL PayU sends the browser back to after checkout (handled by the web portal).
String get payuReturnUrl => '${AppConfig.webUrl}/pay/payu-return';

/// PayU hosted checkout in a WebView: auto-submits the signed [fields] to [actionUrl].
/// Resolves to `null` once PayU sends the parent back to [payuReturnUrl] (the caller must then
/// confirm the payment server-side - PayU is asked directly, the WebView result is not trusted),
/// or to an error message if the parent closed the screen.
Future<String?> openPayuCheckout(
  BuildContext context, {
  required String actionUrl,
  required Map<String, dynamic> fields,
}) {
  return Navigator.of(context).push<String?>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _PayuCheckoutPage(actionUrl: actionUrl, fields: fields),
    ),
  );
}

class _PayuCheckoutPage extends StatefulWidget {
  const _PayuCheckoutPage({required this.actionUrl, required this.fields});
  final String actionUrl;
  final Map<String, dynamic> fields;

  @override
  State<_PayuCheckoutPage> createState() => _PayuCheckoutPageState();
}

class _PayuCheckoutPageState extends State<_PayuCheckoutPage> {
  late final WebViewController _controller;
  bool _loading = true;
  bool _done = false;

  void _finish(String? error) {
    if (_done || !mounted) return;
    _done = true;
    Navigator.of(context).pop(error);
  }

  String get _html {
    final inputs = widget.fields.entries
        .map((e) => '<input type="hidden" name="${const HtmlEscape(HtmlEscapeMode.attribute).convert(e.key)}" '
            'value="${const HtmlEscape(HtmlEscapeMode.attribute).convert('${e.value}')}">')
        .join();
    return '<!DOCTYPE html><html><body onload="document.forms[0].submit()">'
        '<form method="post" action="${const HtmlEscape(HtmlEscapeMode.attribute).convert(widget.actionUrl)}">$inputs</form>'
        '</body></html>';
  }

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (req) {
          if (req.url.startsWith(payuReturnUrl)) {
            _finish(null);
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _loading = false);
        },
      ))
      ..loadHtmlString(_html, baseUrl: widget.actionUrl);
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
          leading: IconButton(icon: const Icon(Icons.close), onPressed: () => _finish('Payment cancelled.')),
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
