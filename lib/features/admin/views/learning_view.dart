import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

class AdminLearningView extends ConsumerWidget {
  const AdminLearningView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.g;
    final q = ref.watch(adminSearchProvider).trim().toLowerCase();
    final learningAsync = ref.watch(adminLearningProvider);

    return AsyncBody<List<J>>(
      value: learningAsync,
      skeleton: const SkeletonList(),
      onRetry: () => ref.invalidate(adminLearningProvider),
      builder: (all) {
        final list = all.where((item) {
          if (q.isEmpty) return true;
          return '${item['student_name']} ${item['room_name']} ${item['teacher_name']} ${item['type']}'
              .toLowerCase()
              .contains(q);
        }).toList();

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminLearningProvider);
            await ref.read(adminLearningProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('Learning & Activities', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text('What teachers are teaching students in class.', style: TextStyle(fontSize: 12, color: g.muted)),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const EmptyCard(
                  icon: Icons.menu_book_outlined,
                  title: 'No learning logs yet',
                  subtitle: 'Activities and lessons logged by teachers will appear here.',
                )
              else
                ...list.map((item) {
                  final data = (item['data'] as Map?) ?? {};
                  final title = data['title'] ?? data['subject'] ?? data['topic'] ?? '${item['type']}';
                  final note = data['notes'] ?? data['note'] ?? data['description'] ?? '';
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: g.surfaceAlt,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: g.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text('$title', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                            ),
                            Text(fmtDate(item['occurred_at']), style: TextStyle(fontSize: 11, color: g.muted)),
                          ],
                        ),
                        if ('$note'.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text('$note', style: TextStyle(fontSize: 12, color: g.muted)),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          '${item['student_name']} · ${item['room_name']} · Taught by ${item['teacher_name']}',
                          style: TextStyle(fontSize: 11, color: g.muted),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}
