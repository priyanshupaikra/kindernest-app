import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/format.dart';
import '../../../widgets/common.dart';
import '../../../widgets/media_gallery.dart';
import '../../../widgets/skeleton.dart';
import '../family_data.dart';

class MediaTab extends ConsumerWidget {
  const MediaTab({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncBody<List<J>>(
      value: ref.watch(galleryProvider),
      skeleton: const SkeletonGrid(),
      onRetry: () => ref.invalidate(galleryProvider),
      builder: (items) {
        final galleryItems = [
          for (final x in items)
            GalleryItem(
              id: '${x['id']}',
              photoUrl: x['kind'] == 'VIDEO' ? null : '${x['signed_url']}',
              videoUrl: x['kind'] == 'VIDEO' ? '${x['signed_url']}' : null,
              caption: '${x['caption'] ?? x['title'] ?? ''}',
              author: '${x['room_name'] ?? 'Classroom'}',
              dateLabel: fmtDate(x['created_at']),
            ),
        ];
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(galleryProvider),
          child: MediaGallery(
            items: galleryItems,
            title: 'Photos & Videos',
            subtitle: "Moments shared from your child's classroom.",
            emptyMessage: 'No photos or videos shared yet.',
          ),
        );
      },
    );
  }
}
