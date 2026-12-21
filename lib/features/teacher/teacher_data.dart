import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../widgets/common.dart';

typedef J = Map<String, dynamic>;

final roomsProvider = FutureProvider.autoDispose<List<J>>((ref) async {
  final r = await ref.read(apiProvider).get('/teacher/rooms');
  return asList(r['rooms']);
});

final rosterProvider = FutureProvider.autoDispose.family<List<J>, String>((ref, roomId) async {
  final r = await ref.read(apiProvider).get('/teacher/rooms/$roomId/roster');
  return asList(r['roster']);
});

final ratioProvider = FutureProvider.autoDispose.family<J, String>((ref, roomId) async {
  final r = await ref.read(apiProvider).get('/teacher/rooms/$roomId/ratio');
  return Map<String, dynamic>.from(r);
});

final activitiesProvider = FutureProvider.autoDispose<List<J>>((ref) async {
  final r = await ref.read(apiProvider).get('/activities');
  return asList(r['activities']);
});

final teacherThreadsProvider = FutureProvider.autoDispose<List<J>>((ref) async {
  refreshOnChatEvents(ref);
  final r = await ref.read(apiProvider).get('/messages/threads');
  return asList(r['threads']);
});

final pendingSyncProvider = StateProvider<int>((_) => 0);
final teacherViewProvider = StateProvider<String>((_) => 'home');
/// Chat menu: 'parent' (parents + class group) or 'admin' (1:1 with the school admin).
final teacherChatTabProvider = StateProvider<String>((_) => 'parent');
final activeRoomIdProvider = StateProvider<String?>((_) => null);
final teacherSearchProvider = StateProvider<String>((_) => '');

bool isIn(String? s) => s == 'CHECK_IN' || s == 'TRANSFER_IN';

final roomFeedProvider = FutureProvider.autoDispose.family<List<J>, String>((ref, roomId) async {
  final r = await ref.read(apiProvider).get('/activities', query: {'room_id': roomId});
  return asList(r['activities']);
});
