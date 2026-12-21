import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api.dart';
import '../../../core/format.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/celebration_modal.dart';
import '../../../widgets/common.dart';
import '../admin_data.dart';

class AdminStudentDetailView extends ConsumerStatefulWidget {
  const AdminStudentDetailView({super.key, required this.studentId, required this.onBack});
  final String studentId;
  final VoidCallback onBack;

  @override
  ConsumerState<AdminStudentDetailView> createState() => _AdminStudentDetailViewState();
}

class _AdminStudentDetailViewState extends ConsumerState<AdminStudentDetailView> {
  String _tab = 'details';
  bool _feePlanOpen = false;
  final _interestC = TextEditingController();
  final _hobbyC = TextEditingController();
  final _notesC = TextEditingController();
  String? _roomId;
  String _status = 'ACTIVE';
  String _dob = '';
  String _admissionDate = '';
  List<String> _interests = [];
  List<String> _hobbies = [];
  bool _hydrated = false;
  bool _saving = false;

  static const _statuses = ['ACTIVE', 'SUSPENDED', 'INACTIVE', 'WITHDRAWN', 'WAITLISTED', 'PROSPECT'];

  @override
  void dispose() {
    _interestC.dispose();
    _hobbyC.dispose();
    _notesC.dispose();
    super.dispose();
  }

  void _hydrate(J s) {
    if (_hydrated) return;
    _hydrated = true;
    _roomId = (s['room'] as Map?)?['id'] as String? ?? s['room_id'] as String?;
    _status = '${s['status'] ?? 'ACTIVE'}'.toUpperCase();
    _dob = '${s['dob'] ?? ''}'.split('T').first;
    _admissionDate = '${s['admission_date'] ?? ''}'.split('T').first;
    _interests = asList(s['interests']).map((e) => '$e').where((e) => e.isNotEmpty).toList();
    _hobbies = asList(s['hobbies']).map((e) => '$e').where((e) => e.isNotEmpty).toList();
    _notesC.text = '${s['admin_notes'] ?? ''}';
  }

  Future<void> _saveDetails() async {
    setState(() => _saving = true);
    try {
      await ref.read(apiProvider).patch('/admin/students/${widget.studentId}', {
        'status': _status,
        if (_dob.isNotEmpty) 'dob': _dob,
        if (_admissionDate.isNotEmpty) 'admission_date': _admissionDate,
        if (_roomId != null) 'room_id': _roomId,
        'interests': _interests,
        'hobbies': _hobbies,
        'admin_notes': _notesC.text.trim(),
      });
      ref.invalidate(adminStudentsProvider);
      ref.invalidate(adminOverviewProvider);
      if (mounted) toast(context, 'Student details saved.');
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _enterParentPortal(String guardianshipId) async {
    try {
      final res = await ref
          .read(apiProvider)
          .post('/admin/students/${widget.studentId}/guardians/$guardianshipId/enter', {});
      await ref.read(authControllerProvider).enterImpersonatedSession(Map<String, dynamic>.from(res));
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _unlinkParent(String guardianshipId, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unlink Parent?'),
        content: Text('Remove $name as a guardian for this student?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: G.allergy),
            child: const Text('Unlink'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiProvider).delete('/admin/students/${widget.studentId}/guardians/$guardianshipId');
      ref.invalidate(adminStudentsProvider);
      if (mounted) toast(context, 'Parent unlinked.');
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _linkParent() async {
    final nameC = TextEditingController();
    final emailC = TextEditingController();
    final phoneC = TextEditingController();
    var relation = 'FATHER';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Link Parent'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameC, decoration: const InputDecoration(hintText: 'Full Name')),
                const SizedBox(height: 10),
                TextField(controller: emailC, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(hintText: 'Email')),
                const SizedBox(height: 10),
                TextField(controller: phoneC, keyboardType: TextInputType.phone, decoration: const InputDecoration(hintText: 'Phone (optional)')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: relation,
                  items: const [
                    DropdownMenuItem(value: 'FATHER', child: Text('Father')),
                    DropdownMenuItem(value: 'MOTHER', child: Text('Mother')),
                    DropdownMenuItem(value: 'GUARDIAN', child: Text('Guardian')),
                  ],
                  onChanged: (v) => setS(() => relation = v ?? 'FATHER'),
                  decoration: const InputDecoration(labelText: 'Relation'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Link')),
          ],
        ),
      ),
    );
    if (ok != true || emailC.text.trim().isEmpty) return;
    try {
      await ref.read(apiProvider).post('/admin/students/${widget.studentId}/guardians', {
        'email': emailC.text.trim(),
        if (nameC.text.trim().isNotEmpty) 'full_name': nameC.text.trim(),
        if (phoneC.text.trim().isNotEmpty) 'phone': phoneC.text.trim(),
        'relation': relation,
      });
      ref.invalidate(adminStudentsProvider);
      if (mounted) toast(context, 'Parent linked.');
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _collectInvoice(J inv, String studentName, List<J> parents) async {
    final ok = await showCollectFeeSheet(
      context,
      api: ref.read(apiProvider),
      invoice: inv,
      studentNameOverride: studentName,
      parents: parents,
      schoolName: ref.read(authStateProvider).session?.orgName ?? 'Play School',
    );
    if (ok) {
      ref.invalidate(adminInvoicesProvider);
      ref.invalidate(adminOverviewProvider);
    }
  }

  Widget _chipEditor({
    required String title,
    required String hint,
    required List<String> items,
    required TextEditingController controller,
    required VoidCallback onAdd,
    required ValueChanged<int> onRemove,
  }) {
    final g = context.g;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        if (items.isEmpty)
          Text('No ${title.toLowerCase()} added yet.', style: TextStyle(fontSize: 12, color: g.muted))
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < items.length; i++)
                Chip(
                  label: Text(items[i], style: const TextStyle(fontSize: 12)),
                  onDeleted: () => onRemove(i),
                  deleteIconColor: g.muted,
                ),
            ],
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                decoration: InputDecoration(hintText: hint, isDense: true),
              ),
            ),
            const SizedBox(width: 8),
            PillButton(label: 'Add', small: true, onTap: onAdd),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final students = ref.watch(adminStudentsProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);
    final rooms = ref.watch(adminRoomsProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);
    final invoices = ref.watch(adminInvoicesProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);

    final s = students.where((x) => '${x['id']}' == widget.studentId).firstOrNull;
    if (s == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Student not found.'),
            const SizedBox(height: 10),
            PillButton(label: 'Back to Students', small: true, onTap: widget.onBack),
          ],
        ),
      );
    }

