import '../../../widgets/skeleton.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../family_data.dart';

/// "Parent Notes": allergies (non-dismissible red badges) and diseases/conditions.
/// Each section has a "+" button that opens an add dialog.
/// Diseases are stored in the allergy record's medical_notes as JSON
/// {"note": <original text>, "diseases": [...]} so existing notes are preserved.
class NotesTab extends ConsumerStatefulWidget {
  const NotesTab({super.key, required this.child});
  final J? child;
  @override
  ConsumerState<NotesTab> createState() => _NotesTabState();
}

class _NotesTabState extends ConsumerState<NotesTab> {
  String _decode(dynamic v) {
    if (v == null) return '';
    if (v is String) return v;
    if (v is Map && v['data'] is List) {
      try {
        return utf8.decode(List<int>.from(v['data']));
      } catch (_) {}
    }
    return '';
  }

  ({String note, List<String> diseases}) _parse(List<J> rows) {
    final raw = rows.map((r) => _decode(r['medicalNotes'] ?? r['medical_notes'])).where((t) => t.isNotEmpty).firstOrNull ?? '';
    if (raw.isEmpty) return (note: '', diseases: <String>[]);
    try {
      final j = jsonDecode(raw);
      if (j is Map && j['diseases'] is List) {
        return (note: '${j['note'] ?? ''}', diseases: List<String>.from(j['diseases']));
      }
    } catch (_) {}
    return (note: raw, diseases: <String>[]);
  }

  Future<String?> _ask(String title, String hint) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(hintText: hint)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Add')),
        ],
      ),
    );
  }

  Future<void> _save(String sid, List<String> allergens, String note, List<String> diseases, String okMsg) async {
    try {
      await ref.read(apiProvider).dio.put('/family/students/$sid/allergies', data: {
        'allergens': allergens,
        'medical_notes': jsonEncode({'note': note, 'diseases': diseases}),
      });
      ref.invalidate(allergiesProvider(sid));
      ref.invalidate(childrenProvider);
      if (mounted) toast(context, okMsg);
    } catch (_) {
      if (mounted) toast(context, 'Could not save. Please try again.', error: true);
    }
  }

  Widget _section(String title, VoidCallback onAdd, Widget content) {
    final g = context.g;
    return GCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
          GestureDetector(
            onTap: onAdd,
            child: Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(gradient: G.pillGradient, shape: BoxShape.circle),
              child: Icon(Icons.add, size: 18, color: g.dark ? Colors.white : Colors.white),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        content,
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final sid = widget.child?['student_id'] as String?;
    if (sid == null) return const EmptyCard(icon: Icons.child_care, title: 'No linked child');
    final all = ref.watch(allergiesProvider(sid));
    final rows = all.maybeWhen(data: (l) => l, orElse: () => <J>[]);
    final list = [for (final a in rows) ...List<String>.from((a['allergens'] as List?) ?? const [])];
    final med = _parse(rows);

    return ListView(children: [
      const HeroBanner(compact: true, title: 'Parent Notes'),
      const SizedBox(height: 14),
      _section(
        'Allergies',
        () async {
          final v = await _ask('Add allergy', 'e.g. Peanuts');
          if (v == null || v.isEmpty || list.contains(v)) return;
          await _save(sid, [...list, v], med.note, med.diseases, 'Allergies updated.');
        },
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (all.isLoading) const SkeletonLines(lines: 2),
          if (list.isEmpty && !all.isLoading) Text('No allergies recorded.', style: TextStyle(fontSize: 12, color: g.muted)),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final a in list) AllergyBadge(a, prefix: '')]),
        ]),
      ),
      const SizedBox(height: 12),
      _section(
        'Diseases',
        () async {
          final v = await _ask('Add disease', 'e.g. Asthma');
          if (v == null || v.isEmpty || med.diseases.contains(v)) return;
          await _save(sid, list, med.note, [...med.diseases, v], 'Diseases updated.');
        },
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (med.diseases.isEmpty && !all.isLoading) Text('No diseases recorded.', style: TextStyle(fontSize: 12, color: g.muted)),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final d in med.diseases)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: g.hover, borderRadius: BorderRadius.circular(999), border: Border.all(color: g.border)),
                child: Text(d, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: g.primary)),
              ),
          ]),
        ]),
      ),
    ]);
  }
}
