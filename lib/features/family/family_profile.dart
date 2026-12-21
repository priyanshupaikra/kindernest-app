import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api.dart';
import '../../core/providers.dart';
import '../../widgets/shell.dart' show meProvider;
import 'family_data.dart';
import 'family_style.dart';

/// Parent account sheet: personal details, children, change password, sign out.
void showFamilyProfile(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: K.bg,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => const _ProfileSheet(),
  );
}

class _ProfileSheet extends ConsumerStatefulWidget {
  const _ProfileSheet();
  @override
  ConsumerState<_ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends ConsumerState<_ProfileSheet> {
  bool _pwOpen = false, _busy = false, _showCur = false, _showNew = false;
  final _cur = TextEditingController(), _new = TextEditingController(), _conf = TextEditingController();
  String? _err, _ok;

  @override
  void dispose() {
    _cur.dispose();
    _new.dispose();
    _conf.dispose();
    super.dispose();
  }

  Future<void> _editField(String label, String key, String current, TextInputType kb) async {
    final c = TextEditingController(text: current);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit $label'),
        content: TextField(
          controller: c,
          keyboardType: kb,
          autofocus: true,
          decoration: InputDecoration(hintText: label),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (saved == null || saved.isEmpty || saved == current) return;
    setState(() {
      _err = null;
      _ok = null;
      _busy = true;
    });
    try {
      await ref.read(apiProvider).patch('/me', {key: saved});
      ref.invalidate(meProvider);
      if (mounted) setState(() => _ok = '$label updated.');
    } on ApiError catch (e) {
      if (mounted) setState(() => _err = e.message);
    } catch (_) {
      if (mounted) setState(() => _err = 'Unable to update $label.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _change() async {
    setState(() {
      _err = null;
      _ok = null;
    });
    if (_new.text.length < 6) return setState(() => _err = 'New password must be at least 6 characters.');
    if (_new.text != _conf.text) return setState(() => _err = 'New passwords do not match.');
    setState(() => _busy = true);
    try {
      await ref.read(apiProvider).post('/auth/change-password', {
        if (_cur.text.isNotEmpty) 'current_password': _cur.text,
        'new_password': _new.text,
      });
      _cur.clear();
      _new.clear();
      _conf.clear();
      if (mounted) setState(() => _ok = 'Password updated successfully.');
    } on ApiError catch (e) {
      if (mounted) setState(() => _err = e.message);
    } catch (_) {
      if (mounted) setState(() => _err = 'Unable to change password.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _row(IconData icon, String label, String? value, {VoidCallback? onEdit}) =>
      (value == null || value.trim().isEmpty) && onEdit == null
          ? const SizedBox()
          : Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: KCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [
                  Icon(icon, size: 20, color: K.purple),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(label, style: K.body().copyWith(fontSize: 11)),
                      Text((value == null || value.trim().isEmpty) ? 'Not set' : value, style: K.strong(14)),
                    ]),
                  ),
                  if (onEdit != null)
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 18, color: K.purple),
                      onPressed: onEdit,
                      tooltip: 'Edit $label',
                    ),
                ]),
              ),
            );

  Widget _field(TextEditingController c, String hint, bool show, VoidCallback toggle) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          obscureText: !show,
          decoration: InputDecoration(
            hintText: hint,
            suffixIcon: IconButton(icon: Icon(show ? Icons.visibility_off : Icons.visibility, size: 18), onPressed: toggle),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    final session = ref.watch(authStateProvider).session;
    final kids = ref.watch(childrenProvider).maybeWhen(data: (l) => l, orElse: () => <J>[]);
    final m = me.maybeWhen(data: (d) => d, orElse: () => <String, dynamic>{});
    final user = m['user'] is Map ? Map<String, dynamic>.from(m['user']) : <String, dynamic>{};
    final name = '${user['fullName'] ?? session?.fullName ?? ''}';
    final rel = '${m['parent_relation'] ?? session?.parentRelation ?? ''}';
    final relLabel = switch (rel) { 'FATHER' => 'Father', 'MOTHER' => 'Mother', '' => 'Guardian', _ => '${rel[0]}${rel.substring(1).toLowerCase()}' };

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 24), shrinkWrap: true, children: [
        Row(children: [
          KAvatar(name, size: 60, bg: K.sun, fg: K.ink, round: true),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: K.h2()),
              const SizedBox(height: 4),
              Align(alignment: Alignment.centerLeft, child: KTag(relLabel)),
            ]),
          ),
          IconButton(icon: const Icon(Icons.close, color: K.muted), onPressed: () => Navigator.pop(context)),
        ]),
        const SizedBox(height: 18),
        if (me.isLoading) const Padding(padding: EdgeInsets.only(bottom: 10), child: LinearProgressIndicator(color: K.purple)),
        _row(
          Icons.mail_outline,
          'Email',
          user['email'] as String?,
          onEdit: () => _editField('Email', 'email', '${user['email'] ?? ''}', TextInputType.emailAddress),
        ),
        _row(
          Icons.call_outlined,
          'Phone',
          user['phone'] as String?,
          onEdit: () => _editField('Phone', 'phone', '${user['phone'] ?? ''}', TextInputType.phone),
        ),
        _row(Icons.school_outlined, 'School', (m['organization_name'] ?? session?.orgName) as String?),
        _row(Icons.location_on_outlined, 'Branch', (m['branch_name'] ?? session?.branchName) as String?),
        if (kids.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('My children', style: K.strong(15)),
          const SizedBox(height: 8),
          for (final c in kids)
            _row(Icons.child_care, '${c['room'] ?? 'Unassigned'}${c['class_code'] != null ? ' (${c['class_code']})' : ''}', '${c['first_name']} ${c['last_name'] ?? ''}'.trim()),
        ],
        const SizedBox(height: 8),
        if (!_pwOpen)
          KButton('Change password', outline: true, onTap: () => setState(() => _pwOpen = true))
        else
          KCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Change password', style: K.strong(16)),
              const SizedBox(height: 10),
              if (_err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_err!, style: const TextStyle(fontFamily: K.font, fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFDC2626)))),
              if (_ok != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_ok!, style: const TextStyle(fontFamily: K.font, fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF047857)))),
              _field(_cur, 'Current password', _showCur, () => setState(() => _showCur = !_showCur)),
              _field(_new, 'New password (min 6)', _showNew, () => setState(() => _showNew = !_showNew)),
              _field(_conf, 'Confirm new password', _showNew, () => setState(() => _showNew = !_showNew)),
              const SizedBox(height: 4),
              Row(children: [
                Expanded(child: KButton('Cancel', outline: true, small: true, onTap: () => setState(() => _pwOpen = false))),
                const SizedBox(width: 10),
                Expanded(child: KButton(_busy ? 'Saving…' : 'Update', small: true, onTap: _busy ? null : _change)),
              ]),
            ]),
          ),
        const SizedBox(height: 12),
        KButton('Sign out', onTap: () {
          Navigator.pop(context);
          ref.read(authControllerProvider).logout();
        }),
      ]),
    );
  }
}
