import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api.dart';
import '../../../core/format.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

class AdminBroadcastView extends ConsumerStatefulWidget {
  const AdminBroadcastView({super.key});
  @override
  ConsumerState<AdminBroadcastView> createState() => _AdminBroadcastViewState();
}

class _AdminBroadcastViewState extends ConsumerState<AdminBroadcastView> {
  String _mode = 'GROUP'; // 'GROUP' | 'DIRECT'
  final Set<String> _audiences = {'TEACHER'};
  final _titleC = TextEditingController();
  final _bodyC = TextEditingController();
  final _emailC = TextEditingController();
  bool _webPush = true;
  bool _scheduleLater = false;
  DateTime? _scheduledAt;
  bool _sending = false;
  String? _busyId;

  @override
  void dispose() {
    _titleC.dispose();
    _bodyC.dispose();
    _emailC.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDateTime(DateTime? initial) async {
    final now = DateTime.now();
    final init = initial ?? now.add(const Duration(hours: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: init.isBefore(now) ? now : init,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(init),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _send() async {
    final title = _titleC.text.trim();
    final body = _bodyC.text.trim();
    if (title.isEmpty || body.isEmpty) {
      toast(context, 'Enter a title and message.', error: true);
      return;
    }
    if (_mode == 'GROUP' && _audiences.isEmpty) {
      toast(context, 'Select at least one audience.', error: true);
      return;
    }
    if (_mode == 'DIRECT' && _emailC.text.trim().isEmpty) {
      toast(context, 'Enter a recipient email.', error: true);
      return;
    }
    if (_scheduleLater && _scheduledAt == null) {
      toast(context, 'Pick a date and time to schedule.', error: true);
      return;
    }

    setState(() => _sending = true);
    try {
      await ref.read(apiProvider).post('/broadcasts', {
        'mode': _mode,
        'title': title,
        'body': body,
        if (_mode == 'GROUP') 'audiences': _audiences.toList(),
        if (_mode == 'DIRECT') 'recipient_email': _emailC.text.trim(),
        'web_push': _webPush,
        if (_scheduleLater && _scheduledAt != null) 'scheduled_at': _scheduledAt!.toUtc().toIso8601String(),
      });
      _titleC.clear();
      _bodyC.clear();
      _emailC.clear();
      setState(() {
        _scheduleLater = false;
        _scheduledAt = null;
      });
      ref.invalidate(adminBroadcastsProvider);
      if (mounted) {
        toast(context, _scheduleLater ? 'Broadcast scheduled.' : 'Broadcast sent.');
      }
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _reschedule(J item) async {
    final picked = await _pickDateTime(null);
    if (picked == null) return;
    setState(() => _busyId = '${item['id']}');
    try {
      await ref.read(apiProvider).patch('/broadcasts/${item['id']}', {
        'scheduled_at': picked.toUtc().toIso8601String(),
      });
      ref.invalidate(adminBroadcastsProvider);
      if (mounted) toast(context, 'Broadcast rescheduled.');
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _cancel(J item) async {
    setState(() => _busyId = '${item['id']}');
    try {
      await ref.read(apiProvider).delete('/broadcasts/${item['id']}');
      ref.invalidate(adminBroadcastsProvider);
      if (mounted) toast(context, 'Scheduled broadcast cancelled.');
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final historyAsync = ref.watch(adminBroadcastsProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Broadcast', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(
          'Send school-wide announcements to Teachers or Parents.',
          style: TextStyle(fontSize: 12, color: g.muted),
        ),
        const SizedBox(height: 14),
        GCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Group')),
                      selected: _mode == 'GROUP',
                      onSelected: (_) => setState(() => _mode = 'GROUP'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Direct Email')),
                      selected: _mode == 'DIRECT',
                      onSelected: (_) => setState(() => _mode = 'DIRECT'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_mode == 'GROUP') ...[
                Text('Audience', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: g.muted)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final entry in const [('TEACHER', 'Teachers'), ('PARENT', 'Parents')])
                      FilterChip(
                        label: Text(entry.$2),
                        selected: _audiences.contains(entry.$1),
                        onSelected: (sel) => setState(() {
                          if (sel) {
                            _audiences.add(entry.$1);
                          } else if (_audiences.length > 1) {
                            _audiences.remove(entry.$1);
                          }
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ] else ...[
                TextField(
                  controller: _emailC,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(hintText: 'Recipient email address'),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _titleC,
                decoration: const InputDecoration(hintText: 'Announcement title'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _bodyC,
                maxLines: 3,
                decoration: const InputDecoration(hintText: 'Write your message...'),
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Web / Mobile Push Notification', style: TextStyle(fontSize: 13)),
                value: _webPush,
                onChanged: (v) => setState(() => _webPush = v),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Schedule for later', style: TextStyle(fontSize: 13)),
                value: _scheduleLater,
                onChanged: (v) async {
                  if (v) {
                    final picked = await _pickDateTime(_scheduledAt);
                    if (picked != null && mounted) {
                      setState(() {
                        _scheduleLater = true;
                        _scheduledAt = picked;
                      });
                    }
                  } else {
                    setState(() {
                      _scheduleLater = false;
                      _scheduledAt = null;
                    });
                  }
                },
              ),
              if (_scheduleLater && _scheduledAt != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'Scheduled: ${fmtDateTime(_scheduledAt!.toIso8601String())}',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: g.primary),
                  ),
                ),
              const SizedBox(height: 6),
              PillButton(
                label: _sending
                    ? 'Sending...'
                    : _scheduleLater
                        ? 'Schedule Broadcast'
                        : 'Send Broadcast',
                icon: Icons.campaign_outlined,
                expand: true,
                onTap: _sending ? null : _send,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Text('Recent & Scheduled', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        AsyncBody<List<J>>(
          value: historyAsync,
          skeleton: const SkeletonList(),
          onRetry: () => ref.invalidate(adminBroadcastsProvider),
          builder: (items) {
            if (items.isEmpty) {
              return const EmptyCard(
                icon: Icons.campaign_outlined,
                title: 'No broadcasts yet',
                subtitle: 'Sent and scheduled announcements will appear here.',
              );
            }
            return Column(
              children: items.map((b) {
                final status = '${b['status'] ?? 'SENT'}'.toUpperCase();
                final isScheduled = status == 'SCHEDULED';
                final busy = _busyId == '${b['id']}';
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: GCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('${b['title'] ?? 'Announcement'}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: isScheduled ? Colors.amber.withValues(alpha: .18) : g.primary.withValues(alpha: .12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                status,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: isScheduled ? Colors.amber.shade900 : g.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text('${b['body'] ?? ''}', style: TextStyle(fontSize: 13, color: g.muted)),
                        if (isScheduled && !busy) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              TextButton.icon(
                                onPressed: () => _reschedule(b),
                                icon: const Icon(Icons.schedule, size: 16),
                                label: const Text('Reschedule'),
                              ),
                              TextButton.icon(
                                onPressed: () => _cancel(b),
                                icon: const Icon(Icons.cancel_outlined, size: 16, color: G.allergy),
                                label: const Text('Cancel', style: TextStyle(color: G.allergy)),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}
