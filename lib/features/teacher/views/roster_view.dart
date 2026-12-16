import '../../../widgets/skeleton.dart';
import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/api.dart';
import '../../../core/format.dart';
import '../../../core/media_upload.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../teacher_data.dart';

/// Web "Classroom Feed" (room page): header + Today's Plan + Students dropdown,
/// filter pills, pinned banner, chat-style activity feed, WhatsApp-style composer.
class RosterView extends ConsumerStatefulWidget {
  const RosterView({super.key, required this.onSync});
  final Future<void> Function() onSync;
  @override
  ConsumerState<RosterView> createState() => _RosterViewState();
}

class _RosterViewState extends ConsumerState<RosterView> {
  String _filter = 'ALL';
  final _text = TextEditingController();
  final _scroll = ScrollController();
  Timer? _poll;
  bool _sending = false;
  bool _studentsOpen = false;
  String? _photoUrl, _mediaId;
  bool _isVideo = false;
  int _count = -1;
  final Set<String> _tagged = {};

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(const Duration(seconds: 10), (_) {
      final id = _roomId();
      if (id != null) ref.invalidate(roomFeedProvider(id));
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  String? _roomId() {
    final rooms = ref.read(roomsProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);
    return ref.read(activeRoomIdProvider) ?? (rooms.isEmpty ? null : rooms.first['id'] as String);
  }

  Future<void> _post(String roomId, List<J> roster, {String? title, String? textOverride}) async {
    final text = (textOverride ?? _text.text).trim();
    if (text.isEmpty && _photoUrl == null) return;
    setState(() => _sending = true);
    final all = _tagged.isEmpty;
    final ids = all ? [for (final s in roster) s['student_id'] as String] : _tagged.toList();
    if (ids.isEmpty) {
      toast(context, 'No students in this room.', error: true);
      setState(() => _sending = false);
      return;
    }
    final hasMedia = _photoUrl != null;
    final t = title ?? (hasMedia ? (_isVideo ? 'Classroom Video Shared' : 'Classroom Photo Shared') : 'Class Update');
    try {
      await ref.read(apiProvider).post('/activities/batch', {
        'student_ids': ids,
        'room_id': roomId,
        'type': hasMedia ? 'PHOTO' : 'NOTE',
        'data': {
          'title': t,
          'notes': text.isEmpty ? t : text,
          'audience_mode': all ? 'ALL' : 'SELECTED',
          if (_photoUrl != null) (_isVideo ? 'video_url' : 'photo_url'): _photoUrl,
        },
        if (_mediaId != null) 'media_ids': [_mediaId],
        'visibility': 'FAMILY',
      });
      _text.clear();
      setState(() {
        _photoUrl = null;
        _mediaId = null;
      });
      ref.invalidate(roomFeedProvider(roomId));
      if (mounted) toast(context, all ? 'Shared to All Class.' : 'Shared with ${ids.length} tagged student(s).');
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickPhoto() async {
    final g = context.g;
    final kind = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: g.elevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: Icon(Icons.photo_camera_outlined, color: g.primary), title: const Text('Photo'), onTap: () => Navigator.pop(ctx, 'photo')),
          ListTile(leading: Icon(Icons.videocam_outlined, color: g.primary), title: const Text('Video'), onTap: () => Navigator.pop(ctx, 'video')),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (kind == null) return;
    final picker = ImagePicker();
    final x = kind == 'video' ? await picker.pickVideo(source: ImageSource.gallery) : await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (x == null) return;
    setState(() => _sending = true);
    try {
      final up = await uploadPicked(ref.read(apiProvider), x);
      setState(() {
        _photoUrl = up.signedUrl;
        _mediaId = up.mediaId;
        _isVideo = kind == 'video';
      });
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (_) {
      if (mounted) toast(context, 'Media upload failed.', error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _write(String roomId, String kind, J payload, String okMsg) async {
    await ref.read(offlineQueueProvider).enqueue(kind, payload);
    await widget.onSync();
    ref.invalidate(rosterProvider(roomId));
    ref.invalidate(ratioProvider(roomId));
    if (mounted) toast(context, ref.read(pendingSyncProvider) > 0 ? 'Saved offline — will sync automatically.' : okMsg);
  }

  Future<void> _checkout(String roomId, J s) async {
    final pickups = asList(s['approved_pickups']);
    if (pickups.isEmpty) {
      toast(context, 'No approved pickup contacts for this child.', error: true);
      return;
    }
    final p = await showModalBottomSheet<J>(
      context: context,
      backgroundColor: context.g.elevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.all(16), child: Text('Check Out · ${s['first_name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          for (final p in pickups)
            ListTile(leading: Avatar('${p['name']}'), title: Text('${p['name']}'), subtitle: Text('${p['relation'] ?? ''}'), onTap: () => Navigator.pop(context, p)),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (p == null || !mounted) return;
    try {
      await ref.read(apiProvider).post('/pickups/verify', {'student_id': s['student_id'], 'pickup_id': p['id']});
    } on ApiError catch (e) {
      if (!e.isNetwork) {
        if (mounted) toast(context, e.message, error: true);
        return;
      }
    }
    await _write(roomId, 'CHECK_OUT', {'student_id': s['student_id'], 'room_id': roomId, 'pickup_id': p['id']}, 'Checked out');
  }

  Future<void> _itemAction(String roomId, J a, String action) async {
    final api = ref.read(apiProvider);
    try {
      if (action == 'pin') {
        final data = a['data'] is Map ? Map<String, dynamic>.from(a['data']) : <String, dynamic>{};
        final pinned = DateTime.tryParse('${data['pinned_until']}')?.isAfter(DateTime.now()) ?? false;
        await api.post('/activities/${a['id']}/pin', {'duration_hours': pinned ? 0 : 24});
      } else if (action == 'delete') {
        await api.delete('/activities/${a['id']}');
      } else if (action == 'edit') {
        final data = a['data'] is Map ? Map<String, dynamic>.from(a['data']) : <String, dynamic>{};
        final c = TextEditingController(text: '${data['notes'] ?? ''}');
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Edit message'),
            content: TextField(controller: c, maxLines: 4),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save'))],
          ),
        );
        if (ok != true) return;
        await api.patch('/activities/${a['id']}', {'data': {...data, 'notes': c.text.trim()}});
      }
      ref.invalidate(roomFeedProvider(roomId));
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final rooms = ref.watch(roomsProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);
    final roomId = ref.watch(activeRoomIdProvider) ?? (rooms.isEmpty ? null : rooms.first['id'] as String);
    if (roomId == null) return const Center(child: Text('No room selected.'));
    final roomName = '${rooms.where((r) => r['id'] == roomId).firstOrNull?['name'] ?? ''}';
    final roster = ref.watch(rosterProvider(roomId)).maybeWhen(data: (d) => d, orElse: () => <J>[]);
    final feed = ref.watch(roomFeedProvider(roomId));
    final q = ref.watch(teacherSearchProvider).trim().toLowerCase();

    return Column(children: [
      // ---- Header: room name + Today's Plan + Students dropdown ----
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(color: g.elevated, border: Border(bottom: BorderSide(color: g.border))),
        child: Row(children: [
          Expanded(child: Text(roomName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
          GestureDetector(
            onTap: () => setState(() => _studentsOpen = !_studentsOpen),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: g.surfaceAlt, border: Border.all(color: g.border), borderRadius: BorderRadius.circular(999)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.groups_outlined, size: 16, color: g.primary),
                const SizedBox(width: 6),
                Text('Students (${roster.length})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                // ^ when closed, v when open
                Icon(_studentsOpen ? Icons.expand_more : Icons.expand_less, size: 16),
              ]),
            ),
          ),
        ]),
      ),
      if (_studentsOpen)
        Container(
          constraints: const BoxConstraints(maxHeight: 280),
          decoration: BoxDecoration(color: g.elevated, border: Border(bottom: BorderSide(color: g.border))),
          child: ListView(padding: const EdgeInsets.all(12), shrinkWrap: true, children: [
            for (final s in roster.where((s) => '${s['first_name']} ${s['last_name']}'.toLowerCase().contains(q)))
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: g.surfaceAlt, border: Border.all(color: g.border), borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  Checkbox(
                    visualDensity: VisualDensity.compact,
                    value: _tagged.contains(s['student_id']),
                    onChanged: (v) => setState(() => v == true ? _tagged.add(s['student_id']) : _tagged.remove(s['student_id'])),
                  ),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Text('${s['first_name']} ${s['last_name'] ?? ''}'.trim(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        if (asList(s['allergy_badges']).isNotEmpty) AllergyBadge(asList(s['allergy_badges']).map((b) => b['label']).join(', ')),
                      ]),
                      Text(switch ('${s['attendance_status']}') { 'CHECK_IN' || 'TRANSFER_IN' => 'Checked In', 'CHECK_OUT' => 'Checked Out', 'ABSENT' => 'Absent', _ => 'Not Checked In' },
                          style: TextStyle(fontSize: 10, color: g.muted)),
                    ]),
                  ),
                  if (isIn('${s['attendance_status']}'))
                    _MiniBtn('Check Out', false, () => _checkout(roomId, s))
                  else
                    _MiniBtn('Check In', true, () => _write(roomId, 'CHECK_IN', {'student_id': s['student_id'], 'room_id': roomId}, '${s['first_name']} checked in.')),
                ]),
              ),
            if (roster.isEmpty) Padding(padding: const EdgeInsets.all(12), child: Text('No students in this room.', style: TextStyle(fontSize: 12, color: g.muted))),
          ]),
        ),
      // ---- Filter pills ----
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
      // ---- Feed ----
      Expanded(
        child: feed.when(
          loading: () => const SkeletonChat(),
          error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(roomFeedProvider(roomId))),
          data: (all) {
            Map<String, dynamic> dataOf(J a) => a['data'] is Map ? Map<String, dynamic>.from(a['data']) : <String, dynamic>{};
            final now = DateTime.now();
            final pinned = _filter == 'ALL'
                ? all.where((a) => DateTime.tryParse('${dataOf(a)['pinned_until']}')?.isAfter(now) ?? false).firstOrNull
                : null;
            final items = all.where((a) {
              if (_filter == 'PHOTOS') return a['photo_url'] != null;
              if (_filter == 'VIDEOS') return a['video_url'] != null;
              return true;
            }).toList()
              ..sort((a, b) => '${a['occurred_at']}'.compareTo('${b['occurred_at']}'));
            if (items.length != _count) {
              _count = items.length;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
              });
            }
            return Column(children: [
              if (pinned != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  decoration: BoxDecoration(color: g.surfaceAlt, border: Border(bottom: BorderSide(color: g.border))),
                  child: Row(children: [
                    Icon(Icons.push_pin_outlined, size: 16, color: g.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text.rich(TextSpan(children: [
                        const TextSpan(text: 'Pinned: ', style: TextStyle(fontWeight: FontWeight.w600)),
                        TextSpan(text: '${dataOf(pinned)['notes'] ?? dataOf(pinned)['title'] ?? ''}', style: TextStyle(color: g.muted)),
                      ]), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                    ),
                    GestureDetector(
                      onTap: () => _itemAction(roomId, pinned, 'pin'),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                        decoration: BoxDecoration(color: g.surface, border: Border.all(color: g.border), borderRadius: BorderRadius.circular(999)),
                        child: Text('Unpin', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: g.muted)),
                      ),
                    ),
                  ]),
                ),
              Expanded(
                child: ListView(controller: _scroll, padding: const EdgeInsets.all(20), children: [
                  const DatePill('Today'),
                  const SizedBox(height: 6),
                  if (items.isEmpty) const EmptyCard(icon: Icons.forum_outlined, title: 'No updates yet', subtitle: 'Share an activity or photo with the class below.'),
                  for (final a in items) _FeedBubble(a: a, onAction: (act) => _itemAction(roomId, a, act)),
                ]),
              ),
            ]);
          },
        ),
      ),
      // ---- Attachment preview ----
      if (_photoUrl != null)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(color: g.surfaceAlt, border: Border(top: BorderSide(color: g.border))),
          child: Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(12), child: _isVideo ? Container(width: 48, height: 48, color: g.surface, child: Icon(Icons.videocam, color: g.primary)) : CachedNetworkImage(imageUrl: _photoUrl!, width: 48, height: 48, fit: BoxFit.cover)),
            const SizedBox(width: 12),
            Expanded(child: Text('${_isVideo ? 'Video' : 'Photo'} ready to share · ${_tagged.isNotEmpty ? '${_tagged.length} student${_tagged.length > 1 ? 's' : ''} tagged' : 'All Class'}', style: TextStyle(fontSize: 12, color: g.muted))),
            IconButton(icon: Icon(Icons.close, size: 16, color: g.muted), onPressed: () => setState(() { _photoUrl = null; _mediaId = null; })),
          ]),
        ),
      // ---- Composer (camera + pill input + send) ----
      Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(color: g.elevated, border: Border(top: BorderSide(color: g.border))),
        child: Row(children: [
          GestureDetector(
            onTap: _sending ? null : _pickPhoto,
            child: Container(width: 40, height: 40, decoration: BoxDecoration(color: g.surface, shape: BoxShape.circle), child: Icon(Icons.photo_camera_outlined, size: 19, color: g.primary)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _text,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: _tagged.isNotEmpty ? 'Share activity/photo for ${_tagged.length} tagged student${_tagged.length > 1 ? 's' : ''}...' : 'Share daily activity or photo with All Class...',
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: g.border)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: g.border)),
              ),
              onSubmitted: (_) => _post(roomId, roster),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _sending ? null : () => _post(roomId, roster),
            child: Opacity(
              opacity: _sending ? .5 : 1,
              child: Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(gradient: G.pillGradient, shape: BoxShape.circle),
                child: _sending ? const Padding(padding: EdgeInsets.all(11), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send, size: 18, color: Colors.white),
              ),
            ),
          ),
        ]),
      ),
    ]);
  }
}

