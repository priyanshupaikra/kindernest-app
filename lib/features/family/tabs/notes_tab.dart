import '../../../widgets/skeleton.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers.dart';
import '../../../widgets/common.dart';
import '../family_data.dart';
import '../family_style.dart';

/// "Parent Notes": allergies (non-dismissible red badges), conditions,
/// and custom cards parents can add, populate with any items, or remove.
/// Persisted in the allergy record's medical_notes JSON.
class NotesTab extends ConsumerStatefulWidget {
  const NotesTab({super.key, required this.child});
  final J? child;
  @override
  ConsumerState<NotesTab> createState() => _NotesTabState();
}

class _CustomCard {
  _CustomCard({required this.title, required this.items});
  final String title;
  final List<String> items;
  Map<String, dynamic> toJson() => {'title': title, 'items': items};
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

  ({String note, List<String> diseases, List<_CustomCard> cards}) _parse(List<J> rows) {
    final raw = rows.map((r) => _decode(r['medicalNotes'] ?? r['medical_notes'])).where((t) => t.isNotEmpty).firstOrNull ?? '';
    if (raw.isEmpty) return (note: '', diseases: <String>[], cards: <_CustomCard>[]);
    try {
      final j = jsonDecode(raw);
      if (j is Map) {
        final diseases = j['diseases'] is List ? List<String>.from(j['diseases']) : <String>[];
        final cards = <_CustomCard>[];
        if (j['cards'] is List) {
          for (final c in j['cards'] as List) {
            if (c is Map && '${c['title'] ?? ''}'.trim().isNotEmpty) {
              cards.add(_CustomCard(
                title: '${c['title']}'.trim(),
                items: c['items'] is List ? List<String>.from(c['items']) : <String>[],
              ));
            }
          }
        }
        return (note: '${j['note'] ?? ''}', diseases: diseases, cards: cards);
      }
    } catch (_) {}
    return (note: raw, diseases: <String>[], cards: <_CustomCard>[]);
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

  Future<void> _save(
    String sid,
    List<String> allergens,
    String note,
    List<String> diseases,
    List<_CustomCard> cards,
    String okMsg,
  ) async {
    try {
      await ref.read(apiProvider).dio.put('/family/students/$sid/allergies', data: {
        'allergens': allergens,
        'medical_notes': jsonEncode({
          'note': note,
          'diseases': diseases,
          'cards': cards.map((c) => c.toJson()).toList(),
        }),
      });
      ref.invalidate(allergiesProvider(sid));
      ref.invalidate(childrenProvider);
      if (mounted) toast(context, okMsg);
    } catch (_) {
      if (mounted) toast(context, 'Could not save. Please try again.', error: true);
    }
  }

  Widget _section(String title, VoidCallback onAdd, Widget content, {VoidCallback? onDelete}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: KCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(title, style: K.h2())),
            KButton('Add', expand: false, small: true, outline: true, onTap: onAdd),
            if (onDelete != null) ...[
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20, color: Color(0xFFDC2626)),
                onPressed: onDelete,
                tooltip: 'Remove card',
              ),
            ],
          ]),
          const SizedBox(height: 14),
          content,
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sid = widget.child?['student_id'] as String?;
    if (sid == null) return const EmptyCard(icon: Icons.child_care, title: 'No linked child');
    final all = ref.watch(allergiesProvider(sid));
    final rows = all.maybeWhen(data: (l) => l, orElse: () => <J>[]);
    final list = [for (final a in rows) ...List<String>.from((a['allergens'] as List?) ?? const [])];
    final med = _parse(rows);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: KButton(
            '+ Add card',
            expand: false,
            small: true,
            onTap: () async {
              final title = await _ask('New Card', 'Card title (e.g. Comfort Needs, Food Likes)');
              if (title == null || title.isEmpty) return;
              final next = [...med.cards, _CustomCard(title: title, items: [])];
              await _save(sid, list, med.note, med.diseases, next, 'Card added.');
            },
          ),
        ),
        const SizedBox(height: 12),
        _section(
          'Allergies',
          () async {
            final v = await _ask('Add allergy', 'e.g. Peanuts');
            if (v == null || v.isEmpty || list.contains(v)) return;
            await _save(sid, [...list, v], med.note, med.diseases, med.cards, 'Allergies updated.');
          },
          all.isLoading
              ? const SkeletonLines(lines: 2)
              : list.isEmpty
                  ? Text('None recorded', style: K.body())
                  : Wrap(spacing: 6, runSpacing: 6, children: [for (final a in list) AllergyBadge(a, prefix: '')]),
        ),
        _section(
          'Conditions',
          () async {
            final v = await _ask('Add condition', 'e.g. Asthma');
            if (v == null || v.isEmpty || med.diseases.contains(v)) return;
            await _save(sid, list, med.note, [...med.diseases, v], med.cards, 'Conditions updated.');
          },
          med.diseases.isEmpty
              ? Text('None recorded', style: K.body())
              : Wrap(spacing: 8, runSpacing: 8, children: [for (final d in med.diseases) KTag(d)]),
        ),
        for (var i = 0; i < med.cards.length; i++)
          _section(
            med.cards[i].title,
            () async {
              final v = await _ask('Add to ${med.cards[i].title}', 'Type anything...');
              if (v == null || v.isEmpty) return;
              final updated = [
                for (var j = 0; j < med.cards.length; j++)
                  j == i
                      ? _CustomCard(title: med.cards[j].title, items: [...med.cards[j].items, v])
                      : med.cards[j],
              ];
              await _save(sid, list, med.note, med.diseases, updated, 'Updated ${med.cards[i].title}.');
            },
            med.cards[i].items.isEmpty
                ? Text('None recorded', style: K.body())
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var k = 0; k < med.cards[i].items.length; k++)
                        InputChip(
                          label: Text(med.cards[i].items[k]),
                          onDeleted: () async {
                            final updated = [
                              for (var j = 0; j < med.cards.length; j++)
                                j == i
                                    ? _CustomCard(
                                        title: med.cards[j].title,
                                        items: [
                                          for (var m = 0; m < med.cards[j].items.length; m++)
                                            if (m != k) med.cards[j].items[m],
                                        ],
                                      )
                                    : med.cards[j],
                            ];
                            await _save(sid, list, med.note, med.diseases, updated, 'Item removed.');
                          },
                        ),
                    ],
                  ),
            onDelete: () async {
              final updated = [
                for (var j = 0; j < med.cards.length; j++)
                  if (j != i) med.cards[j],
              ];
              await _save(sid, list, med.note, med.diseases, updated, 'Card removed.');
            },
          ),
      ],
    );
  }
}
