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
import '../../../widgets/media_gallery.dart';
import '../../family/family_style.dart';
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
  final Set<String> _busyStudents = {};
  int _count = -1;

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

  Future<({bool all, List<String> ids})?> _pickAudience(List<J> roster) async {
    final g = context.g;
    var particular = false;
    final picked = <String>{};
    var query = '';
    return showModalBottomSheet<({bool all, List<String> ids})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: g.elevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final filtered = roster
              .where((s) => query.isEmpty || '${s['first_name']} ${s['last_name'] ?? ''}'.toLowerCase().contains(query))
              .toList();
          return DraggableScrollableSheet(
            initialChildSize: particular ? 0.72 : 0.36,
            minChildSize: 0.3,
            maxChildSize: 0.9,
            expand: false,
            builder: (_, scrollCtrl) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                    child: Column(
                      children: [
                        Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(color: g.border, borderRadius: BorderRadius.circular(999)),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                particular ? 'Select Students' : 'Share With',
                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.close, color: g.muted),
                              onPressed: () => Navigator.pop(ctx),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (!particular) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(color: g.border),
                            ),
                            leading: CircleAvatar(
                              backgroundColor: g.surface,
                              child: Icon(Icons.groups_outlined, color: g.primary),
                            ),
                            title: const Text('All Class', style: TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text('Share with all ${roster.length} students', style: TextStyle(fontSize: 12, color: g.muted)),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.pop(ctx, (all: true, ids: [for (final s in roster) '${s['student_id']}'])),
                          ),
                          const SizedBox(height: 10),
                          ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(color: g.border),
                            ),
                            leading: CircleAvatar(
                              backgroundColor: g.surface,
                              child: Icon(Icons.checklist_rounded, color: g.primary),
                            ),
                            title: const Text('Particular Students', style: TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text('Tick specific students in this class', style: TextStyle(fontSize: 12, color: g.muted)),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => setModalState(() => particular = true),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: TextField(
                        onChanged: (v) => setModalState(() => query = v.trim().toLowerCase()),
                        style: const TextStyle(fontSize: 13),
                        decoration: InputDecoration(
                          hintText: 'Search student...',
                          prefixIcon: Icon(Icons.search, size: 18, color: g.muted),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: g.border)),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: g.border)),
                        ),
                      ),
                    ),
                    Divider(height: 1, thickness: 1, color: g.border),
                    Expanded(
                      child: ListView.separated(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => Divider(height: 1, thickness: 1, color: g.border),
                        itemBuilder: (_, i) {
                          final s = filtered[i];
                          final sid = '${s['student_id']}';
                          final checked = picked.contains(sid);
                          return CheckboxListTile(
                            value: checked,
                            dense: true,
                            controlAffinity: ListTileControlAffinity.leading,
                            title: Text(
                              '${s['first_name']} ${s['last_name'] ?? ''}'.trim(),
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                            ),
                            onChanged: (v) => setModalState(() => v == true ? picked.add(sid) : picked.remove(sid)),
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Row(
                        children: [
                          TextButton(
                            onPressed: () => setModalState(() => particular = false),
                            child: const Text('Back'),
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: picked.isEmpty ? null : () => Navigator.pop(ctx, (all: false, ids: picked.toList())),
                            child: Opacity(
                              opacity: picked.isEmpty ? .45 : 1,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                                decoration: const BoxDecoration(gradient: G.pillGradient, borderRadius: BorderRadius.all(Radius.circular(999))),
                                child: Text(
                                  picked.isEmpty ? 'Select students' : 'Share (${picked.length})',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<bool> _submitBatch({
    required String roomId,
    required List<String> ids,
    required bool all,
    required String text,
    String? title,
    String? mediaUrl,
    String? mediaId,
    bool isVideo = false,
  }) async {
    if (ids.isEmpty) return false;
    final hasMedia = mediaUrl != null;
    final t = title ?? (hasMedia ? (isVideo ? 'Classroom Video Shared' : 'Classroom Photo Shared') : 'Class Update');
    try {
      await ref.read(apiProvider).post('/activities/batch', {
        'student_ids': ids,
        'room_id': roomId,
        'type': hasMedia ? 'PHOTO' : 'NOTE',
        'data': {
          'title': t,
          'notes': text.isEmpty ? t : text,
          'audience_mode': all ? 'ALL' : 'SELECTED',
          if (mediaUrl != null) (isVideo ? 'video_url' : 'photo_url'): mediaUrl,
        },
        if (mediaId != null) 'media_ids': [mediaId],
        'visibility': 'FAMILY',
      });
      ref.invalidate(roomFeedProvider(roomId));
      if (mounted) toast(context, all ? 'Shared to All Class.' : 'Shared with ${ids.length} student(s).');
      return true;
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
      return false;
    }
  }

  Future<void> _post(String roomId, List<J> roster, {String? title, String? textOverride}) async {
    final text = (textOverride ?? _text.text).trim();
    if (text.isEmpty) return;
    if (roster.isEmpty) {
      toast(context, 'No students in this room.', error: true);
      return;
    }
    final choice = await _pickAudience(roster);
    if (choice == null || !mounted) return;
    setState(() => _sending = true);
    try {
      final ok = await _submitBatch(
        roomId: roomId,
        ids: choice.ids,
        all: choice.all,
        text: text,
        title: title,
      );
      if (ok) _text.clear();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickPhoto(String roomId, List<J> roster) async {
    final g = context.g;
    if (roster.isEmpty) {
      toast(context, 'No students in this room.', error: true);
      return;
    }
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
    UploadedMedia? up;
    try {
      up = await uploadPicked(ref.read(apiProvider), x);
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (_) {
      if (mounted) toast(context, 'Media upload failed.', error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
    if (up == null || !mounted) return;

    final isVideo = kind == 'video';
    final captionC = TextEditingController();
    var particular = false;
    final picked = <String>{};
    var query = '';
    var sendingSheet = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: g.elevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final filtered = roster
              .where((s) => query.isEmpty || '${s['first_name']} ${s['last_name'] ?? ''}'.toLowerCase().contains(query))
              .toList();
          Future<void> doSend(bool all, List<String> ids) async {
            if (sendingSheet || ids.isEmpty) return;
            setModalState(() => sendingSheet = true);
            final ok = await _submitBatch(
              roomId: roomId,
              ids: ids,
              all: all,
              text: captionC.text.trim(),
              mediaUrl: up!.signedUrl,
              mediaId: up.mediaId,
              isVideo: isVideo,
            );
            if (ctx.mounted) {
              setModalState(() => sendingSheet = false);
              if (ok) Navigator.pop(ctx);
            }
          }

          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: DraggableScrollableSheet(
              initialChildSize: particular ? 0.8 : 0.56,
              minChildSize: 0.42,
              maxChildSize: 0.92,
              expand: false,
              builder: (_, scrollCtrl) => SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                      child: Column(
                        children: [
                          Container(
                            width: 40,
                            height: 4,
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(color: g.border, borderRadius: BorderRadius.circular(999)),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  isVideo ? 'Share Video' : 'Share Photo',
                                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                                ),
                              ),
                              IconButton(
                                icon: Icon(Icons.close, color: g.muted),
                                onPressed: () => Navigator.pop(ctx),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: isVideo
                                ? Container(width: 56, height: 56, color: g.surface, child: Icon(Icons.videocam_rounded, color: g.primary))
                                : CachedNetworkImage(imageUrl: up!.signedUrl, width: 56, height: 56, fit: BoxFit.cover),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: captionC,
                              style: const TextStyle(fontSize: 13.5),
                              decoration: InputDecoration(
                                hintText: 'Add a caption (optional)...',
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: g.border)),
                                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: g.border)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setModalState(() => particular = false),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  gradient: !particular ? G.pillGradient : null,
                                  color: !particular ? null : g.surfaceAlt,
                                  border: !particular ? null : Border.all(color: g.border),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'All Class (${roster.length})',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: !particular ? Colors.white : g.text),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setModalState(() => particular = true),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  gradient: particular ? G.pillGradient : null,
                                  color: particular ? null : g.surfaceAlt,
                                  border: particular ? null : Border.all(color: g.border),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'Particular Students',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: particular ? Colors.white : g.text),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (particular) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: TextField(
                          onChanged: (v) => setModalState(() => query = v.trim().toLowerCase()),
                          style: const TextStyle(fontSize: 13),
                          decoration: InputDecoration(
                            hintText: 'Search student...',
                            prefixIcon: Icon(Icons.search, size: 18, color: g.muted),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: g.border)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: g.border)),
                          ),
                        ),
                      ),
                      Divider(height: 1, thickness: 1, color: g.border),
                      Expanded(
                        child: ListView.separated(
                          controller: scrollCtrl,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => Divider(height: 1, thickness: 1, color: g.border),
                          itemBuilder: (_, i) {
                            final s = filtered[i];
                            final sid = '${s['student_id']}';
                            return CheckboxListTile(
                              value: picked.contains(sid),
                              dense: true,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text('${s['first_name']} ${s['last_name'] ?? ''}'.trim(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                              onChanged: (v) => setModalState(() => v == true ? picked.add(sid) : picked.remove(sid)),
                            );
                          },
                        ),
                      ),
                    ] else
                      const Spacer(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                      child: SizedBox(
                        width: double.infinity,
                        child: GestureDetector(
                          onTap: sendingSheet || (particular && picked.isEmpty)
                              ? null
                              : () => doSend(
                                    !particular,
                                    particular ? picked.toList() : [for (final s in roster) '${s['student_id']}'],
                                  ),
                          child: Opacity(
                            opacity: sendingSheet || (particular && picked.isEmpty) ? .45 : 1,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              decoration: const BoxDecoration(gradient: G.pillGradient, borderRadius: BorderRadius.all(Radius.circular(999))),
                              child: Center(
                                child: sendingSheet
                                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                    : Text(
                                        particular
                                            ? (picked.isEmpty ? 'Select students to send' : 'Send (${picked.length})')
                                            : 'Send to All Class',
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    captionC.dispose();
  }

  void _openStudentsSheet(BuildContext context, String roomId, String roomName) {
    final g = context.g;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: g.elevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          expand: false,
          builder: (_, scrollCtrl) => Consumer(
            builder: (_, sheetRef, __) => StatefulBuilder(
              builder: (_, setSheetState) {
                final roster = sheetRef.watch(rosterProvider(roomId)).maybeWhen(data: (d) => d, orElse: () => <J>[]);
                final q = sheetRef.watch(teacherSearchProvider).trim().toLowerCase();
                final filtered = roster
                    .where((s) => '${s['first_name']} ${s['last_name'] ?? ''}'.toLowerCase().contains(q))
                    .toList();
                final checkedInCount = roster.where((s) => isIn('${s['attendance_status']}')).length;

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                      child: Column(
                        children: [
                          Container(
                            width: 40,
                            height: 4,
                            margin: const EdgeInsets.only(bottom: 14),
                            decoration: BoxDecoration(color: g.border, borderRadius: BorderRadius.circular(999)),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('$roomName · Students', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                                    Text('$checkedInCount of ${roster.length} checked in', style: TextStyle(fontSize: 12, color: g.muted)),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: Icon(Icons.close, color: g.muted),
                                onPressed: () => Navigator.pop(ctx),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, thickness: 1, color: g.border),
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(child: Text('No students in this room.', style: TextStyle(fontSize: 13, color: g.muted)))
                          : ListView.separated(
                              controller: scrollCtrl,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) => Divider(height: 1, thickness: 1, color: g.border),
                              itemBuilder: (_, i) {
                                final s = filtered[i];
                                final sid = '${s['student_id']}';
                                final busy = _busyStudents.contains(sid);
                                final status = '${s['attendance_status']}';
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 2,
                                              crossAxisAlignment: WrapCrossAlignment.center,
                                              children: [
                                                Text(
                                                  '${s['first_name']} ${s['last_name'] ?? ''}'.trim(),
                                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                                ),
                                                if (asList(s['allergy_badges']).isNotEmpty)
                                                  AllergyBadge(asList(s['allergy_badges']).map((b) => b['label']).join(', ')),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              switch (status) {
                                                'CHECK_IN' || 'TRANSFER_IN' => 'Checked In',
                                                'CHECK_OUT' => 'Checked Out',
                                                'ABSENT' => 'Absent',
                                                _ => 'Not Checked In',
                                              },
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: isIn(status) ? G.success : g.muted,
                                                fontWeight: isIn(status) ? FontWeight.w600 : FontWeight.normal,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      if (isIn(status))
                                        _MiniBtn(
                                          'Check Out',
                                          false,
                                          () async {
                                            setSheetState(() {});
                                            await _checkout(roomId, s);
                                            if (ctx.mounted) setSheetState(() {});
                                          },
                                          loading: busy,
                                        )
                                      else
                                        _MiniBtn(
                                          'Check In',
                                          true,
                                          () async {
                                            setSheetState(() {});
                                            await _write(
                                              roomId,
                                              'CHECK_IN',
                                              {'student_id': sid, 'room_id': roomId},
                                              '${s['first_name']} checked in.',
                                            );
                                            if (ctx.mounted) setSheetState(() {});
                                          },
                                          loading: busy,
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _write(String roomId, String kind, J payload, String okMsg) async {
    final sid = '${payload['student_id'] ?? ''}';
    if (sid.isNotEmpty) setState(() => _busyStudents.add(sid));
    try {
      await ref.read(offlineQueueProvider).enqueue(kind, payload);
      await widget.onSync();
      ref.invalidate(rosterProvider(roomId));
      ref.invalidate(ratioProvider(roomId));
      await ref.read(rosterProvider(roomId).future).catchError((_) => <J>[]);
      if (mounted) toast(context, ref.read(pendingSyncProvider) > 0 ? 'Saved offline — will sync automatically.' : okMsg);
    } finally {
      if (sid.isNotEmpty && mounted) setState(() => _busyStudents.remove(sid));
    }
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

    return Column(children: [
      // ---- Header: room name + Students dropdown ----
      Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
        child: Row(children: [
          Expanded(child: Text(roomName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
          GestureDetector(
            onTap: () => _openStudentsSheet(context, roomId, roomName),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: g.surfaceAlt, border: Border.all(color: g.border), borderRadius: BorderRadius.circular(999)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.groups_outlined, size: 16, color: g.primary),
                const SizedBox(width: 6),
                Text('Students (${roster.length})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(width: 2),
                const Icon(Icons.chevron_right, size: 16),
              ]),
            ),
          ),
        ]),
      ),
      // ---- Filter pills ----
      Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: g.border))),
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
            if (_filter == 'PHOTOS' || _filter == 'VIDEOS') {
              final galleryItems = items.reversed.map((a) {
                final d = dataOf(a);
                final names = (a['student_names'] as List? ?? const []).cast<String>();
                final isAll = '${d['audience_mode']}' == 'ALL';
                return GalleryItem(
                  id: '${a['id']}',
                  photoUrl: a['photo_url'] as String?,
                  videoUrl: a['video_url'] as String?,
                  caption: '${d['notes'] ?? d['title'] ?? ''}',
                  author: '${a['author_name'] ?? ''}',
                  audience: isAll
                      ? 'All Class'
                      : (names.isEmpty ? 'Tagged' : 'Tagged: ${names.take(2).join(', ')}${names.length > 2 ? ' +${names.length - 2}' : ''}'),
                  dateLabel: fmtTime(a['occurred_at']),
                );
              }).toList();
              return ListView(padding: const EdgeInsets.all(20), children: [
                if (galleryItems.isEmpty)
                  EmptyCard(
                    icon: _filter == 'VIDEOS' ? Icons.videocam_outlined : Icons.photo_library_outlined,
                    title: _filter == 'VIDEOS' ? 'No videos yet' : 'No photos yet',
                    subtitle: 'Shared ${_filter == 'VIDEOS' ? 'videos' : 'photos'} will appear here in gallery view.',
                  )
                else
                  MediaGalleryGrid(items: galleryItems),
              ]);
            }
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
                child: ListView(controller: _scroll, padding: const EdgeInsets.all(14), children: [
                  if (items.isEmpty) const EmptyCard(icon: Icons.forum_outlined, title: 'No updates yet', subtitle: 'Share an activity or photo with the class below.'),
                  for (var i = 0; i < items.length; i++) ...[
                    if (i == 0 || _dayLabel(items[i - 1]['occurred_at']) != _dayLabel(items[i]['occurred_at']))
                      Padding(padding: const EdgeInsets.only(bottom: 12), child: Center(child: KTag(_dayLabel(items[i]['occurred_at']), center: true))),
                    _FeedBubble(a: items[i], onAction: (act) => _itemAction(roomId, items[i], act)),
                  ],
                ]),
              ),
            ]);
          },
        ),
      ),
      // ---- Composer (camera + pill input + send) ----
      Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(color: g.elevated, border: Border(top: BorderSide(color: g.border))),
        child: Row(children: [
          GestureDetector(
            onTap: _sending ? null : () => _pickPhoto(roomId, roster),
            child: Container(width: 40, height: 40, decoration: BoxDecoration(color: g.surface, shape: BoxShape.circle), child: Icon(Icons.photo_camera_outlined, size: 19, color: g.primary)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _text,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Share daily activity, photo, or video...',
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
  const _MiniBtn(this.label, this.primary, this.onTap, {this.loading = false});
  final String label;
  final bool primary;
  final bool loading;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: loading ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(gradient: primary ? G.pillGradient : null, color: primary ? null : context.g.surface, borderRadius: BorderRadius.circular(999)),
          child: loading
              ? SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(primary ? Colors.white : context.g.primary),
                  ),
                )
              : Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: primary ? Colors.white : context.g.text)),
        ),
      );
}

/// "Today", "Yesterday" or "12 Dec 2026".
String _dayLabel(dynamic iso) {
  final d = DateTime.tryParse('$iso')?.toLocal();
  if (d == null) return 'Today';
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (days == 0) return 'Today';
  if (days == 1) return 'Yesterday';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]} ${d.year}';
}

class _FeedBubble extends StatelessWidget {
  const _FeedBubble({required this.a, required this.onAction});
  final J a;
  final void Function(String) onAction;
  @override
  Widget build(BuildContext context) {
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
    final video = deletedBy != null ? null : a['video_url'] as String?;
    final notes = '${data['notes'] ?? ''}';
    final author = '${a['author_name'] ?? data['title'] ?? 'Teacher'}';
    final hasMedia = photo != null || video != null;
    final maxW = MediaQuery.of(context).size.width * .72;

    Widget menu() => PopupMenuButton<String>(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          iconSize: 16,
          icon: const Icon(Icons.more_vert, size: 16, color: K.muted),
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: K.edge)),
          onSelected: onAction,
          itemBuilder: (_) => [
            PopupMenuItem(value: 'pin', child: Row(children: [Icon(Icons.push_pin_outlined, size: 14, color: pinned ? K.purple : null), const SizedBox(width: 8), Text(pinned ? 'Pinned' : 'Pin', style: const TextStyle(fontSize: 12))])),
            if (canEdit) const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit_outlined, size: 14), SizedBox(width: 8), Text('Edit', style: TextStyle(fontSize: 12))])),
            const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete_outline, size: 14, color: G.allergy), SizedBox(width: 8), Text('Delete', style: TextStyle(fontSize: 12, color: G.allergy))])),
          ],
        );

    Widget footer() => Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.end, children: [
          if (data['edited_at'] != null && deletedBy == null) Text('edited  ', style: K.body().copyWith(fontSize: 9.5, fontStyle: FontStyle.italic)),
          if (pinned && deletedBy == null) const Padding(padding: EdgeInsets.only(right: 3), child: Icon(Icons.push_pin, size: 10, color: K.purple)),
          Text(fmtTime(a['occurred_at']), style: K.body().copyWith(fontSize: 9.5)),
          const SizedBox(width: 3),
          const Icon(Icons.done_all, size: 12, color: K.purple),
        ]);

    final box = BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: K.edge, offset: Offset(0, 2))]);

    Widget card;
    if (deletedBy != null) {
      card = Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: box,
        child: Text('Message deleted by $deletedBy', style: K.body().copyWith(fontSize: 12, fontStyle: FontStyle.italic)),
      );
    } else if (!hasMedia) {
      // Compact text bubble that hugs its content.
      card = IntrinsicWidth(
        child: Container(
          constraints: BoxConstraints(minWidth: 110, maxWidth: maxW),
          padding: const EdgeInsets.fromLTRB(12, 8, 6, 7),
          decoration: box,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(author, overflow: TextOverflow.ellipsis, style: K.strong(12))),
              const SizedBox(width: 6),
              KTag(audience, bg: isAll ? K.lilac : const Color(0xFFD7F4EA), fg: isAll ? K.purple : const Color(0xFF065F46)),
              menu(),
            ]),
            if (notes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 8, top: 2),
                child: Text(notes, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: K.ink, height: 1.3)),
              ),
            Padding(padding: const EdgeInsets.only(right: 8, top: 3), child: footer()),
          ]),
        ),
      );
    } else {
      final viewerItem = GalleryItem(
        id: '${a['id']}',
        photoUrl: photo,
        videoUrl: video,
        caption: notes,
        author: author,
        audience: audience,
        dateLabel: fmtTime(a['occurred_at']),
      );
      card = Container(
        constraints: BoxConstraints(maxWidth: maxW),
        padding: const EdgeInsets.all(10),
        decoration: box,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${data['title'] ?? 'Classroom update'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: K.strong(12.5)),
                Text('$author · $audience', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: K.muted)),
              ]),
            ),
            menu(),
          ]),
          const SizedBox(height: 6),
          if (photo != null)
            GestureDetector(
              onTap: () => showMediaViewer(context, [viewerItem], 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CachedNetworkImage(
                  imageUrl: photo,
                  width: double.infinity,
                  height: 140,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(height: 140, color: const Color(0xFFF3E8D2)),
                ),
              ),
            ),
          if (video != null)
            GestureDetector(
              onTap: () => showMediaViewer(context, [viewerItem], 0),
              child: Container(
                height: 64,
                margin: EdgeInsets.only(top: photo != null ? 6 : 0),
                decoration: BoxDecoration(color: K.lilac, borderRadius: BorderRadius.circular(12)),
                child: const Center(
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.videocam_rounded, size: 18, color: K.purple),
                    SizedBox(width: 6),
                    Text('Video shared', style: TextStyle(fontFamily: K.font, fontSize: 12, fontWeight: FontWeight.w700, color: K.purple)),
                  ]),
                ),
              ),
            ),
          if (notes.isNotEmpty && notes != '${data['title']}')
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 6, 2, 0),
              child: Text(notes, style: const TextStyle(fontSize: 12.5, color: K.ink, height: 1.3)),
            ),
          const SizedBox(height: 4),
          Align(alignment: Alignment.centerRight, child: footer()),
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft, child: card),
    );
  }
}
