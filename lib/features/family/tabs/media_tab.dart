import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../widgets/skeleton.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/media_gallery.dart';
import '../family_data.dart';

class MediaTab extends ConsumerWidget {
  const MediaTab({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.g;
    return AsyncBody<List<J>>(
      value: ref.watch(galleryProvider),
      skeleton: const SkeletonGrid(),
      onRetry: () => ref.invalidate(galleryProvider),
      builder: (items) => RefreshIndicator(
        onRefresh: () async => ref.invalidate(galleryProvider),
        child: ListView(children: [
          const HeroBanner(title: 'Photos & Videos', subtitle: 'Moments shared by your child\'s teachers'),
          const SizedBox(height: 14),
          if (items.isEmpty)
            const EmptyCard(icon: Icons.photo_library_outlined, title: 'No photos yet', subtitle: 'Shared classroom photos will appear here.')
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 8, crossAxisSpacing: 8),
              itemBuilder: (_, i) {
                final it = items[i];
                final isVideo = it['kind'] == 'VIDEO';
                return GestureDetector(
                  onTap: () => showMediaViewer(
                    context,
                    [
                      for (final x in items)
                        GalleryItem(
                          id: '${x['id']}',
                          photoUrl: x['kind'] == 'VIDEO' ? null : '${x['signed_url']}',
                          videoUrl: x['kind'] == 'VIDEO' ? '${x['signed_url']}' : null,
                        ),
                    ],
                    i,
                  ),
                  child: Container(
                    decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: g.border)),
                    clipBehavior: Clip.antiAlias,
                    child: isVideo
                        ? Center(child: Icon(Icons.play_circle_fill, size: 44, color: g.primary))
                        : CachedNetworkImage(imageUrl: '${it['signed_url']}', fit: BoxFit.cover, errorWidget: (_, __, ___) => Icon(Icons.broken_image_outlined, color: g.muted)),
                  ),
                );
              },
            ),
        ]),
      ),
    );
  }
}
