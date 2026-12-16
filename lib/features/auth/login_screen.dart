import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _id = TextEditingController();
  final _pw = TextEditingController();
  final _otp = TextEditingController();
  bool _busy = false, _hide = true, _byOtp = false, _otpSent = false;
  String? _err, _info;

  ({String? email, String? phone}) _ident() {
    final id = _id.text.trim();
    final isEmail = id.contains('@');
    return (email: isEmail ? id : null, phone: isEmail ? null : id);
  }

  void _setMode(bool otp) => setState(() {
        _byOtp = otp;
        _err = null;
        _info = null;
      });

  Future<void> _run(Future<void> Function() fn) async {
    setState(() {
      _busy = true;
      _err = null;
      _info = null;
    });
    try {
      await fn();
    } on ApiError catch (e) {
      if (mounted) setState(() => _err = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signInPassword() async {
    if (_id.text.trim().isEmpty || _pw.text.length < 4) {
      setState(() => _err = 'Enter your email or phone and password.');
      return;
    }
    final i = _ident();
    await _run(() => ref.read(authControllerProvider).login(email: i.email, phone: i.phone, password: _pw.text));
  }

  Future<void> _sendOtp() async {
    if (_id.text.trim().isEmpty) {
      setState(() => _err = 'Enter your email or phone number.');
      return;
    }
    final i = _ident();
    await _run(() async {
      await ref.read(authControllerProvider).sendOtp(email: i.email, phone: i.phone);
      if (mounted) {
        setState(() {
          _otpSent = true;
          _info = 'We sent a code to ${_id.text.trim()}.';
        });
      }
    });
  }

  Future<void> _verifyOtp() async {
    if (_otp.text.trim().length < 4) {
      setState(() => _err = 'Enter the code you received.');
      return;
    }
    final i = _ident();
    await _run(() => ref.read(authControllerProvider).login(email: i.email, phone: i.phone, otp: _otp.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final dark = ref.watch(darkModeProvider);
    return Scaffold(
      backgroundColor: g.bg,
      body: SafeArea(
        child: Stack(children: [
          Positioned(
            right: 12,
            top: 4,
            child: IconButton(
              onPressed: () => ref.read(darkModeProvider.notifier).toggle(),
              icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: 22, color: g.muted),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(28, 56, 28, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(children: [
                  Image.asset('assets/logo.png', width: 84, height: 84),
                  const SizedBox(height: 12),
                  const Text('Kindernest', textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -.3)),
                  const SizedBox(height: 4),
                  Text('LEARN • PLAY • GROW', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 1, color: g.muted)),
                  const SizedBox(height: 40),
                  const Text('Sign in', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 16),
                  // Two sign-in options
                  Row(children: [
                    _Tab('Sign in with email', !_byOtp, () => _setMode(false)),
                    _Tab('Sign in with OTP', _byOtp, () => _setMode(true)),
                  ]),
                  const SizedBox(height: 22),
                  if (_err != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text(_err!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: G.allergy)),
                    ),
                  if (_info != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text(_info!, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: g.muted)),
                    ),
                  TextField(
                    controller: _id,
                    enabled: !(_byOtp && _otpSent),
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.username],
                    decoration: InputDecoration(hintText: _byOtp ? 'Email or phone number' : 'Email or phone', fillColor: g.bg),
                  ),
                  const SizedBox(height: 12),
                  if (!_byOtp) ...[
                    TextField(
                      controller: _pw,
                      obscureText: _hide,
                      onSubmitted: (_) => _signInPassword(),
                      autofillHints: const [AutofillHints.password],
                      decoration: InputDecoration(
                        hintText: 'Password',
                        fillColor: g.bg,
                        suffixIcon: IconButton(
                          icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20, color: g.muted),
                          onPressed: () => setState(() => _hide = !_hide),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    PillButton(label: _busy ? 'Signing in…' : 'Sign in', expand: true, onTap: _busy ? null : _signInPassword),
                  ] else if (!_otpSent) ...[
                    const SizedBox(height: 8),
                    PillButton(label: _busy ? 'Sending…' : 'Send OTP', expand: true, onTap: _busy ? null : _sendOtp),
                  ] else ...[
                    TextField(
                      controller: _otp,
                      autofocus: true,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      onChanged: (v) {
                        if (v.trim().length == 6 && !_busy) _verifyOtp();
                      },
                      keyboardType: TextInputType.number,
                      maxLength: 8,
                      textAlign: TextAlign.center,
                      onSubmitted: (_) => _verifyOtp(),
                      style: const TextStyle(fontSize: 20, letterSpacing: 6, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(hintText: 'Enter OTP', counterText: '', fillColor: g.bg),
                    ),
                    const SizedBox(height: 16),
                    PillButton(label: _busy ? 'Verifying…' : 'Verify & sign in', expand: true, onTap: _busy ? null : _verifyOtp),
                    TextButton(
                      onPressed: _busy ? null : () => setState(() { _otpSent = false; _otp.clear(); _info = null; _err = null; }),
                      child: Text('Change number / resend code', style: TextStyle(fontSize: 12, color: g.muted)),
                    ),
                  ],
                  if (_busy)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text('Waking up the server, this can take a minute…', style: TextStyle(fontSize: 11, color: g.muted)),
                    ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Text tab with a purple underline when active (no card, no border box).
class _Tab extends StatelessWidget {
  const _Tab(this.label, this.active, this.onTap);
  final String label;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final g = context.g;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(label, style: TextStyle(fontSize: 13, fontWeight: active ? FontWeight.w600 : FontWeight.w400, color: active ? g.primary : g.muted)),
          ),
          Container(height: 2, color: active ? g.primary : g.border),
        ]),
      ),
    );
  }
}
