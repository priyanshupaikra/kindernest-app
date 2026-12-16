import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'api.dart';

/// Offline-first classroom writes (AGENTS.md rule 5): every write carries a
/// UUIDv7 client_event_id and syncs idempotently via POST /teacher/sync.
class OfflineQueue {
  static const _key = 'teacher_sync_queue';
  static const _uuid = Uuid();

  static String newEventId() => _uuid.v7();

  Future<List<Map<String, dynamic>>> pending() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw == null) return [];
    return List<Map<String, dynamic>>.from(jsonDecode(raw));
  }

  Future<void> _save(List<Map<String, dynamic>> l) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode(l));
  }

  Future<void> enqueue(String kind, Map<String, dynamic> payload) async {
    final l = await pending();
    final id = newEventId();
    l.add({
      'client_event_id': id,
      'kind': kind,
      'payload': {...payload, 'client_event_id': id},
      'occurred_at': DateTime.now().toUtc().toIso8601String(),
    });
    await _save(l);
  }

  /// Returns number of events still pending after the attempt.
  Future<int> flush(Api api) async {
    final l = await pending();
    if (l.isEmpty) return 0;
    for (var i = 0; i < l.length; i += 100) {
      final chunk = l.sublist(i, i + 100 > l.length ? l.length : i + 100);
      try {
        await api.post('/teacher/sync', {'events': chunk});
      } on ApiError catch (e) {
        if (e.isNetwork || (e.status ?? 500) >= 500) return l.length - i;
        // 4xx: drop poison events so they don't block the queue forever.
      }
    }
    await _save([]);
    return 0;
  }
}
