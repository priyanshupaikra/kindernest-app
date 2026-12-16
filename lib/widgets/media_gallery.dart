import 'skeleton.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../core/theme.dart';

/// Opens the full-screen viewer (photo zoom / inline video player) at [index].
void showMediaViewer(BuildContext context, List<GalleryItem> list, int index) {
  showGeneralDialog(
    context: context,
    barrierColor: Colors.black.withValues(alpha: .85),
    barrierDismissible: true,
    barrierLabel: 'Close',
    pageBuilder: (_, __, ___) => _Lightbox(list: list, start: index),
  );
}

class GalleryItem {
  GalleryItem({required this.id, this.photoUrl, this.videoUrl, this.caption, this.author, this.audience, this.dateLabel});
  final String id;
  final String? photoUrl, videoUrl, caption, author, audience, dateLabel;
}

/// Port of the web MediaMasonryGallery: title/subtitle, All/Photos/Videos pills, Upload,
/// two-column masonry grids with caption + author · date, and a lightbox with
/// prev/next, counter, swipe and an inline video player.
class MediaGallery extends StatefulWidget {
  const MediaGallery({
    super.key,
    required this.items,
    this.title = 'Photos & Videos',
    this.subtitle,
    this.emptyMessage = 'No photos or videos shared yet.',
    this.query = '',
    this.onUpload,
    this.uploading = false,
  });
  final List<GalleryItem> items;
  final String title, emptyMessage, query;
  final String? subtitle;
  final VoidCallback? onUpload;
  final bool uploading;

  @override
  State<MediaGallery> createState() => _MediaGalleryState();
}

class _MediaGalleryState extends State<MediaGallery> {
  String _filter = 'ALL';

  bool _match(GalleryItem i) {
    final q = widget.query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return (i.caption ?? '').toLowerCase().contains(q) || (i.author ?? '').toLowerCase().contains(q) || (i.audience ?? '').toLowerCase().contains(q);
  }

  void _open(List<GalleryItem> list, int index) {
    showGeneralDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .85),
      barrierDismissible: true,
      barrierLabel: 'Close',
      pageBuilder: (_, __, ___) => _Lightbox(list: list, start: index),
    );
  }

  Widget _grid(List<GalleryItem> list) {
    final g = context.g;
    final cols = [<int>[], <int>[]];
    for (var i = 0; i < list.length; i++) {
      cols[i % 2].add(i);
    }
    Widget tile(int idx) {
      final it = list[idx];
      final isVideo = it.videoUrl != null;
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GestureDetector(
            onTap: () => _open(list, idx),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                color: g.surfaceAlt,
                child: isVideo
                    ? AspectRatio(
                        aspectRatio: 4 / 5,
                        child: Stack(fit: StackFit.expand, children: [
                          Container(color: Colors.black87, child: const Center(child: Icon(Icons.play_circle_outline, size: 44, color: Colors.white70))),
                          Positioned(
                            left: 10,
                            top: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(color: Colors.black.withValues(alpha: .7), borderRadius: BorderRadius.circular(999)),
                              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                                Icon(Icons.play_arrow, size: 13, color: Colors.white),
                                SizedBox(width: 2),
                                Text('Video', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.white)),
                              ]),
                            ),
                          ),
                        ]),
                      )
                    : CachedNetworkImage(
                        imageUrl: it.photoUrl!,
                        width: double.infinity,
                        fit: BoxFit.fitWidth,
                        placeholder: (_, __) => const AspectRatio(aspectRatio: 1, child: Shimmer(child: SkBox(radius: 0, height: 150))),
                        errorWidget: (_, __, ___) => const AspectRatio(aspectRatio: 1, child: Icon(Icons.broken_image_outlined)),
                      ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if ((it.caption ?? '').isNotEmpty) Text(it.caption!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                  if (it.author != null || it.dateLabel != null)
                    Text([it.author, it.dateLabel].whereType<String>().where((s) => s.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, color: g.muted)),
                ]),
              ),
              GestureDetector(onTap: () => _open(list, idx), child: Padding(padding: const EdgeInsets.all(4), child: Icon(Icons.more_horiz, size: 16, color: g.muted))),
            ]),
          ),
        ]),
      );
    }

    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var c = 0; c < 2; c++) ...[
        if (c == 1) const SizedBox(width: 12),
        Expanded(child: Column(children: [for (final i in cols[c]) tile(i)])),
      ],
    ]);
  }

  Widget _empty(IconData icon, String text) {
    final g = context.g;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(color: g.surfaceAlt, border: Border.all(color: g.border), borderRadius: BorderRadius.circular(24)),
      child: Column(children: [
        Icon(icon, size: 32, color: g.muted.withValues(alpha: .6)),
        const SizedBox(height: 8),
        Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: g.muted)),
      ]),
    );
  }

  Widget _section(IconData icon, String label, List<GalleryItem> list) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 17, color: context.g.primary),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 12),
        _grid(list),
      ]);

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final photos = widget.items.where((i) => i.photoUrl != null && _match(i)).toList();
    final videos = widget.items.where((i) => i.videoUrl != null && _match(i)).toList();
    final total = photos.length + videos.length;

    Widget pill(String id, String label, IconData icon) => GestureDetector(
          onTap: () => setState(() => _filter = id),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              gradient: _filter == id ? G.pillGradient : null,
              color: _filter == id ? null : g.surface,
              border: _filter == id ? null : Border.all(color: g.border),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 15, color: _filter == id ? Colors.white : g.muted),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _filter == id ? Colors.white : g.muted)),
            ]),
          ),
        );

    return ListView(children: [
      Text(widget.title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w400)),
      if (widget.subtitle != null) Text(widget.subtitle!, style: TextStyle(fontSize: 12, color: g.muted)),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        pill('ALL', 'All ($total)', Icons.photo_library_outlined),
        pill('PHOTOS', 'Photos (${photos.length})', Icons.photo_camera_outlined),
        pill('VIDEOS', 'Videos (${videos.length})', Icons.videocam_outlined),
        if (widget.onUpload != null)
          GestureDetector(
            onTap: widget.uploading ? null : widget.onUpload,
            child: Opacity(
              opacity: widget.uploading ? .6 : 1,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(gradient: G.pillGradient, borderRadius: BorderRadius.circular(999)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.add_a_photo_outlined, size: 16, color: Colors.white),
                  const SizedBox(width: 6),
                  Text(widget.uploading ? 'Uploading…' : 'Upload', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white)),
                ]),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 20),
      if (_filter == 'PHOTOS')
        photos.isEmpty ? _empty(Icons.photo_camera_outlined, 'No photos shared yet.') : _grid(photos)
      else if (_filter == 'VIDEOS')
        videos.isEmpty ? _empty(Icons.videocam_outlined, 'No videos shared yet.') : _grid(videos)
      else if (total == 0)
        _empty(Icons.photo_library_outlined, widget.emptyMessage)
      else ...[
        if (photos.isNotEmpty) _section(Icons.photo_camera_outlined, 'Photos (${photos.length})', photos),
        if (photos.isNotEmpty && videos.isNotEmpty) const SizedBox(height: 14),
        if (videos.isNotEmpty) _section(Icons.videocam_outlined, 'Videos (${videos.length})', videos),
      ],
    ]);
  }
}

