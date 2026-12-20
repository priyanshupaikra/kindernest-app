import '../../../widgets/skeleton.dart';
import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/media_gallery.dart';
import '../family_data.dart';
import '../family_shell.dart';

class _Entry {
  _Entry({
    required this.id,
    required this.category,
    required this.title,
    required this.detail,
    required this.teacher,
    required this.sortMs,
    required this.time,
    required this.date,
    this.photo,
    this.video,
    this.pinnedUntil,
    this.deletedBy,
    this.edited = false,
    this.inOut,
    this.milestone = false,
  });
  final String id, category, title, detail, teacher, time, date;
  final int sortMs;
  final String? photo, video, pinnedUntil, deletedBy, inOut;
  final bool edited, milestone;
}

class FeedTab extends ConsumerStatefulWidget {
  const FeedTab({super.key, required this.child});
  final J? child;
  @override
  ConsumerState<FeedTab> createState() => _FeedTabState();
}

class _FeedTabState extends ConsumerState<FeedTab> {
  String _filter = 'ALL';
  Timer? _t;
  final _scroll = ScrollController();
  int _count = -1;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 10), (_) => ref.invalidate(feedProvider));
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  String _t12(dynamic iso) => fmtTime(iso);
  String _d(dynamic iso) {
    final d = DateTime.tryParse('$iso')?.toLocal();
    return d == null ? '' : '${const ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'][d.month - 1]} ${d.day}, ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final feed = ref.watch(feedProvider);
    final search = ref.watch(familySearchProvider).trim().toLowerCase();
    final child = widget.child;

    final att = feed.maybeWhen(data: (d) => asList(d['attendance_events']), orElse: () => <J>[]);
    final latest = att.isNotEmpty && DateTime.now().difference(DateTime.tryParse('${att.first['occurred_at']}') ?? DateTime(2000)).inHours < 24 ? att.first : null;
    final st = child?['status'];
    final type = latest?['event_type'] ?? ((st == 'CHECK_IN' || st == 'TRANSFER_IN') ? 'CHECK_IN' : st == 'CHECK_OUT' ? 'CHECK_OUT' : null);
    final time = latest?['occurred_at'] ?? child?['since'];
    final dot = type == 'CHECK_IN' ? const Color(0xFF10B981) : type == 'CHECK_OUT' ? const Color(0xFFF59E0B) : const Color(0xFF94A3B8);
    final statusText = type == 'CHECK_IN'
        ? 'Checked In${time != null ? ' · ${_t12(time)}' : ''}'
        : type == 'CHECK_OUT'
            ? 'Checked Out${time != null ? ' · ${_t12(time)}' : ''}'
            : feed.isLoading ? 'Checking status...' : 'Not Checked In';

    return Column(children: [
      HeroBanner(
        rounded: false,
        title: 'Class Interaction & Timeline',
        trailing: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(color: g.elevated, borderRadius: BorderRadius.circular(999), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .05), blurRadius: 2, offset: const Offset(0, 1))]),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              StatusDot(dot),
              const SizedBox(width: 6),
              Text(statusText, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ),
          PillButton(label: 'Message Teacher', icon: Icons.forum_outlined, small: true, onTap: () => ref.read(familyTabProvider.notifier).state = 'chat'),
        ]),
      ),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(color: g.elevated, border: Border(bottom: BorderSide(color: g.border))),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          FilterPill(label: 'All Updates', icon: Icons.timeline, active: _filter == 'ALL', onTap: () => setState(() => _filter = 'ALL')),
          FilterPill(label: 'Photos', icon: Icons.photo_camera_outlined, active: _filter == 'PHOTOS', onTap: () => setState(() => _filter = 'PHOTOS')),
          FilterPill(label: 'Videos', icon: Icons.videocam_outlined, active: _filter == 'VIDEOS', onTap: () => setState(() => _filter = 'VIDEOS')),
        ]),
      ),
      Expanded(
        child: feed.when(
          loading: () => const SkeletonList(count: 5),
          error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(feedProvider)),
          data: (d) {
            final entries = <_Entry>[
              for (final ob in asList(d['onboarding_events']))
                _Entry(id: '${ob['id']}', category: 'ACTIVITIES', title: '${ob['title']}', detail: '${ob['detail'] ?? ob['title']}', teacher: '', sortMs: DateTime.tryParse('${ob['occurred_at']}')?.millisecondsSinceEpoch ?? 0, time: _t12(ob['occurred_at']), date: _d(ob['occurred_at']), milestone: true),
              for (final ev in att)
                _Entry(id: 'att-${ev['id']}', category: 'IN_OUT', title: '${ev['student_name']}', detail: '', teacher: '${ev['staff_name'] ?? ''}', sortMs: DateTime.tryParse('${ev['occurred_at']}')?.millisecondsSinceEpoch ?? 0, time: _t12(ev['occurred_at']), date: _d(ev['occurred_at']), inOut: '${ev['event_type']}'),
              for (final it in asList(d['items']))
                () {
                  final p = it['payload'] is Map ? Map<String, dynamic>.from(it['payload']) : <String, dynamic>{};
                  final isPhoto = it['type'] == 'PHOTO' || it['photo_url'] != null;
                  final del = p['deleted_by_name'] as String?;
                  final t = '${it['type']}';
                  return _Entry(
                    id: '${it['id']}',
                    category: isPhoto ? 'PHOTOS' : 'ACTIVITIES',
                    title: (p['title'] is String && (p['title'] as String).trim().isNotEmpty) ? p['title'] : t == 'PHOTO' ? 'Classroom Photo Shared' : '${t[0]}${t.substring(1).toLowerCase()} Update',
                    detail: (p['notes'] is String && (p['notes'] as String).trim().isNotEmpty) ? p['notes'] : 'Logged by class teacher',
                    teacher: '${it['author_name'] ?? 'Class Teacher'}',
                    sortMs: DateTime.tryParse('${it['createdAt']}')?.millisecondsSinceEpoch ?? 0,
                    time: _t12(it['createdAt']),
                    date: _d(it['createdAt']),
                    photo: del != null ? null : it['photo_url'],
                    video: del != null ? null : it['video_url'],
                    pinnedUntil: p['pinned_until'] as String?,
                    deletedBy: del,
                    edited: p['edited_at'] is String,
                  );
                }(),
            ]..sort((a, b) => a.sortMs.compareTo(b.sortMs));

            final filtered = entries.where((e) {
              final okF = _filter == 'ALL' || (_filter == 'PHOTOS' && e.photo != null) || (_filter == 'VIDEOS' && e.video != null);
              final okS = search.isEmpty || e.title.toLowerCase().contains(search) || e.detail.toLowerCase().contains(search) || e.teacher.toLowerCase().contains(search);
              return okF && okS;
            }).toList();

            if (filtered.length != _count) {
              _count = filtered.length;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
              });
            }

            final pinned = _filter == 'ALL'
                ? entries.where((e) => e.deletedBy == null && e.pinnedUntil != null && (DateTime.tryParse(e.pinnedUntil!)?.isAfter(DateTime.now()) ?? false)).firstOrNull
                : null;

            return Column(children: [
              if (pinned != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  decoration: BoxDecoration(color: g.surfaceAlt, border: Border(bottom: BorderSide(color: g.border))),
                  child: Row(children: [
                    Icon(Icons.push_pin_outlined, size: 16, color: g.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(text: 'Pinned by ${pinned.teacher}: ', style: const TextStyle(fontWeight: FontWeight.w600)),
                          TextSpan(text: pinned.detail.isEmpty ? pinned.title : pinned.detail, style: TextStyle(color: g.muted)),
                        ]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ]),
                ),
              Expanded(
                child: filtered.isEmpty
                    ? ListView(padding: const EdgeInsets.all(20), children: const [
                        EmptyCard(icon: Icons.forum_outlined, title: 'No updates yet', subtitle: 'Classroom messages and updates will appear here.'),
                      ])
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.all(20),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final e = filtered[i];
                          final showDate = i == 0 || filtered[i - 1].date != e.date;
                          return Column(children: [
                            if (showDate && e.date.isNotEmpty) DatePill(e.date),
                            if (e.category == 'IN_OUT')
                              _Chip('${e.title} · ${e.inOut == 'CHECK_IN' ? 'In' : 'Out'} · ${e.time}')
                            else if (e.milestone)
                              _Chip('${e.title} · ${e.time}')
                            else
                              _Bubble(e: e),
                            const SizedBox(height: 10),
                          ]);
                        },
                      ),
              ),
            ]);
          },
        ),
      ),
    ]);
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(color: context.g.surface, borderRadius: BorderRadius.circular(999)),
          child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: context.g.muted)),
        ),
      );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.e});
  final _Entry e;
  @override
  Widget build(BuildContext context) {
    final g = context.g;
    // Text-only bubbles should hug their content; the right-aligned time row would
    // otherwise stretch every bubble to the max width. Media bubbles keep full width.
    final hug = e.photo == null && e.video == null;
    Widget fit(Widget c) => hug ? IntrinsicWidth(child: c) : c;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: g.elevated,
          border: Border.all(color: g.border),
          borderRadius: const BorderRadius.only(topLeft: Radius.circular(4), topRight: Radius.circular(16), bottomLeft: Radius.circular(16), bottomRight: Radius.circular(16)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .04), blurRadius: 2, offset: const Offset(0, 1))],
        ),
        child: fit(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (e.deletedBy != null)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.block, size: 14, color: g.muted),
              const SizedBox(width: 6),
              Text('Message deleted by ${e.deletedBy}', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: g.muted)),
            ])
          else ...[
            Text(e.teacher.isEmpty ? 'Class Teacher' : e.teacher, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: g.primary)),
            const SizedBox(height: 4),
            if (e.detail.isNotEmpty) Text(e.detail, style: const TextStyle(fontSize: 14, height: 1.3)),
            if (e.photo != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: GestureDetector(
                  onTap: () => showDialog(context: context, builder: (_) => Dialog(child: InteractiveViewer(child: CachedNetworkImage(imageUrl: e.photo!)))),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 224, maxWidth: 240), child: CachedNetworkImage(imageUrl: e.photo!, fit: BoxFit.contain)),
                  ),
                ),
              ),
            if (e.video != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: GestureDetector(
                  onTap: () => showMediaViewer(context, [GalleryItem(id: e.video!, videoUrl: e.video)], 0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: g.border)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.play_circle_fill, size: 22, color: g.primary), const SizedBox(width: 8), Text('Play video', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: g.primary))]),
                  ),
                ),
              ),
          ],
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: Text('${e.edited && e.deletedBy == null ? 'edited  ' : ''}${e.time}', style: TextStyle(fontSize: 10, fontFamily: 'monospace', color: g.muted)),
          ),
        ])),
      ),
    );
  }
}
