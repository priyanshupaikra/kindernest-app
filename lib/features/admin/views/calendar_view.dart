import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/api.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

class AdminCalendarView extends ConsumerStatefulWidget {
  const AdminCalendarView({super.key});
  @override
  ConsumerState<AdminCalendarView> createState() => _AdminCalendarViewState();
}

class _AdminCalendarViewState extends ConsumerState<AdminCalendarView> {
  late DateTime _month;
  late String _selectedIso;

  static const _categories = [
    'School Event',
    'Holiday',
    'Family Event',
    'Academic',
    'Compliance',
  ];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month, 1);
    _selectedIso = _toIso(now);
  }

  String _toIso(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Color _catColor(String cat, G g) => switch (cat) {
        'Holiday' => G.allergy,
        'Family Event' => g.primary,
        'Academic' => G.success,
        'Compliance' => G.warning,
        _ => g.primary,
      };

  Future<void> _openEventDialog({J? existing}) async {
    final titleC = TextEditingController(text: '${existing?['title'] ?? ''}');
    final descC = TextEditingController(text: '${existing?['description'] ?? ''}');
    var cat = _categories.contains('${existing?['category'] ?? ''}')
        ? '${existing!['category']}'
        : 'School Event';
    var date = DateTime.tryParse('${existing?['date'] ?? _selectedIso}') ?? DateTime.now();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'Add Event / Holiday' : 'Edit Event'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleC,
                  decoration: const InputDecoration(hintText: 'Event title'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: cat,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    for (final c in _categories) DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) {
                    if (v != null) setS(() => cat = v);
                  },
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) setS(() => date = picked);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Date'),
                    child: Text(_toIso(date)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descC,
                  maxLines: 2,
                  decoration: const InputDecoration(hintText: 'Description (optional)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(existing == null ? 'Add' : 'Save')),
          ],
        ),
      ),
    );
    if (ok != true || titleC.text.trim().isEmpty) return;

    final iso = _toIso(date);
    try {
      if (existing == null) {
        await ref.read(apiProvider).post('/admin/calendar', {
          'event_date': iso,
          'title': titleC.text.trim(),
          'category': cat,
          if (descC.text.trim().isNotEmpty) 'description': descC.text.trim(),
        });
      } else {
        await ref.read(apiProvider).patch('/admin/calendar/${existing['id']}', {
          'date': iso,
          'title': titleC.text.trim(),
          'category': cat,
          if (descC.text.trim().isNotEmpty) 'description': descC.text.trim(),
        });
      }
      ref.invalidate(adminCalendarProvider);
      setState(() {
        _selectedIso = iso;
        _month = DateTime(date.year, date.month, 1);
      });
      if (mounted) toast(context, existing == null ? 'Event added to school calendar.' : 'Event updated.');
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _deleteEvent(J ev) async {
    try {
      await ref.read(apiProvider).delete('/admin/calendar/${ev['id']}');
      ref.invalidate(adminCalendarProvider);
      if (mounted) toast(context, 'Event removed.');
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final todayIso = _toIso(DateTime.now());
    final monthLabel = DateFormat('MMMM y').format(_month);
    final daysInMonth = DateUtils.getDaysInMonth(_month.year, _month.month);
    final startWeekday = _month.weekday % 7; // Sun = 0 .. Sat = 6
    final totalCells = ((startWeekday + daysInMonth + 6) ~/ 7) * 7;

    return AsyncBody<List<J>>(
      value: ref.watch(adminCalendarProvider),
      skeleton: const SkeletonList(),
      onRetry: () => ref.invalidate(adminCalendarProvider),
      builder: (events) {
        final byDate = <String, List<J>>{};
        for (final ev in events) {
          final d = '${ev['date'] ?? ''}';
          byDate.putIfAbsent(d, () => []).add(ev);
        }
        final selectedEvents = byDate[_selectedIso] ?? const <J>[];
        final selectedDateObj = DateTime.tryParse(_selectedIso);
        final selectedLabel = selectedDateObj == null
            ? _selectedIso
            : DateFormat('EEEE, MMM d, y').format(selectedDateObj);

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(adminCalendarProvider),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Header + Month Switcher
              Row(
                children: [
                  const Expanded(
                    child: Text('Common School Calendar', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                  ),
                  PillButton(
                    label: 'Today',
                    small: true,
                    onTap: () {
                      final now = DateTime.now();
                      setState(() {
                        _month = DateTime(now.year, now.month, 1);
                        _selectedIso = _toIso(now);
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1, 1)),
                  ),
                  Text(monthLabel, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1, 1)),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Monthly Grid
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: g.elevated,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: g.border),
                  boxShadow: g.cardShadow,
                ),
                child: Column(
                  children: [
                    Container(
                      color: g.surface,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          for (final wd in const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'])
                            Expanded(
                              child: Center(
                                child: Text(
                                  wd.toUpperCase(),
                                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: g.muted),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: g.border),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: totalCells,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        childAspectRatio: 0.95,
                      ),
                      itemBuilder: (_, idx) {
                        final dayNum = idx - startWeekday + 1;
                        if (dayNum < 1 || dayNum > daysInMonth) {
                          return Container(
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: g.border.withValues(alpha: .5)),
                                bottom: BorderSide(color: g.border.withValues(alpha: .5)),
                              ),
                            ),
                          );
                        }
                        final iso = _toIso(DateTime(_month.year, _month.month, dayNum));
                        final dayEvents = byDate[iso] ?? const <J>[];
                        final isSelected = iso == _selectedIso;
                        final isToday = iso == todayIso;

                        return InkWell(
                          onTap: () => setState(() => _selectedIso = iso),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? g.primary.withValues(alpha: .12)
                                  : isToday
                                      ? g.surface
                                      : null,
                              border: Border(
                                right: BorderSide(color: g.border.withValues(alpha: .5)),
                                bottom: BorderSide(color: g.border.withValues(alpha: .5)),
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  alignment: Alignment.center,
                                  decoration: isToday
                                      ? BoxDecoration(gradient: G.pillGradient, shape: BoxShape.circle)
                                      : null,
                                  child: Text(
                                    '$dayNum',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: isToday || isSelected ? FontWeight.w700 : FontWeight.w500,
                                      color: isToday ? Colors.white : (isSelected ? g.primary : g.text),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                if (dayEvents.isNotEmpty)
                                  Wrap(
                                    spacing: 3,
                                    children: [
                                      for (final ev in dayEvents.take(3))
                                        Container(
                                          width: 5,
                                          height: 5,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: _catColor('${ev['category'] ?? ''}', g),
                                          ),
                                        ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Selected Date Events Panel
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(selectedLabel, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        Text(
                          '${selectedEvents.length} ${selectedEvents.length == 1 ? 'event' : 'events'}',
                          style: TextStyle(fontSize: 12, color: g.muted),
                        ),
                      ],
                    ),
                  ),
                  PillButton(
                    label: '+ Add Event',
                    small: true,
                    onTap: () => _openEventDialog(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (selectedEvents.isEmpty)
                EmptyCard(
                  icon: Icons.event_available_outlined,
                  title: 'No events on $selectedLabel',
                  subtitle: 'Tap + Add Event to schedule a holiday or school event.',
                )
              else
                ...selectedEvents.map((ev) {
                  final cat = '${ev['category'] ?? 'School Event'}';
                  final desc = '${ev['description'] ?? ''}'.trim();
                  final color = _catColor(cat, g);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: GCard(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: .14),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(cat, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color)),
                                ),
                                const SizedBox(height: 6),
                                Text('${ev['title'] ?? ''}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                                if (desc.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(desc, style: TextStyle(fontSize: 12.5, color: g.muted)),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.edit_outlined, size: 18, color: g.muted),
                            onPressed: () => _openEventDialog(existing: ev),
                          ),
                          IconButton(
                            icon: Icon(Icons.delete_outline, size: 18, color: g.muted),
                            onPressed: () => _deleteEvent(ev),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}
