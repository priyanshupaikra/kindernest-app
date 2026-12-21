import '../../../widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../family_data.dart';

class LearningTab extends ConsumerStatefulWidget {
  const LearningTab({super.key});
  @override
  ConsumerState<LearningTab> createState() => _LearningTabState();
}

class _LearningTabState extends ConsumerState<LearningTab> {
  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  late String _day;

  @override
  void initState() {
    super.initState();
    final wd = DateTime.now().weekday; // 1=Mon..7=Sun
    _day = wd >= 1 && wd <= 6 ? _days[wd - 1] : 'Mon';
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final menu = ref.watch(menuProvider);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(menuProvider);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          menu.when(
            loading: () => const SkeletonLines(),
            error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(menuProvider)),
            data: (d) {
              final allMenus = asList(d['menus']);
              final dayMenus = allMenus.where((m) => '${m['day'] ?? 'Mon'}' == _day).toList();
              final allergens = {
                for (final a in asList(d['child_allergens'])) ...List<String>.from((a['allergens'] as List?) ?? const [])
              };
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('School Weekly Menu', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                if (allergens.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [for (final a in allergens) AllergyBadge(a)]),
                ],
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _days.map((day) {
                      final active = _day == day;
                      final count = allMenus.where((m) => '${m['day'] ?? 'Mon'}' == day).length;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () => setState(() => _day = day),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              gradient: active ? G.pillGradient : null,
                              color: active ? null : g.surfaceAlt,
                              border: active ? null : Border.all(color: g.border),
                            ),
                            child: Text(
                              count > 0 ? '$day $count' : day,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: active ? Colors.white : g.text,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),
                if (dayMenus.isEmpty)
                  EmptyCard(
                    icon: Icons.restaurant_menu_outlined,
                    title: 'No school menu for $_day',
                    subtitle: 'Meals published by the school for $_day will appear here.',
                  )
                else
                  for (final m in dayMenus)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: GCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text('${m['meal'] ?? 'Meal'}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                                ),
                                if ('${m['allergen'] ?? ''}'.trim().isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(color: G.warning.withValues(alpha: .14), borderRadius: BorderRadius.circular(999)),
                                    child: Text(
                                      'Allergen: ${m['allergen']}',
                                      style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: G.warning),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text('${m['items'] ?? ''}', style: TextStyle(fontSize: 13, color: g.muted)),
                          ],
                        ),
                      ),
                    ),
              ]);
            },
          ),
        ],
      ),
    );
  }
}