    _hydrate(s);
    final name = '${s['first_name']} ${s['last_name'] ?? ''}'.trim();
    final code = '${s['student_code'] ?? ''}';
    final roomName = (s['room'] as Map?)?['name'] ?? 'Unassigned';
    final dob = fmtDate('${s['dob'] ?? ''}');
    final admDate = fmtDate('${s['admission_date'] ?? ''}');
    final allergies = asList(s['allergies']);
    final parents = asList(s['parents']);
    final studentInvoices = invoices.where((i) {
      final sid = '${i['student_id'] ?? i['studentId'] ?? (i['student'] as Map?)?['id'] ?? ''}';
      return sid == widget.studentId;
    }).toList();
    final upcomingBills = studentInvoices.where((i) => '${i['status']}'.toUpperCase() != 'PAID').toList();
    final paidBills = studentInvoices.where((i) => '${i['status']}'.toUpperCase() == 'PAID').toList();
    final assignedRoom = rooms.where((r) => '${r['id']}' == _roomId).firstOrNull ??
        (s['room'] is Map ? Map<String, dynamic>.from(s['room'] as Map) : null);
    final firstName = '${s['first_name'] ?? 'student'}';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onBack();
      },
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: widget.onBack,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: g.surfaceAlt,
                          shape: BoxShape.circle,
                          border: Border.all(color: g.border),
                        ),
                        child: const Icon(Icons.arrow_back_ios_new, size: 16),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                              if (code.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(color: g.primary.withValues(alpha: .12), borderRadius: BorderRadius.circular(999)),
                                  child: Text(code, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: g.primary)),
                                ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(gradient: G.pillGradient, borderRadius: BorderRadius.circular(999)),
                                child: Text(_status, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Colors.white)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Class: $roomName${dob.isNotEmpty ? ' · DOB: $dob' : ''}${admDate.isNotEmpty ? ' · Admission: $admDate' : ''}',
                            style: TextStyle(fontSize: 12, color: g.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (allergies.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(color: G.allergy, borderRadius: BorderRadius.circular(14)),
                    child: Row(
                      children: [
                        const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Allergies: ${allergies.map((a) => a['allergen'] ?? a['label'] ?? '').where((e) => '$e'.isNotEmpty).join(', ')}',
                            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterPill(
                        label: 'Details',
                        icon: Icons.person_outline,
                        active: _tab == 'details',
                        onTap: () => setState(() => _tab = 'details'),
                      ),
                      const SizedBox(width: 8),
                      FilterPill(
                        label: 'Parents (${parents.length})',
                        icon: Icons.family_restroom_outlined,
                        active: _tab == 'parents',
                        onTap: () => setState(() => _tab = 'parents'),
                      ),
                      const SizedBox(width: 8),
                      FilterPill(
                        label: 'Fees (${studentInvoices.length})',
                        icon: Icons.receipt_long_outlined,
                        active: _tab == 'fees',
                        onTap: () => setState(() => _tab = 'fees'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: g.border),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
        if (_tab == 'details')
          GCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Student Details, Interests & Hobbies', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final initial = DateTime.tryParse(_dob) ?? DateTime(2022, 6, 15);
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: initial,
                            firstDate: DateTime(2010),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null) {
                            setState(() => _dob = picked.toIso8601String().split('T').first);
                          }
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(labelText: 'Date of Birth'),
                          child: Text(_dob.isEmpty ? 'Select date' : _dob, style: const TextStyle(fontSize: 13)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final initial = DateTime.tryParse(_admissionDate) ?? DateTime.now();
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: initial,
                            firstDate: DateTime(2015),
                            lastDate: DateTime.now().add(const Duration(days: 365)),
                          );
                          if (picked != null) {
                            setState(() => _admissionDate = picked.toIso8601String().split('T').first);
                          }
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(labelText: 'Date of Admission'),
                          child: Text(_admissionDate.isEmpty ? 'Select date' : _admissionDate, style: const TextStyle(fontSize: 13)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (rooms.isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    initialValue: rooms.any((r) => '${r['id']}' == _roomId) ? _roomId : null,
                    items: rooms
                        .map((r) => DropdownMenuItem(value: '${r['id']}', child: Text('${r['name']}')))
                        .toList(),
                    onChanged: (v) => setState(() => _roomId = v),
                    decoration: const InputDecoration(labelText: 'Assigned Class / Room'),
                  ),
                  const SizedBox(height: 12),
                ],
                DropdownButtonFormField<String>(
                  initialValue: _statuses.contains(_status) ? _status : 'ACTIVE',
                  items: _statuses.map((st) => DropdownMenuItem(value: st, child: Text(st))).toList(),
                  onChanged: (v) => setState(() => _status = v ?? 'ACTIVE'),
                  decoration: const InputDecoration(labelText: 'Enrollment Status'),
                ),
                const SizedBox(height: 14),
                _chipEditor(
                  title: 'Interests',
                  hint: 'Add interest (e.g. Music, Blocks)',
                  items: _interests,
                  controller: _interestC,
                  onAdd: () {
                    final v = _interestC.text.trim();
                    if (v.isEmpty) return;
                    setState(() {
                      _interests.add(v);
                      _interestC.clear();
                    });
                  },
                  onRemove: (i) => setState(() => _interests.removeAt(i)),
                ),
                const SizedBox(height: 14),
                _chipEditor(
                  title: 'Hobbies',
                  hint: 'Add hobby (e.g. Drawing, Puzzles)',
                  items: _hobbies,
                  controller: _hobbyC,
                  onAdd: () {
                    final v = _hobbyC.text.trim();
                    if (v.isEmpty) return;
                    setState(() {
                      _hobbies.add(v);
                      _hobbyC.clear();
                    });
                  },
                  onRemove: (i) => setState(() => _hobbies.removeAt(i)),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _notesC,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Admin & Care Notes',
                    hintText: 'Favorite activities, comfort routines, learning strengths...',
                  ),
                ),
                const SizedBox(height: 14),
                PillButton(
                  label: _saving ? 'Saving...' : 'Save Details',
                  icon: Icons.save_outlined,
                  onTap: _saving ? null : _saveDetails,
                ),
              ],
            ),
          )
        else if (_tab == 'parents') ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Linked Parents (${parents.length})', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              PillButton(label: '+ Link Parent', small: true, onTap: _linkParent),
            ],
          ),
          const SizedBox(height: 10),
          if (parents.isEmpty)
            const EmptyCard(
              icon: Icons.family_restroom_outlined,
              title: 'No parents linked',
              subtitle: 'Tap + Link Parent to associate a guardian.',
            )
          else
            ...parents.map((p) {
              final pName = '${p['full_name'] ?? 'Parent'}';
              final rel = '${p['relation'] ?? 'Parent'}';
              final phone = '${p['phone'] ?? ''}'.trim();
              final email = '${p['email'] ?? ''}'.trim();
              final gid = '${p['guardianship_id'] ?? ''}';
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                child: GCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: g.surface,
                            child: Text(initials(pName), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: g.primary)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('$pName ($rel)', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                                if (phone.isNotEmpty) Text(phone, style: TextStyle(fontSize: 13, color: g.muted)),
                                if (email.isNotEmpty) Text(email, style: TextStyle(fontSize: 13, color: g.muted)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (gid.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            PillButton(
                              label: 'Enter Portal',
                              icon: Icons.login,
                              small: true,
                              onTap: () => _enterParentPortal(gid),
                            ),
                            const SizedBox(width: 8),
                            TextButton.icon(
                              onPressed: () => _unlinkParent(gid, pName),
                              style: TextButton.styleFrom(foregroundColor: G.allergy),
                              icon: const Icon(Icons.link_off, size: 16),
                              label: const Text('Unlink'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
        ] else ...[
          if (assignedRoom != null) ...[
            Builder(builder: (_) {
              final feeItems = asList(assignedRoom['fee_items']);
              final baseMinor = (assignedRoom['base_fee_minor'] ?? 0) as num;
              return GCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () => setState(() => _feePlanOpen = !_feePlanOpen),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${assignedRoom['name'] ?? roomName} — Monthly Fee Plan',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${fmtMoney((assignedRoom['total_fee_minor'] ?? baseMinor) as num)} / mo',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(width: 4),
                          Icon(_feePlanOpen ? Icons.expand_less : Icons.expand_more, size: 20, color: g.muted),
                        ],
                      ),
                    ),
                    if (_feePlanOpen) ...[
                      const SizedBox(height: 10),
                      Divider(height: 1, color: g.border),
                      const SizedBox(height: 10),
                      if (baseMinor > 0)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(999)),
                                child: Text('TUITION', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: g.primary)),
                              ),
                              const SizedBox(width: 8),
                              const Expanded(child: Text('Base Class Fee', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                              Text(fmtMoney(baseMinor), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      if (feeItems.isEmpty)
                        Text('No subjects or activities added yet.', style: TextStyle(fontSize: 12, color: g.muted))
                      else
                        for (final item in feeItems)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(gradient: G.pillGradient, borderRadius: BorderRadius.circular(999)),
                                  child: Text('${item['category'] ?? 'ACTIVITY'}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white)),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('${item['title'] ?? ''}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                      if ('${item['description'] ?? ''}'.isNotEmpty)
                                        Text('${item['description']}', style: TextStyle(fontSize: 11.5, color: g.muted)),
                                    ],
                                  ),
                                ),
                                Text(fmtMoney((item['amount_minor'] ?? 0) as num), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                    ],
                  ],
                ),
              );
            }),
            const SizedBox(height: 12),
          ],
          GCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Upcoming Bills (${upcomingBills.length})', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                if (upcomingBills.isEmpty)
                  Text('No upcoming bills for $firstName.', style: TextStyle(fontSize: 12.5, color: g.muted))
                else
                  ...upcomingBills.map((inv) {
                    final st = '${inv['status'] ?? 'ISSUED'}'.toUpperCase();
                    final total = (inv['total_minor'] ?? 0) as num;
                    final bal = (inv['balance_minor'] ?? total) as num;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(14)),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${inv['invoice_number'] ?? inv['title'] ?? 'Invoice'}',
                                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                                Text('Due: ${fmtMoney(bal)} · $st', style: TextStyle(fontSize: 12, color: g.muted)),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.share_outlined, size: 20, color: g.primary),
                            tooltip: 'Share via WhatsApp',
                            onPressed: () async {
                              String? shareText;
                              try {
                                final res = await ref
                                    .read(apiProvider)
                                    .post('/billing/students/${widget.studentId}/payment-link', {'send_notification': false});
                                shareText = res['share_text'] as String?;
                              } catch (_) {}
                              if (!context.mounted) return;
                              await showSharePaymentLinkSheet(
                                context,
                                invoice: inv,
                                studentName: name,
                                parents: parents,
                                schoolName: ref.read(authStateProvider).session?.orgName ?? 'Play School',
                                customMessage: shareText,
                              );
                            },
                          ),
                          PillButton(label: 'Collect', small: true, onTap: () => _collectInvoice(inv, name, parents)),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Transaction History (${paidBills.length})', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                if (paidBills.isEmpty)
                  Text('No completed fee transactions yet for $firstName.', style: TextStyle(fontSize: 12.5, color: g.muted))
                else
                  ...paidBills.map((inv) {
                    final total = (inv['total_minor'] ?? 0) as num;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(14)),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text('${inv['invoice_number'] ?? inv['title'] ?? 'Invoice'}',
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                          ),
                          Text('${fmtMoney(total)} · PAID', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: G.success)),
                          IconButton(
                            icon: Icon(Icons.share_outlined, size: 18, color: g.primary),
                            tooltip: 'Share receipt with parents',
                            onPressed: () => showSharePaymentLinkSheet(
                              context,
                              invoice: inv,
                              studentName: name,
                              parents: parents,
                              schoolName: ref.read(authStateProvider).session?.orgName ?? 'Play School',
                              isReceipt: true,
                              paidMinor: total,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
