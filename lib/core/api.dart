import 'dart:async';
import 'package:dio/dio.dart';
import 'config.dart';
import 'session.dart';

class ApiError implements Exception {
  ApiError(this.code, this.message, {this.status});
  final String code;
  final String message;
  final int? status;
  bool get isNetwork => code == 'NETWORK';
  @override
  String toString() => message;
}

/// Dio wrapper: bearer token, one-shot refresh on 401, error mapping.
/// Render's free tier sleeps, so timeouts are generous and GETs retry once.
class Api {
  Api(this.store, {required this.onSessionExpired}) {
    dio = Dio(BaseOptions(
      baseUrl: AppConfig.apiUrl,
      connectTimeout: const Duration(seconds: 60),
      receiveTimeout: const Duration(seconds: 60),
      headers: {'content-type': 'application/json'},
    ));
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (o, h) {
        final t = session?.accessToken;
        if (t != null && t.isNotEmpty) o.headers['authorization'] = 'Bearer $t';
        h.next(o);
      },
      onError: (e, h) async {
        final path = e.requestOptions.path;
        final retried = e.requestOptions.extra['retried'] == true;
        if (e.response?.statusCode == 401 && !retried && !path.contains('/auth/')) {
          final ok = await _refresh();
          if (ok) {
            final req = e.requestOptions..extra['retried'] = true;
            req.headers['authorization'] = 'Bearer ${session!.accessToken}';
            try {
              return h.resolve(await dio.fetch(req));
            } catch (err) {
              if (err is DioException) return h.next(err);
            }
          } else {
            onSessionExpired();
          }
        }
        h.next(e);
      },
    ));
  }

  final SessionStore store;
  final void Function() onSessionExpired;
  late final Dio dio;
  Session? session;
  Completer<bool>? _refreshing;

  Future<bool> _refresh() async {
    if (_refreshing != null) return _refreshing!.future;
    final c = _refreshing = Completer<bool>();
    try {
      final rt = session?.refreshToken;
      if (rt == null || rt.isEmpty) {
        c.complete(false);
      } else {
        final r = await Dio(BaseOptions(baseUrl: AppConfig.apiUrl))
            .post('/auth/refresh', data: {'refresh_token': rt});
        session!
          ..accessToken = r.data['access_token']
          ..refreshToken = r.data['refresh_token'] ?? rt;
        await store.save(session!);
        c.complete(true);
      }
    } catch (_) {
      c.complete(false);
    }
    _refreshing = null;
    return c.future;
  }

  ApiError _map(DioException e) {
    final d = e.response?.data;
    if (d is Map && d['error'] is Map) {
      final er = d['error'] as Map;
      return ApiError('${er['code']}', '${er['message']}', status: e.response?.statusCode);
    }
    if (e.response == null) {
      return ApiError('NETWORK', 'Cannot reach the server. Check your connection and try again.');
    }
    return ApiError('HTTP', 'Request failed (${e.response?.statusCode}).',
        status: e.response?.statusCode);
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    for (var attempt = 0;; attempt++) {
      try {
        return (await dio.get(path, queryParameters: query)).data;
      } on DioException catch (e) {
        final err = _map(e);
        if (err.isNetwork && attempt == 0) {
          await Future.delayed(const Duration(seconds: 2));
          continue;
        }
        throw err;
      }
    }
  }

  Future<dynamic> post(String path, [Object? body]) async {
    try {
      return (await dio.post(path, data: body)).data;
    } on DioException catch (e) {
      throw _map(e);
    }
  }

  Future<dynamic> put(String path, [Object? body]) async {
    try {
      return (await dio.put(path, data: body)).data;
    } on DioException catch (e) {
      throw _map(e);
    }
  }

  Future<dynamic> patch(String path, [Object? body]) async {
    try {
      return (await dio.patch(path, data: body)).data;
    } on DioException catch (e) {
      throw _map(e);
    }
  }

  Future<dynamic> delete(String path) async {
    try {
      return (await dio.delete(path)).data;
    } on DioException catch (e) {
      throw _map(e);
    }
  }
}
