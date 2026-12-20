import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../widgets/common.dart';

typedef J = Map<String, dynamic>;

final adminViewProvider = StateProvider<String>((_) => 'overview');
final adminSearchProvider = StateProvider<String>((_) => '');
final adminMsgChannelProvider = StateProvider<String>((_) => 'PARENT');

/// There is no `/admin/overview` endpoint on the backend (the web portal builds
/// its Home tab from the individual list endpoints), so do the same here.
final adminOverviewProvider = FutureProvider.autoDispose<J>((ref) async {
  final api = ref.read(apiProvider);
  final results = await Future.wait<dynamic>([
    api.get('/admin/students'),
    api.get('/admin/rooms'),
    api.get('/staff'),
    api.get('/billing/invoices'),
    // Attendance is best-effort: don't fail the whole dashboard without it.
    api.get('/attendance/today').catchError((_) => <String, dynamic>{'events': []}),
  ]);
  final students = asList(results[0]['students']);
  final rooms = asList(results[1]['rooms']);
  final staff = asList(results[2]['staff']);
  final invoices = asList(results[3]['items'] ?? results[3]['invoices']);
  final events = asList(results[4]['events']); // newest first

  // Latest event per student decides whether they are currently checked in.
  final latest = <String, String>{};
  for (final e in events) {
    latest.putIfAbsent('${e['studentId']}', () => '${e['type']}');
  }
  final checkedIn = latest.values.where((t) => t == 'CHECK_IN' || t == 'TRANSFER_IN').length;

  final open = invoices.where((i) {
    final st = '${i['status']}'.toUpperCase();
    return st == 'ISSUED' || st == 'OVERDUE' || st == 'PARTIALLY_PAID';
  }).toList();
  final outstanding = open.fold<num>(
    0,
    (sum, i) => sum + ((i['balance_minor'] ?? i['total_minor'] ?? 0) as num),
  );

  return {
    'kpis': {
      'checked_in_students': checkedIn,
      'total_students': students.length,
      'rooms': rooms.length,
      'staff': staff.length,
      'open_invoices': open.length,
      'outstanding_minor': outstanding,
    },
  };
});

final adminStudentsProvider = FutureProvider.autoDispose<List<J>>((ref) async {
  final r = await ref.read(apiProvider).get('/admin/students');
  return asList(r['students']);
});

final adminRoomsProvider = FutureProvider.autoDispose<List<J>>((ref) async {
  final r = await ref.read(apiProvider).get('/admin/rooms');
  return asList(r['rooms']);
});

final adminStaffProvider = FutureProvider.autoDispose<List<J>>((ref) async {
  final r = await ref.read(apiProvider).get('/staff');
  return asList(r['staff']);
});

final adminInvoicesProvider = FutureProvider.autoDispose<List<J>>((ref) async {
  final r = await ref.read(apiProvider).get('/billing/invoices');
  return asList(r['items'] ?? r['invoices']);
});

final adminThreadsProvider = FutureProvider.autoDispose<List<J>>((ref) async {
  final r = await ref.read(apiProvider).get('/messages/threads');
  return asList(r['threads']);
});

final adminLearningProvider = FutureProvider.autoDispose<List<J>>((ref) async {
  final r = await ref.read(apiProvider).get('/admin/learning');
  return asList(r['items']);
});

final adminSubscriptionStatusProvider = FutureProvider.autoDispose<J>((ref) async {
  final r = await ref.read(apiProvider).get('/subscription/status');
  return Map<String, dynamic>.from(r);
});

final adminSubscriptionPlansProvider = FutureProvider.autoDispose<List<J>>((ref) async {
  final r = await ref.read(apiProvider).get('/subscription/plans');
  return asList(r['plans']);
});