class _MiniBtn extends StatelessWidget {
  const _MiniBtn(this.label, this.primary, this.onTap);
  final String label;
  final bool primary;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(gradient: primary ? G.pillGradient : null, color: primary ? null : context.g.surface, borderRadius: BorderRadius.circular(999)),
          child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: primary ? Colors.white : context.g.text)),
        ),
      );
}

class _FeedBubble extends StatelessWidget {
  const _FeedBubble({required this.a, required this.onAction});
  final J a;
  final void Function(String) onAction;
  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final data = a['data'] is Map ? Map<String, dynamic>.from(a['data']) : <String, dynamic>{};
    final mine = a['is_mine'] != false;
    final names = (a['student_names'] as List? ?? const []).cast<String>();
    final isAll = '${data['audience_mode']}' == 'ALL';
    final audience = isAll ? 'All Class' : (names.isEmpty ? 'Tagged' : 'Tagged: ${names.take(2).join(', ')}${names.length > 2 ? ' +${names.length - 2}' : ''}');
    final deletedBy = data['deleted_by_name'] as String?;
    final pinned = DateTime.tryParse('${data['pinned_until']}')?.isAfter(DateTime.now()) ?? false;
    final occurred = DateTime.tryParse('${a['occurred_at']}');
    final canEdit = mine && deletedBy == null && occurred != null && DateTime.now().difference(occurred).inMinutes <= 5;
    final photo = deletedBy != null ? null : a['photo_url'] as String?;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: g.elevated,
            border: Border.all(color: g.border),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(mine ? 16 : 4),
              topRight: Radius.circular(mine ? 4 : 16),
              bottomLeft: const Radius.circular(16),
              bottomRight: const Radius.circular(16),
            ),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .04), blurRadius: 2, offset: const Offset(0, 1))],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (deletedBy != null)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.block, size: 14, color: g.muted),
                const SizedBox(width: 6),
                Text('Message deleted by $deletedBy', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: g.muted)),
              ])
            else ...[
              Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text('${a['author_name'] ?? data['title'] ?? ''}', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: g.primary))),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                  decoration: BoxDecoration(
                    color: (isAll ? const Color(0xFFA855F7) : const Color(0xFF10B981)).withValues(alpha: .15),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(audience, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: isAll ? (g.dark ? const Color(0xFFD8B4FE) : const Color(0xFF7E22CE)) : (g.dark ? const Color(0xFF6EE7B7) : const Color(0xFF047857)))),
                ),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  iconSize: 16,
                  icon: Icon(Icons.more_vert, size: 16, color: g.muted),
                  color: g.elevated,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: g.border)),
                  onSelected: onAction,
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'pin', child: Row(children: [Icon(Icons.push_pin_outlined, size: 14, color: pinned ? g.primary : null), const SizedBox(width: 8), Text(pinned ? 'Pinned' : 'Pin', style: const TextStyle(fontSize: 12))])),
                    if (canEdit) const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit_outlined, size: 14), SizedBox(width: 8), Text('Edit', style: TextStyle(fontSize: 12))])),
                    const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete_outline, size: 14, color: G.allergy), SizedBox(width: 8), Text('Delete', style: TextStyle(fontSize: 12, color: G.allergy))])),
                  ],
                ),
              ]),
              if ('${data['notes'] ?? ''}'.isNotEmpty) Text('${data['notes']}', style: const TextStyle(fontSize: 14, height: 1.3)),
              if (photo != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: GestureDetector(
                    onTap: () => showDialog(context: context, builder: (_) => Dialog(child: InteractiveViewer(child: CachedNetworkImage(imageUrl: photo)))),
                    child: ClipRRect(borderRadius: BorderRadius.circular(12), child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 224, maxWidth: 240), child: CachedNetworkImage(imageUrl: photo, fit: BoxFit.contain))),
                  ),
                ),
              if (a['video_url'] != null)
                Padding(padding: const EdgeInsets.only(top: 8), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.videocam_outlined, size: 16, color: g.primary), const SizedBox(width: 6), Text('Video shared', style: TextStyle(fontSize: 12, color: g.muted))])),
            ],
            const SizedBox(height: 4),
            Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.end, children: [
              if (data['edited_at'] != null && deletedBy == null) Text('edited  ', style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic, color: g.muted)),
              if (pinned && deletedBy == null) Padding(padding: const EdgeInsets.only(right: 4), child: Icon(Icons.push_pin, size: 11, color: g.primary)),
              Text(fmtTime(a['occurred_at']), style: TextStyle(fontSize: 10, fontFamily: 'monospace', color: g.muted)),
              const SizedBox(width: 4),
              Icon(Icons.done_all, size: 13, color: g.primary),
            ]),
          ]),
        ),
      ),
    );
  }
}