class _Lightbox extends StatefulWidget {
  const _Lightbox({required this.list, required this.start});
  final List<GalleryItem> list;
  final int start;
  @override
  State<_Lightbox> createState() => _LightboxState();
}

class _LightboxState extends State<_Lightbox> {
  late int _i = widget.start;
  VideoPlayerController? _vc;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  void _prepare() {
    _vc?.dispose();
    _vc = null;
    final it = widget.list[_i];
    if (it.videoUrl != null) {
      final c = VideoPlayerController.networkUrl(Uri.parse(it.videoUrl!));
      _vc = c;
      c.initialize().then((_) {
        if (mounted && _vc == c) {
          c.play();
          setState(() {});
        }
      });
    }
  }

  @override
  void dispose() {
    _vc?.dispose();
    super.dispose();
  }

  void _go(int d) {
    final n = widget.list.length;
    if (n <= 1) return;
    setState(() => _i = (_i + d + n) % n);
    _prepare();
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final it = widget.list[_i];
    final n = widget.list.length;
    final vc = _vc;
    return SafeArea(
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: GestureDetector(
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v < -200) _go(1);
              if (v > 200) _go(-1);
            },
            child: Container(
              margin: const EdgeInsets.all(8),
              clipBehavior: Clip.antiAlias,
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .9),
              decoration: BoxDecoration(color: g.elevated, borderRadius: BorderRadius.circular(24)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                  child: Stack(alignment: Alignment.center, children: [
                    Container(
                      color: Colors.black,
                      width: double.infinity,
                      constraints: BoxConstraints(minHeight: 260, maxHeight: MediaQuery.of(context).size.height * .66),
                      child: it.videoUrl != null
                          ? (vc != null && vc.value.isInitialized
                              ? Stack(alignment: Alignment.bottomCenter, children: [
                                  Center(child: AspectRatio(aspectRatio: vc.value.aspectRatio, child: VideoPlayer(vc))),
                                  VideoProgressIndicator(vc, allowScrubbing: true),
                                  Positioned.fill(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.translucent,
                                      onTap: () => setState(() => vc.value.isPlaying ? vc.pause() : vc.play()),
                                      child: Center(child: AnimatedOpacity(opacity: vc.value.isPlaying ? 0 : 1, duration: const Duration(milliseconds: 150), child: const Icon(Icons.play_circle_fill, size: 56, color: Colors.white70))),
                                    ),
                                  ),
                                ])
                              : const Center(child: CircularProgressIndicator()))
                          : InteractiveViewer(child: CachedNetworkImage(imageUrl: it.photoUrl!, fit: BoxFit.contain)),
                    ),
                    if (n > 1) ...[
                      Positioned(left: 10, child: _RoundBtn(Icons.chevron_left, () => _go(-1))),
                      Positioned(right: 10, child: _RoundBtn(Icons.chevron_right, () => _go(1))),
                      Positioned(
                        left: 12,
                        top: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: .65), borderRadius: BorderRadius.circular(999)),
                          child: Text('${_i + 1} / $n', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white, fontFamily: 'monospace')),
                        ),
                      ),
                    ],
                    Positioned(right: 12, top: 12, child: _RoundBtn(Icons.close, () => Navigator.pop(context), size: 36)),
                  ]),
                ),
                if ((it.caption ?? '').isNotEmpty || it.author != null || it.audience != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    decoration: BoxDecoration(border: Border(top: BorderSide(color: g.border))),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          if ((it.caption ?? '').isNotEmpty) Text(it.caption!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          Text([it.author, it.dateLabel].whereType<String>().where((s) => s.isNotEmpty).join(' · '), style: TextStyle(fontSize: 12, color: g.muted)),
                        ]),
                      ),
                      if (it.audience != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(999)),
                          child: Text(it.audience!, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                        ),
                    ]),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundBtn extends StatelessWidget {
  const _RoundBtn(this.icon, this.onTap, {this.size = 40});
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(width: size, height: size, decoration: BoxDecoration(color: Colors.black.withValues(alpha: .6), shape: BoxShape.circle), child: Icon(icon, size: size * .55, color: Colors.white)),
      );
}
