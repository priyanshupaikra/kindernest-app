import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum AppRole { admin, teacher, parent, unsupported }

AppRole roleFromApi(String? r) {
  switch (r) {
    case 'BRANCH_ADMIN':
    case 'ACCOUNTANT':
    case 'HQ_SUPER_ADMIN':
      return AppRole.admin;
    case 'TEACHER':
    case 'STAFF':
      return AppRole.teacher;
    case 'PARENT':
      return AppRole.parent;
    default:
      return AppRole.unsupported;
  }
}

class Session {
  Session({
    required this.accessToken,
    required this.refreshToken,
    this.role = '',
    this.fullName = '',
    this.branchName = '',
    this.orgName = '',
    this.userId = '',
    this.branchId,
    this.roomIds = const [],
    this.parentRelation,
  });

  String accessToken;
  String refreshToken;
  String role;
  String fullName;
  String branchName;
  String orgName;
  String userId;
  String? branchId;
  List<String> roomIds;
  String? parentRelation;

  AppRole get appRole => roleFromApi(role);

  Map<String, dynamic> toJson() => {
        'a': accessToken,
        'r': refreshToken,
        'role': role,
        'name': fullName,
        'branch': branchName,
        'org': orgName,
        'uid': userId,
        'bid': branchId,
        'rooms': roomIds,
        'rel': parentRelation,
      };

  factory Session.fromJson(Map<String, dynamic> j) => Session(
        accessToken: j['a'] ?? '',
        refreshToken: j['r'] ?? '',
        role: j['role'] ?? '',
        fullName: j['name'] ?? '',
        branchName: j['branch'] ?? '',
        orgName: j['org'] ?? '',
        userId: j['uid'] ?? '',
        branchId: j['bid'],
        roomIds: List<String>.from(j['rooms'] ?? const []),
        parentRelation: j['rel'],
      );
}

class SessionStore {
  static const _key = 'xorbay_session';
  final _s = const FlutterSecureStorage();

  Future<Session?> load() async {
    final raw = await _s.read(key: _key);
    if (raw == null) return null;
    try {
      return Session.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> save(Session s) => _s.write(key: _key, value: jsonEncode(s.toJson()));
  Future<void> clear() => _s.delete(key: _key);
}
