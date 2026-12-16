import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/api.dart';
import '../../../core/format.dart';
import '../../../core/media_upload.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/media_gallery.dart';
import '../teacher_data.dart';

/// Web teacher "Photos & Videos": the classroom gallery for the active room.
class MediaView extends ConsumerStatefulWidget {
  const MediaView({super.key, required this.onSync});
  final Future<void> Function() onSync;
  @override
  ConsumerState<MediaView> createState() => _MediaViewState();
}

class _MediaViewState extends ConsumerState<MediaView> {
  bool _busy = false;

  String? _roomId() {
    final rooms = ref.read(roomsProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);
    return ref.read(activeRoomIdProvider) ?? (rooms.isEmpty ? null : rooms.first['id'] as String);
  }

  Future<void> _upload() async {
    final roomId = _roomId();
    if (roomId == null) return;
    final g = context.g;
    final kind = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: g.elevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.all(16), child: Text('Share with class', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          ListTile(leading: Icon(Icons.photo_camera_outlined, color: g.primary), title: const Text('Photo'), onTap: () => Navigator.pop(ctx, 'photo')),
          ListTile(leading: Icon(Icons.videocam_outlined, color: g.primary), title: const Text('Video'), onTap: () => Navigator.pop(ctx, 'video')),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (kind == null) return;
    final picker = ImagePicker();
    final x = kind == 'video' ? await picker.pickVideo(source: ImageSource.gallery) : await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (x == null || !mounted) return;
    final caption = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Share with class'),
        content: TextField(controller: caption, decoration: const InputDecoration(hintText: 'Caption (optional)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Share')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    final api = ref.read(apiProvider);
    try {
      final roster = await ref.read(rosterProvider(roomId).future);
      final up = await uploadPicked(api, x);
      final isVideo = kind == 'video';
      await api.post('/activities/batch', {
        'student_ids': [for (final s in roster) s['student_id']],
        'room_id': roomId,
        'type': 'PHOTO',
        'media_ids': [up.mediaId],
        'visibility': 'FAMILY',
        'data': {
          'title': isVideo ? 'Classroom Video Shared' : 'Classroom Photo Shared',
          'notes': caption.text.trim().isEmpty ? (isVideo ? 'Classroom Video Shared' : 'Classroom Photo Shared') : caption.text.trim(),
          'audience_mode': 'ALL',
          if (isVideo) 'video_url': up.signedUrl else 'photo_url': up.signedUrl,
        },
      });
      ref.invalidate(roomFeedProvider(roomId));
      if (mounted) toast(context, 'Shared with the class.');
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (_) {
      if (mounted) toast(context, 'Upload failed. Please try again.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rooms = ref.watch(roomsProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);
    final roomId = ref.watch(activeRoomIdProvider) ?? (rooms.isEmpty ? null : rooms.first['id'] as String);
    if (roomId == null) return const EmptyCard(icon: Icons.photo_library_outlined, title: 'No room selected');
    final roomName = '${rooms.where((r) => r['id'] == roomId).firstOrNull?['name'] ?? ''}';
    final q = ref.watch(teacherSearchProvider);

    return AsyncBody<List<J>>(
      value: ref.watch(roomFeedProvider(roomId)),
      onRetry: () => ref.invalidate(roomFeedProvider(roomId)),
      builder: (all) {
        final items = <GalleryItem>[
          for (final a in all.where((a) => a['photo_url'] != null || a['video_url'] != null).toList().reversed)
            () {
              final d = a['data'] is Map ? Map<String, dynamic>.from(a['data']) : <String, dynamic>{};
              final names = (a['student_names'] as List? ?? const []).cast<String>();
              final isAll = '${d['audience_mode']}' == 'ALL';
              return GalleryItem(
                id: '${a['id']}',
                photoUrl: a['photo_url'] as String?,
                videoUrl: a['video_url'] as String?,
                caption: '${d['notes'] ?? d['title'] ?? ''}',
                author: roomName.isEmpty ? 'Classroom' : roomName,
                audience: isAll ? 'All Class' : (names.isEmpty ? 'Tagged' : 'Tagged: ${names.take(2).join(', ')}${names.length > 2 ? ' +${names.length - 2}' : ''}'),
                dateLabel: fmtTime(a['occurred_at']),
              );
            }(),
        ];
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(roomFeedProvider(roomId)),
          child: MediaGallery(
            items: items,
            title: 'Photos & Videos',
            subtitle: roomName.isNotEmpty ? '$roomName classroom gallery' : 'Classroom photo & video gallery',
            emptyMessage: 'No classroom photos or videos yet. Click Upload to share one!',
            query: q,
            uploading: _busy,
            onUpload: _upload,
          ),
        );
      },
    );
  }
}
