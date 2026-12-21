import '../../../widgets/skeleton.dart';
import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/format.dart';
import '../../../widgets/common.dart';
import '../../../widgets/media_gallery.dart';
import '../family_data.dart';
import '../family_shell.dart';
import '../family_style.dart';
import '../../../core/providers.dart';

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
    _scroll.dispose();
    super.dispose();
  }

  /// "Today", "Yesterday" or "12 Dec 2026" for a timestamp (local time).
  String _dayLabel(int ms) {
    if (ms <= 0) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(ms).toLocal();
    final now = DateTime.now();
    final days = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
    if (days == 0) return 'Today';
    if (days == 1) return 'Yesterday';
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }

  String _t12(dynamic iso) => fmtTime(iso);
  String _d(dynamic iso) {
    final d = DateTime.tryParse('$iso')?.toLocal();
    return d == null ? '' : '${const ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'][d.month - 1]} ${d.day}, ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(feedProvider);
    final search = ref.watch(familySearchProvider).trim().toLowerCase();
    final session = ref.watch(authStateProvider).session;
    final first = (session?.fullName ?? '').trim().split(RegExp(r'\s+')).first;

    final att = feed.maybeWhen(data: (d) => asList(d['attendance_events']), orElse: () => <J>[]);

    List<_Entry> entriesOf(J d) => <_Entry>[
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
                title: (p['title'] is String && (p['title'] as String).trim().isNotEmpty) ? p['title'] : t == 'PHOTO' ? 'Classroom photo shared' : '${t[0]}${t.substring(1).toLowerCase()} update',
                detail: (p['notes'] is String && (p['notes'] as String).trim().isNotEmpty) ? p['notes'] : '',
                teacher: '${it['author_name'] ?? 'Class teacher'}',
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

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SizedBox(width: double.infinity, child: Text('Hi, ${first.isEmpty ? 'there' : first}', style: K.h1(), textAlign: TextAlign.center)),
          const SizedBox(height: 12),
          Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 8, children: [
            for (final f in const [('ALL', 'All updates'), ('PHOTOS', 'Photos'), ('VIDEOS', 'Videos')])
              GestureDetector(
                onTap: () => setState(() => _filter = f.$1),
                child: KTag(f.$2, bg: _filter == f.$1 ? K.purple : Colors.white, fg: _filter == f.$1 ? Colors.white : K.purple),
              ),
          ]),
          const SizedBox(height: 12),
        ]),
      ),
      // Only the messages scroll; greeting and filters stay put.
      Expanded(
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .55),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: K.edge, width: 1.5),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: RefreshIndicator(
              color: K.purple,
              onRefresh: () async {
                ref.invalidate(feedProvider);
                ref.invalidate(childrenProvider);
              },
              child: feed.when(
                skipLoadingOnReload: true,
                loading: () => ListView(padding: const EdgeInsets.all(14), children: const [SkeletonList(count: 3, banner: false)]),
                error: (e, _) => ListView(padding: const EdgeInsets.all(14), children: [ErrorView(error: e, onRetry: () => ref.invalidate(feedProvider))]),
                data: (d) {
                  final entries = entriesOf(d);
                  final filtered = entries.where((e) {
                    final okF = _filter == 'ALL' || (_filter == 'PHOTOS' && e.photo != null) || (_filter == 'VIDEOS' && e.video != null);
                    final okS = search.isEmpty || e.title.toLowerCase().contains(search) || e.detail.toLowerCase().contains(search) || e.teacher.toLowerCase().contains(search);
                    return okF && okS;
                  }).toList();
                  if (filtered.isEmpty) {
                    return ListView(padding: const EdgeInsets.all(14), children: [
                      KCard(dashed: true, child: Center(child: Text(_filter == 'PHOTOS' ? 'No photos yet. Tap "All updates" to see everything.' : _filter == 'VIDEOS' ? 'No videos yet. Tap "All updates" to see everything.' : 'No updates yet. Classroom moments will appear here.', textAlign: TextAlign.center, style: const TextStyle(fontFamily: K.font, fontSize: 12, color: K.muted)))),
                    ]);
                  }
                  if (filtered.length != _count) {
                    final firstLoad = _count == -1;
                    _count = filtered.length;
                    // WhatsApp-style: newest message sits at the bottom, view jumps to it.
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!_scroll.hasClients) return;
                      final nearEnd = _scroll.position.maxScrollExtent - _scroll.offset < 300;
                      if (firstLoad || nearEnd) _scroll.jumpTo(_scroll.position.maxScrollExtent);
                    });
                  }
                  return ListView.builder(
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(14),
                    itemCount: filtered.length,
                itemBuilder: (_, i) {
                      final e = filtered[i];
                      final label = _dayLabel(e.sortMs);
                      final newDay = i == 0 || _dayLabel(filtered[i - 1].sortMs) != label;
                      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (newDay && label.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12, top: 2),
                            child: Center(child: KTag(label, center: true, bg: K.lilac, fg: K.purple)),
                          ),
                        Padding(padding: const EdgeInsets.only(bottom: 14), child: _FeedCard(e: e)),
                      ]);
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _FeedCard extends StatelessWidget {
  const _FeedCard({required this.e});
  final _Entry e;
  @override
  Widget build(BuildContext context) {
    if (e.category == 'IN_OUT' || e.milestone) {
      final txt = e.category == 'IN_OUT' ? '${e.title} · ${e.inOut == 'CHECK_IN' ? 'Checked in' : 'Checked out'} · ${e.time}' : e.title;
      return Center(child: KTag(txt, center: true, bg: const Color(0xFFF1E9D6), fg: K.muted));
    }
    if (e.deletedBy != null) {
      return KCard(padding: const EdgeInsets.all(16), child: Text('Message deleted by ${e.deletedBy}', style: K.body().copyWith(fontStyle: FontStyle.italic)));
    }
    final hasMedia = e.photo != null || e.video != null;
    if (!hasMedia) {
      // Short text updates hug their content.
      return Align(
        alignment: Alignment.centerLeft,
        child: IntrinsicWidth(
          child: Container(
            constraints: BoxConstraints(minWidth: 140, maxWidth: MediaQuery.of(context).size.width - 40),
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: K.edge, offset: Offset(0, 3))]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: e.teacher.isEmpty ? 'Class teacher' : e.teacher, style: K.strong(12)),
                TextSpan(text: ' · ${e.time}${e.edited ? ' · edited' : ''}', style: K.body()),
              ])),
              const SizedBox(height: 4),
              Text(e.detail.isEmpty ? e.title : e.detail, style: K.strong(15).copyWith(fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
    }
    return KCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
          child: Row(children: [
            KAvatar(e.teacher.isEmpty ? 'CT' : e.teacher, bg: K.yellow, fg: K.ink),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.title, style: K.strong(15)),
                Text('${e.teacher.isEmpty ? 'Class teacher' : e.teacher} · ${e.date}', style: K.body()),
              ]),
            ),
          ]),
        ),
        if (e.photo != null)
          GestureDetector(
            onTap: () => showDialog(context: context, builder: (_) => Dialog(child: InteractiveViewer(child: CachedNetworkImage(imageUrl: e.photo!)))),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: CachedNetworkImage(imageUrl: e.photo!, width: double.infinity, height: 220, fit: BoxFit.cover, placeholder: (_, __) => Container(height: 220, color: const Color(0xFFF3E8D2))),
            ),
          ),
        if (e.video != null)
          GestureDetector(
            onTap: () => showMediaViewer(context, [GalleryItem(id: e.video!, videoUrl: e.video)], 0),
            child: Container(
              height: 140,
              margin: EdgeInsets.only(top: e.photo != null ? 10 : 0),
              decoration: BoxDecoration(color: K.lilac, borderRadius: BorderRadius.circular(20)),
              child: const Center(child: Icon(Icons.play_circle_fill, size: 43, color: K.purple)),
            ),
          ),
        if (e.detail.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(4, 12, 4, 4), child: Text(e.detail, style: K.body(K.ink))),
      ]),
    );
  }
}
