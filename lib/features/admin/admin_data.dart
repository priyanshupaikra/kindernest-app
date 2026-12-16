import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../widgets/common.dart';

typedef J = Map<String, dynamic>;

final adminViewProvider = StateProvider<String>((_) => 'overview');
final adminSearchProvider = StateProvider<String>((_) => '');
final adminMsgChannelProvider = StateProvider<String>((_) => 'PARENT');

final adminOverviewProvider = FutureProvider.autoDispose<J>((ref) async {
  final r = await ref.read(apiProvider).get('/admin/overview');
  return Map<String, dynamic>.from(r);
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
  return asList(r['invoices']);
});

final adminThreadsProvider = FutureProvider.autoDispose<List<J>>((ref) async {
  final r = await ref.read(apiProvider).get('/messages/threads');
  return asList(r['threads']);
});
