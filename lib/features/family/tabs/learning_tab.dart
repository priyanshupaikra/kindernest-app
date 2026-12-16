import '../../../widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../family_data.dart';

class LearningTab extends ConsumerWidget {
  const LearningTab({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.g;
    final menu = ref.watch(menuProvider);
    final learn = ref.watch(learningProvider);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(menuProvider);
        ref.invalidate(learningProvider);
      },
      child: ListView(children: [
        const HeroBanner(compact: true, title: 'Menu & Weekly Plan'),
        const SizedBox(height: 14),
        menu.when(
          loading: () => const SkeletonLines(),
          error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(menuProvider)),
          data: (d) {
            final m = d['menu'] is Map ? Map<String, dynamic>.from(d['menu']) : <String, dynamic>{};
            final allergens = {
              for (final a in asList(d['child_allergens'])) ...List<String>.from((a['allergens'] as List?) ?? const [])
            };
            return GCard(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text("Today's Menu", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                if (allergens.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [for (final a in allergens) AllergyBadge(a)]),
                ],
                const SizedBox(height: 10),
                for (final k in const ['breakfast', 'lunch', 'snack'])
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(16)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${k[0].toUpperCase()}${k.substring(1)}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: g.primary)),
                      const SizedBox(height: 2),
                      Text(((m[k] as List?) ?? const []).isEmpty ? 'Not published' : ((m[k] as List).map((e) => e is Map ? e['name'] ?? e['title'] ?? '$e' : '$e')).join(', '), style: const TextStyle(fontSize: 13)),
                    ]),
                  ),
              ]),
            );
          },
        ),
        const SizedBox(height: 12),
        GCard(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Learning This Week', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            learn.when(
              loading: () => const SkeletonLines(),
              error: (e, _) => ErrorView(error: e),
              data: (l) => l.isEmpty
                  ? Text('No milestones logged yet.', style: TextStyle(fontSize: 12, color: g.muted))
                  : Column(children: [
                      for (final it in l)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(16)),
                          child: Row(children: [
                            const Icon(Icons.emoji_events_outlined, color: G.warning),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('${(it['data'] is Map ? it['data']['title'] : null) ?? 'Milestone'}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                Text('${(it['data'] is Map ? it['data']['domain'] : null) ?? ''}  ${fmtDate(it['occurredAt'])}', style: TextStyle(fontSize: 11, color: g.muted)),
                              ]),
                            ),
                          ]),
                        ),
                    ]),
            ),
          ]),
        ),
      ]),
    );
  }
}
