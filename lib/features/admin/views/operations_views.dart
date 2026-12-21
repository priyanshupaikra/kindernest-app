import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../../core/api.dart';
import '../../../core/format.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../widgets/common.dart';
import '../../../widgets/skeleton.dart';
import '../admin_data.dart';

class AdminSchedulesView extends ConsumerStatefulWidget {
  const AdminSchedulesView({super.key});
  @override
  ConsumerState<AdminSchedulesView> createState() => _AdminSchedulesViewState();
}

class _AdminSchedulesViewState extends ConsumerState<AdminSchedulesView> {
  String _day = 'Mon';
  String _selectedRoomId = '';
  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  int _toMinutes(String t) {
    final m24 = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(t.trim());
    if (m24 != null) return int.parse(m24.group(1)!) * 60 + int.parse(m24.group(2)!);
    final m12 = RegExp(r'^(\d{1,2}):(\d{2})\s*(AM|PM)$', caseSensitive: false).firstMatch(t.trim());
    if (m12 != null) {
      var h = int.parse(m12.group(1)!) % 12;
      if (m12.group(3)!.toUpperCase() == 'PM') h += 12;
      return h * 60 + int.parse(m12.group(2)!);
    }
    return 9999;
  }

  String _formatTime(String t) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(t.trim());
    if (m == null) return t;
    final h24 = int.parse(m.group(1)!);
    final min = m.group(2)!;
    final suffix = h24 >= 12 ? 'PM' : 'AM';
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    return '${h12.toString().padLeft(2, '0')}:$min $suffix';
  }

  TimeOfDay _parseTimeOfDay(String t) {
    final mins = _toMinutes(t);
    if (mins >= 9999) return const TimeOfDay(hour: 9, minute: 0);
    return TimeOfDay(hour: mins ~/ 60, minute: mins % 60);
  }

  String _to24h(TimeOfDay tod) =>
      '${tod.hour.toString().padLeft(2, '0')}:${tod.minute.toString().padLeft(2, '0')}';

  Future<void> _openEditor(List<J> rooms, J selectedRoom, {J? existing}) async {
    if (rooms.isEmpty) {
      toast(context, 'Create a class first.', error: true);
      return;
    }
    var roomId = '${existing?['room_id'] ?? ''}';
    if (!rooms.any((r) => '${r['id']}' == roomId)) {
      final byName = rooms.where((r) => '${r['name']}' == '${existing?['room'] ?? ''}');
      roomId = byName.isNotEmpty ? '${byName.first['id']}' : '${selectedRoom['id']}';
    }
    var day = _days.contains('${existing?['day'] ?? ''}') ? '${existing!['day']}' : _day;
    var startTime = existing != null ? _to24h(_parseTimeOfDay('${existing['time'] ?? '09:00'}')) : '09:00';
    var endTime = '${existing?['end_time'] ?? ''}'.isNotEmpty
        ? _to24h(_parseTimeOfDay('${existing!['end_time']}'))
        : '09:45';
    final blockC = TextEditingController(text: '${existing?['block'] ?? ''}');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'Add Schedule Activity' : 'Edit Schedule Activity'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: roomId,
                  decoration: const InputDecoration(labelText: 'Class'),
                  items: [
                    for (final r in rooms)
                      DropdownMenuItem(value: '${r['id']}', child: Text('${r['name']}')),
                  ],
                  onChanged: (v) {
                    if (v != null) setS(() => roomId = v);
                  },
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _days.map((d) {
                    final active = day == d;
                    return ChoiceChip(
                      label: Text(d),
                      selected: active,
                      onSelected: (_) => setS(() => day = d),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showTimePicker(context: ctx, initialTime: _parseTimeOfDay(startTime));
                          if (picked != null) setS(() => startTime = _to24h(picked));
                        },
                        icon: const Icon(Icons.schedule, size: 16),
                        label: Text('Start: ${_formatTime(startTime)}', style: const TextStyle(fontSize: 12)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: endTime.isNotEmpty ? _parseTimeOfDay(endTime) : const TimeOfDay(hour: 9, minute: 45),
                          );
                          if (picked != null) setS(() => endTime = _to24h(picked));
                        },
                        icon: const Icon(Icons.schedule_outlined, size: 16),
                        label: Text(
                          endTime.isEmpty ? 'End (opt)' : 'End: ${_formatTime(endTime)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: blockC,
                  decoration: const InputDecoration(hintText: 'What to do (e.g. Circle Time)'),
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
    if (ok != true || blockC.text.trim().isEmpty) return;

    final targetRoom = rooms.firstWhere((r) => '${r['id']}' == roomId, orElse: () => selectedRoom);
    final payload = {
      'day': day,
      'time': startTime,
      if (endTime.trim().isNotEmpty) 'end_time': endTime.trim(),
      'block': blockC.text.trim(),
      'room_id': targetRoom['id'],
      'room': targetRoom['name'],
    };

    try {
      if (existing == null) {
        await ref.read(apiProvider).post('/admin/schedules', payload);
      } else {
        await ref.read(apiProvider).patch('/admin/schedules/${existing['id']}', payload);
      }
      ref.invalidate(adminSchedulesProvider);
      ref.invalidate(adminSettingsProvider);
      setState(() {
        _day = day;
        _selectedRoomId = '${targetRoom['id']}';
      });
      if (mounted) toast(context, existing == null ? 'Activity added.' : 'Activity updated.');
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _deleteSlot(J slot) async {
    try {
      await ref.read(apiProvider).delete('/admin/schedules/${slot['id']}');
      ref.invalidate(adminSchedulesProvider);
      ref.invalidate(adminSettingsProvider);
      if (mounted) toast(context, 'Activity removed.');
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final roomsAsync = ref.watch(adminRoomsProvider);
    final schedAsync = ref.watch(adminSchedulesProvider);

    return AsyncBody<List<J>>(
      value: schedAsync,
      skeleton: const SkeletonList(),
      onRetry: () => ref.invalidate(adminSchedulesProvider),
      builder: (all) {
        final rooms = roomsAsync.maybeWhen(data: (r) => r, orElse: () => <J>[]);
        final selectedRoom = rooms.isEmpty
            ? null
            : rooms.firstWhere(
                (r) => '${r['id']}' == _selectedRoomId,
                orElse: () => rooms.first,
              );

        bool matchesRoom(J s) {
          if (selectedRoom == null) return false;
          return '${s['room_id'] ?? ''}' == '${selectedRoom['id']}' ||
              '${s['room'] ?? ''}' == '${selectedRoom['name']}';
        }

        final dayItems = all.where((b) => '${b['day'] ?? 'Mon'}' == _day && matchesRoom(b)).toList()
          ..sort((a, b) => _toMinutes('${a['time'] ?? ''}').compareTo(_toMinutes('${b['time'] ?? ''}')));

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text('Weekly Class Schedules', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                ),
                if (selectedRoom != null)
                  PillButton(label: '+ Add Activity', small: true, onTap: () => _openEditor(rooms, selectedRoom)),
              ],
            ),
            const SizedBox(height: 12),
            // Class pills (no "All Classes")
            if (rooms.isNotEmpty)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: rooms.map((rm) {
                    final active = '${rm['id']}' == '${selectedRoom?['id']}';
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('${rm['name']}'),
                        selected: active,
                        onSelected: (_) => setState(() => _selectedRoomId = '${rm['id']}'),
                      ),
                    );
                  }).toList(),
                ),
              ),
            const SizedBox(height: 10),
            // Day week row always below classes
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _days.map((d) {
                  final active = _day == d;
                  final count = all.where((b) => '${b['day'] ?? 'Mon'}' == d && matchesRoom(b)).length;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => setState(() => _day = d),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          gradient: active ? G.pillGradient : null,
                          color: active ? null : g.surfaceAlt,
                          border: active ? null : Border.all(color: g.border),
                        ),
                        child: Text(
                          count > 0 ? '$d $count' : d,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: active ? Colors.white : g.text,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),
            if (selectedRoom == null)
              const EmptyCard(
                icon: Icons.meeting_room_outlined,
                title: 'No classes yet',
                subtitle: 'Create a class first to set its weekly schedule.',
              )
            else if (dayItems.isEmpty)
              EmptyCard(
                icon: Icons.schedule_outlined,
                title: 'No schedule for $_day',
                subtitle: 'No routine blocks for ${selectedRoom['name']} on $_day.',
              )
            else
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: g.elevated,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: g.border),
                  boxShadow: g.cardShadow,
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < dayItems.length; i++) ...[
                      if (i > 0) Divider(height: 1, thickness: 1, color: g.border),
                      ListTile(
                        leading: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(color: g.primary.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
                          child: Text(
                            '${_formatTime('${dayItems[i]['time'] ?? ''}')}'
                            '${'${dayItems[i]['end_time'] ?? ''}'.isNotEmpty ? '–${_formatTime('${dayItems[i]['end_time']}')}' : ''}',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: g.primary),
                          ),
                        ),
                        title: Text('${dayItems[i]['block'] ?? ''}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        subtitle: Text('$_day · ${dayItems[i]['room'] ?? ''}', style: TextStyle(fontSize: 12, color: g.muted)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(Icons.edit_outlined, size: 18, color: g.muted),
                              onPressed: () => _openEditor(rooms, selectedRoom, existing: dayItems[i]),
                            ),
                            IconButton(
                              icon: Icon(Icons.delete_outline, size: 18, color: g.muted),
                              onPressed: () => _deleteSlot(dayItems[i]),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class AdminMenusView extends ConsumerStatefulWidget {
  const AdminMenusView({super.key});
  @override
  ConsumerState<AdminMenusView> createState() => _AdminMenusViewState();
}

class _AdminMenusViewState extends ConsumerState<AdminMenusView> {
  String _day = 'Mon';
  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  Future<void> _saveMenus(List<J> next, String msg) async {
    try {
      await ref.read(apiProvider).patch('/admin/settings', {'menus': next});
      ref.invalidate(adminSettingsProvider);
      if (mounted) toast(context, msg);
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _openMealDialog(List<J> all, {J? existing}) async {
    var day = _days.contains('${existing?['day'] ?? ''}') ? '${existing!['day']}' : _day;
    final mealC = TextEditingController(text: '${existing?['meal'] ?? 'Morning Snack'}');
    final itemsC = TextEditingController(text: '${existing?['items'] ?? ''}');
    final allergenC = TextEditingController(text: '${existing?['allergen'] ?? ''}');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'Add Meal' : 'Edit Meal'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _days.map((d) => ChoiceChip(
                    label: Text(d),
                    selected: day == d,
                    onSelected: (_) => setS(() => day = d),
                  )).toList(),
                ),
                const SizedBox(height: 10),
                TextField(controller: mealC, decoration: const InputDecoration(hintText: 'Meal (e.g. Hot Lunch)')),
                const SizedBox(height: 10),
                TextField(controller: itemsC, maxLines: 2, decoration: const InputDecoration(hintText: 'Food items')),
                const SizedBox(height: 10),
                TextField(controller: allergenC, decoration: const InputDecoration(hintText: 'Allergen note (optional)')),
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
    if (ok != true || mealC.text.trim().isEmpty || itemsC.text.trim().isEmpty) return;

    final entry = <String, dynamic>{
      'id': existing?['id'] ?? 'menu-${DateTime.now().microsecondsSinceEpoch}',
      'day': day,
      'meal': mealC.text.trim(),
      'items': itemsC.text.trim(),
      if (allergenC.text.trim().isNotEmpty) 'allergen': allergenC.text.trim(),
    };
    final next = existing == null
        ? [...all, entry]
        : all.map((m) => m['id'] == existing['id'] ? entry : m).toList();
    setState(() => _day = day);
    await _saveMenus(next, existing == null ? 'Meal added for $day.' : 'Meal updated.');
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final settingsAsync = ref.watch(adminSettingsProvider);

    return AsyncBody<J>(
      value: settingsAsync,
      skeleton: const SkeletonList(),
      onRetry: () => ref.invalidate(adminSettingsProvider),
      builder: (data) {
        final allMeals = asList(data['menus']);
        final dayMeals = allMeals.where((m) => '${m['day'] ?? 'Mon'}' == _day).toList();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Weekly Menus', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _days.map((d) {
                        final active = _day == d;
                        final count = allMeals.where((m) => '${m['day'] ?? 'Mon'}' == d).length;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () => setState(() => _day = d),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                gradient: active ? G.pillGradient : null,
                                color: active ? null : g.surfaceAlt,
                                border: active ? null : Border.all(color: g.border),
                              ),
                              child: Text(
                                count > 0 ? '$d $count' : d,
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: active ? Colors.white : g.text),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PillButton(label: '+ Add Meal', small: true, onTap: () => _openMealDialog(allMeals)),
              ],
            ),
            const SizedBox(height: 14),
            if (dayMeals.isEmpty)
              EmptyCard(
                icon: Icons.restaurant_menu_outlined,
                title: 'No meals set for $_day',
                subtitle: 'Use + Add Meal above to publish meals for $_day.',
              )
            else
              ...dayMeals.map((m) {
                final allergen = '${m['allergen'] ?? ''}'.trim();
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: GCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text('${m['meal'] ?? 'Meal'}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
                            if (allergen.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(color: G.warning.withValues(alpha: .14), borderRadius: BorderRadius.circular(999)),
                                child: Text('Allergen: $allergen', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: G.warning)),
                              ),
                            IconButton(
                              icon: Icon(Icons.edit_outlined, size: 18, color: g.muted),
                              onPressed: () => _openMealDialog(allMeals, existing: m),
                            ),
                            IconButton(
                              icon: Icon(Icons.delete_outline, size: 18, color: g.muted),
                              onPressed: () => _saveMenus(allMeals.where((x) => x['id'] != m['id']).toList(), 'Meal removed.'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text('${m['items'] ?? ''}', style: TextStyle(fontSize: 13, color: g.muted)),
                      ],
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}

class AdminExpensesView extends ConsumerStatefulWidget {
  const AdminExpensesView({super.key});
  @override
  ConsumerState<AdminExpensesView> createState() => _AdminExpensesViewState();
}

class _AdminExpensesViewState extends ConsumerState<AdminExpensesView> {
  Future<void> _saveExpenses(List<J> next) async {
    try {
      await ref.read(apiProvider).patch('/admin/settings', {'expenses': next});
      ref.invalidate(adminSettingsProvider);
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _addExpense(List<J> all) async {
    final titleC = TextEditingController();
    final amtC = TextEditingController();
    final catC = TextEditingController(text: 'Supplies');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Expense'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleC, decoration: const InputDecoration(hintText: 'Expense Title')),
            const SizedBox(height: 10),
            TextField(controller: catC, decoration: const InputDecoration(hintText: 'Category')),
            const SizedBox(height: 10),
            TextField(controller: amtC, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Amount (INR)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
        ],
      ),
    );
    if (ok != true || titleC.text.trim().isEmpty) return;
    final amt = int.tryParse(amtC.text.trim()) ?? 0;
    final now = DateTime.now();
    await _saveExpenses([
      {
        'id': 'exp-${now.microsecondsSinceEpoch}',
        'title': titleC.text.trim(),
        'category': catC.text.trim().isEmpty ? 'General' : catC.text.trim(),
        'date': '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
        'amount': amt,
      },
      ...all,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final settingsAsync = ref.watch(adminSettingsProvider);

    return AsyncBody<J>(
      value: settingsAsync,
      skeleton: const SkeletonList(),
      onRetry: () => ref.invalidate(adminSettingsProvider),
      builder: (data) {
        final items = asList(data['expenses']);
        final total = items.fold<num>(0, (s, e) => s + ((e['amount'] ?? 0) as num));
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Expenses (${items.length})', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                PillButton(label: '+ Log Expense', small: true, onTap: () => _addExpense(items)),
              ],
            ),
            const SizedBox(height: 12),
            GCard(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Total Logged', style: TextStyle(fontSize: 13, color: g.muted)),
                  Text(fmtMoney(total * 100), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              const EmptyCard(
                icon: Icons.account_balance_wallet_outlined,
                title: 'No expenses logged',
                subtitle: 'Tap + Log Expense to record campus expenses.',
              )
            else
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: g.surfaceAlt,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: g.border),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) Divider(height: 1, thickness: 1, color: g.border),
                      ListTile(
                        title: Text('${items[i]['title'] ?? ''}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        subtitle: Text('${items[i]['category'] ?? ''} · ${items[i]['date'] ?? ''}', style: TextStyle(fontSize: 12, color: g.muted)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(fmtMoney(((items[i]['amount'] ?? 0) as num) * 100), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                            IconButton(
                              icon: Icon(Icons.delete_outline, size: 18, color: g.muted),
                              onPressed: () => _saveExpenses(items.where((x) => x['id'] != items[i]['id']).toList()),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class AdminPaperworkView extends ConsumerWidget {
  const AdminPaperworkView({super.key});

  Future<void> _savePaperwork(BuildContext context, WidgetRef ref, List<J> next) async {
    try {
      await ref.read(apiProvider).patch('/admin/settings', {'paperwork': next});
      ref.invalidate(adminSettingsProvider);
    } on ApiError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _addForm(BuildContext context, WidgetRef ref, List<J> all) async {
    final titleC = TextEditingController();
    final pctC = TextEditingController(text: '100');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Form'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleC, decoration: const InputDecoration(hintText: 'Form Title')),
            const SizedBox(height: 10),
            TextField(controller: pctC, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Completion % (0-100)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
        ],
      ),
    );
    if (ok != true || titleC.text.trim().isEmpty) return;
    final pct = (int.tryParse(pctC.text.trim()) ?? 0).clamp(0, 100);
    await _savePaperwork(context, ref, [
      ...all,
      {'id': 'pw-${DateTime.now().microsecondsSinceEpoch}', 'title': titleC.text.trim(), 'completion_pct': pct},
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.g;
    final settingsAsync = ref.watch(adminSettingsProvider);

    return AsyncBody<J>(
      value: settingsAsync,
      skeleton: const SkeletonList(),
      onRetry: () => ref.invalidate(adminSettingsProvider),
      builder: (data) {
        final forms = asList(data['paperwork']);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Paperwork & Forms', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                PillButton(label: '+ Add Form', small: true, onTap: () => _addForm(context, ref, forms)),
              ],
            ),
            const SizedBox(height: 12),
            if (forms.isEmpty)
              const EmptyCard(
                icon: Icons.folder_outlined,
                title: 'No forms yet',
                subtitle: 'Tap + Add Form to track parent paperwork.',
              )
            else
              ...forms.map((f) {
                final pct = ((f['completion_pct'] ?? 0) as num).clamp(0, 100);
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: GCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text('${f['title'] ?? 'Form'}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
                            Text('${pct.round()}%', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: g.primary)),
                            IconButton(
                              icon: Icon(Icons.delete_outline, size: 18, color: g.muted),
                              onPressed: () => _savePaperwork(context, ref, forms.where((x) => x['id'] != f['id']).toList()),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: pct / 100.0,
                            minHeight: 7,
                            backgroundColor: g.surface,
                            valueColor: AlwaysStoppedAnimation<Color>(g.primary),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}

class AdminExportView extends ConsumerStatefulWidget {
  const AdminExportView({super.key});
  @override
  ConsumerState<AdminExportView> createState() => _AdminExportViewState();
}

class _AdminExportViewState extends ConsumerState<AdminExportView> {
  String _tab = 'students';
  bool _exporting = false;

  Future<void> _exportPdf({
    required String title,
    required String filename,
    required List<({String heading, List<String> headers, List<List<String>> rows})> sections,
  }) async {
    setState(() => _exporting = true);
    try {
      final orgName = ref.read(authStateProvider).session?.orgName ?? 'Play School';
      final doc = pw.Document();
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          build: (_) => [
            pw.Text(orgName.isEmpty ? 'Play School' : orgName,
                style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 2),
            pw.Text(title, style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700)),
            pw.SizedBox(height: 16),
            for (final sec in sections) ...[
              pw.Text(sec.heading, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 6),
              if (sec.rows.isEmpty)
                pw.Text('No records.', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600))
              else
                pw.TableHelper.fromTextArray(
                  headers: sec.headers,
                  data: sec.rows,
                  headerStyle: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                  headerDecoration: const pw.BoxDecoration(color: PdfColors.deepPurple600),
                  cellStyle: const pw.TextStyle(fontSize: 9),
                  cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                ),
              pw.SizedBox(height: 16),
            ],
          ],
        ),
      );
      final bytes = await doc.save();
      await Printing.sharePdf(bytes: bytes, filename: filename);
    } catch (e) {
      if (mounted) toast(context, 'Could not generate PDF.', error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final students = ref.watch(adminStudentsProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);
    final staff = ref.watch(adminStaffProvider).maybeWhen(data: (d) => d, orElse: () => <J>[]);
    final parents = <({String name, String relation, String student, String contact})>[];
    for (final s in students) {
      final sName = '${s['first_name']} ${s['last_name'] ?? ''}'.trim();
      for (final p in asList(s['parents'])) {
        parents.add((
          name: '${p['full_name'] ?? 'Parent'}',
          relation: '${p['relation'] ?? 'Parent'}',
          student: sName,
          contact: [p['phone'], p['email']].where((e) => e != null && '$e'.trim().isNotEmpty).join(' · '),
        ));
      }
    }

    final studentRows = students
        .map((s) => [
              '${s['first_name']} ${s['last_name'] ?? ''}'.trim(),
              '${s['student_code'] ?? ''}',
              '${(s['room'] as Map?)?['name'] ?? 'Unassigned'}',
              '${s['status'] ?? 'ACTIVE'}',
            ])
        .toList();
    final parentRows = parents.map((p) => [p.name, p.relation, p.student, p.contact]).toList();
    final staffRows = staff
        .map((t) => [
              '${t['full_name'] ?? ''}',
              '${t['email'] ?? ''}',
              '${t['role'] ?? 'TEACHER'}',
              '${t['status'] ?? 'ACTIVE'}',
            ])
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Export PDF', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            PillButton(
              label: _exporting ? 'Exporting...' : 'Export All PDF',
              icon: Icons.picture_as_pdf_outlined,
              small: true,
              onTap: _exporting
                  ? null
                  : () => _exportPdf(
                        title: 'Complete School Directory',
                        filename: 'school-directory.pdf',
                        sections: [
                          (heading: 'Students (${students.length})', headers: ['Name', 'Code', 'Class', 'Status'], rows: studentRows),
                          (heading: 'Parents (${parents.length})', headers: ['Name', 'Relation', 'Student', 'Contact'], rows: parentRows),
                          (heading: 'Teachers (${staff.length})', headers: ['Name', 'Email', 'Role', 'Status'], rows: staffRows),
                        ],
                      ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final item in [
              ('students', 'Students', students.length),
              ('parents', 'Parents', parents.length),
              ('teachers', 'Teachers', staff.length),
            ])
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: item.$1 == 'teachers' ? 0 : 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => setState(() => _tab = item.$1),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _tab == item.$1 ? g.primary.withValues(alpha: .12) : g.surfaceAlt,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _tab == item.$1 ? g.primary : g.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.$2, style: TextStyle(fontSize: 11.5, color: g.muted, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text('${item.$3}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PillButton(
              label: 'Students PDF',
              icon: Icons.download_outlined,
              small: true,
              onTap: _exporting
                  ? null
                  : () => _exportPdf(
                        title: 'Students Directory',
                        filename: 'students.pdf',
                        sections: [(heading: 'Students (${students.length})', headers: ['Name', 'Code', 'Class', 'Status'], rows: studentRows)],
                      ),
            ),
            PillButton(
              label: 'Teachers PDF',
              icon: Icons.download_outlined,
              small: true,
              onTap: _exporting
                  ? null
                  : () => _exportPdf(
                        title: 'Teachers Directory',
                        filename: 'teachers.pdf',
                        sections: [(heading: 'Teachers (${staff.length})', headers: ['Name', 'Email', 'Role', 'Status'], rows: staffRows)],
                      ),
            ),
            PillButton(
              label: 'Parents PDF',
              icon: Icons.download_outlined,
              small: true,
              onTap: _exporting
                  ? null
                  : () => _exportPdf(
                        title: 'Parents Directory',
                        filename: 'parents.pdf',
                        sections: [(heading: 'Parents (${parents.length})', headers: ['Name', 'Relation', 'Student', 'Contact'], rows: parentRows)],
                      ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: g.surfaceAlt,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: g.border),
          ),
          child: Column(
            children: [
              if (_tab == 'students')
                for (var i = 0; i < studentRows.length; i++) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, color: g.border),
                  ListTile(
                    title: Text(studentRows[i][0], style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: Text('${studentRows[i][1]} · ${studentRows[i][2]}', style: TextStyle(fontSize: 12, color: g.muted)),
                    trailing: Text(studentRows[i][3], style: TextStyle(fontSize: 11, color: g.muted)),
                  ),
                ]
              else if (_tab == 'parents')
                for (var i = 0; i < parentRows.length; i++) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, color: g.border),
                  ListTile(
                    title: Text('${parentRows[i][0]} (${parentRows[i][1]})', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: Text('${parentRows[i][2]}${parentRows[i][3].isNotEmpty ? ' · ${parentRows[i][3]}' : ''}',
                        style: TextStyle(fontSize: 12, color: g.muted)),
                  ),
                ]
              else
                for (var i = 0; i < staffRows.length; i++) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, color: g.border),
                  ListTile(
                    title: Text(staffRows[i][0], style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: Text('${staffRows[i][1]} · ${staffRows[i][2]}', style: TextStyle(fontSize: 12, color: g.muted)),
                    trailing: Text(staffRows[i][3], style: TextStyle(fontSize: 11, color: g.muted)),
                  ),
                ],
            ],
          ),
        ),
      ],
    );
  }
}
