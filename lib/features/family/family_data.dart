import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../widgets/common.dart';

typedef J = Map<String, dynamic>;

Future<J> _getMap(Ref ref, String path) async => Map<String, dynamic>.from(await ref.read(apiProvider).get(path));

final childrenProvider = FutureProvider.autoDispose<List<J>>((ref) async {
  final r = await _getMap(ref, '/family/status');
  return asList(r['children']);
});

final feedProvider = FutureProvider.autoDispose<J>((ref) => _getMap(ref, '/family/feed'));
final galleryProvider = FutureProvider.autoDispose<List<J>>((ref) async => asList((await _getMap(ref, '/family/gallery'))['items']));
final invoicesProvider = FutureProvider.autoDispose<J>((ref) {
  refreshOnEvents(ref, {'invoice.updated'});
  return _getMap(ref, '/family/billing/invoices');
});
final familyThreadsProvider = FutureProvider.autoDispose<List<J>>((ref) async {
  refreshOnChatEvents(ref);
  return asList((await _getMap(ref, '/family/threads'))['threads']);
});
final menuProvider = FutureProvider.autoDispose<J>((ref) => _getMap(ref, '/family/menu'));
final classScheduleProvider = FutureProvider.autoDispose<J>((ref) => _getMap(ref, '/family/schedule'));
final learningProvider = FutureProvider.autoDispose<List<J>>((ref) async => asList((await _getMap(ref, '/family/learning/week'))['items']));
final pickupsProvider = FutureProvider.autoDispose.family<List<J>, String>((ref, sid) async => asList((await _getMap(ref, '/family/students/$sid/pickups'))['pickups']));
final allergiesProvider = FutureProvider.autoDispose.family<List<J>, String>((ref, sid) async => asList((await _getMap(ref, '/family/students/$sid/allergies'))['allergies']));
