import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'offline_queue.dart';
import 'session.dart';

final sessionStoreProvider = Provider((_) => SessionStore());

/// Notifies go_router when auth state changes.
class AuthState extends ChangeNotifier {
  Session? session;
  bool loaded = false;
  void set(Session? s) {
    session = s;
    loaded = true;
    notifyListeners();
  }
}

final authStateProvider = Provider((_) => AuthState());

final apiProvider = Provider<Api>((ref) {
  final auth = ref.read(authStateProvider);
  final store = ref.read(sessionStoreProvider);
  final api = Api(store, onSessionExpired: () async {
    await store.clear();
    auth.set(null);
  });
  return api;
});

final offlineQueueProvider = Provider((_) => OfflineQueue());

class AuthController {
  AuthController(this.ref);
  final Ref ref;

  Api get _api => ref.read(apiProvider);

  Future<void> restore() async {
    final s = await ref.read(sessionStoreProvider).load();
    _api.session = s;
    ref.read(authStateProvider).set(s);
    if (s != null) {
      try {
        await _hydrate(s);
      } catch (_) {}
    }
  }

  Future<void> _hydrate(Session s) async {
    final me = await _api.get('/me');
    s
      ..role = me['role'] ?? s.role
      ..fullName = me['user']?['fullName'] ?? s.fullName
      ..branchName = me['branch_name'] ?? ''
      ..orgName = me['organization_name'] ?? ''
      ..userId = me['user']?['id'] ?? s.userId
      ..branchId = me['branch_id']
      ..roomIds = List<String>.from(me['assigned_room_ids'] ?? const [])
      ..parentRelation = me['parent_relation'];
    await ref.read(sessionStoreProvider).save(s);
    ref.read(authStateProvider).set(s);
  }

  /// Step 1 of OTP sign-in: ask the server to dispatch a code.
  Future<void> sendOtp({String? email, String? phone}) async {
    await _api.post('/auth/otp', {
      if (email != null && email.isNotEmpty) 'email': email,
      if (phone != null && phone.isNotEmpty) 'phone': phone,
    });
  }

  Future<void> login({String? email, String? phone, String? password, String? otp}) async {
    final r = await _api.post('/auth/login', {
      if (email != null && email.isNotEmpty) 'email': email,
      if (phone != null && phone.isNotEmpty) 'phone': phone,
      if (password != null) 'password': password,
      if (otp != null) 'otp': otp,
    });
    final s = Session(accessToken: r['access_token'], refreshToken: r['refresh_token']);
    _api.session = s;
    await _hydrate(s);
    if (s.appRole == AppRole.unsupported) {
      await logout();
      throw ApiError('UNSUPPORTED_ROLE',
          'This account type (${s.role}) is not supported in the mobile app. Use a Teacher/Staff or Parent account.');
    }
  }

  Future<void> logout() async {
    _api.session = null;
    await ref.read(sessionStoreProvider).clear();
    ref.read(authStateProvider).set(null);
  }
}

final authControllerProvider = Provider((ref) => AuthController(ref));
