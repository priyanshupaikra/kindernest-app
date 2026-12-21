import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/media_gallery.dart';
import '../teacher_data.dart';

/// Teacher "Photos & Videos": classroom gallery with instant class filter pills.
class MediaView extends ConsumerStatefulWidget {
  const MediaView({super.key, required this.onSync});
  final Future<void> Function() onSync;

  @override
  ConsumerState<MediaView> createState() => _MediaViewState();
}

class _MediaViewState extends ConsumerState<MediaView> {
  String? _filterRoomId; // null = All classes

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final rooms = ref.watch(roomsProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);
    if (rooms.isEmpty) {
      return const EmptyCard(icon: Icons.photo_library_outlined, title: 'No room selected');
    }

    // Watch all rooms upfront so switching class filter pills is instant without page reload.
    final feedsByRoom = <String, AsyncValue<List<J>>>{
      for (final r in rooms) '${r['id']}': ref.watch(roomFeedProvider('${r['id']}')),
    };

    final effectiveRooms = _filterRoomId == null
        ? rooms
        : rooms.where((r) => '${r['id']}' == _filterRoomId).toList();
    final targetRooms = effectiveRooms.isEmpty ? rooms : effectiveRooms;

    final items = <GalleryItem>[];
    var loadingAny = false;
    for (final r in targetRooms) {
      final rid = '${r['id']}';
      final rName = '${r['name'] ?? 'Classroom'}';
      final feedAsync = feedsByRoom[rid]!;
      if (feedAsync.isLoading && !feedAsync.hasValue) loadingAny = true;
      final feed = feedAsync.maybeWhen(data: (d) => d, orElse: () => <J>[]);
      for (final a in feed.where((a) => a['photo_url'] != null || a['video_url'] != null).toList().reversed) {
        final d = a['data'] is Map ? Map<String, dynamic>.from(a['data']) : <String, dynamic>{};
        final names = (a['student_names'] as List? ?? const []).cast<String>();
        final isAll = '${d['audience_mode']}' == 'ALL';
        items.add(GalleryItem(
          id: '${a['id']}',
          photoUrl: a['photo_url'] as String?,
          videoUrl: a['video_url'] as String?,
          caption: '${d['notes'] ?? d['title'] ?? ''}',
          author: rName,
          audience: isAll
              ? 'All Class'
              : (names.isEmpty ? 'Tagged' : 'Tagged: ${names.take(2).join(', ')}${names.length > 2 ? ' +${names.length - 2}' : ''}'),
          dateLabel: fmtTime(a['occurred_at']),
        ));
      }
    }

    final activeRoomName = _filterRoomId == null
        ? 'All classrooms gallery'
        : '${targetRooms.first['name'] ?? 'Classroom'} gallery';

    Widget? classFilter;
    if (rooms.length > 1) {
      classFilter = SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final opt in [
              (null, 'All Classes'),
              ...rooms.map((r) => ('${r['id']}', '${r['name'] ?? 'Class'}')),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: GestureDetector(
                  onTap: () => setState(() => _filterRoomId = opt.$1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      gradient: _filterRoomId == opt.$1 ? G.pillGradient : null,
                      color: _filterRoomId == opt.$1 ? null : g.surfaceAlt,
                      border: _filterRoomId == opt.$1 ? null : Border.all(color: g.border),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      opt.$2,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _filterRoomId == opt.$1 ? Colors.white : g.muted,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        for (final r in targetRooms) {
          ref.invalidate(roomFeedProvider('${r['id']}'));
        }
      },
      child: MediaGallery(
        items: items,
        title: 'Photos & Videos',
        subtitle: activeRoomName,
        headerExtra: classFilter,
        emptyMessage: loadingAny ? 'Loading classroom photos & videos...' : 'No classroom photos or videos yet.',
      ),
    );
  }
}
