import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'api.dart';
import 'config.dart';
import 'protocol.dart';
import 'tcp_transport.dart';

/// Hub-and-spoke persistent realtime client (zero polling).
///
/// - On native mobile/desktop (`!kIsWeb`), connects via persistent TCP (`AppConfig.tcpPort`)
///   with 4-byte length-prefixed binary frames, falling back to `wss://.../ws?framing=binary`
///   if the TCP port is not exposed (e.g. behind an HTTP-only reverse proxy).
/// - On Web (`kIsWeb`), uses WebSocket (`wss://.../ws?framing=binary`).
/// - Handles device-bound AUTH, heartbeat PING/PONG, jittered exponential backoff,
///   full-duplex `sendChatMessage`, `sendDeliveryAck`, and `sendReadReceipt`.
class RealtimeService {
  RealtimeService(this._api);
  final Api _api;

  final _ctrl = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get events => _ctrl.stream;

  final _rng = Random();
  final String _deviceId = const Uuid().v4();

  PersistentTcpSocket? _tcp;
  WebSocketChannel? _ws;
  StreamSubscription? _sub;
  Timer? _retry;
  Timer? _heartbeat;
  DateTime _lastPong = DateTime.now();
  int _attempt = 0;
  bool _wanted = false;
  bool _connecting = false;
  bool _authenticated = false;

  bool get isConnected => _authenticated && (_tcp != null || _ws != null);

  void start() {
    if (_wanted) return;
    _wanted = true;
    _connect();
  }

  void stop() {
    _wanted = false;
    _retry?.cancel();
    _teardown();
  }

  /// Call when the app returns to the foreground: sockets are often dropped while backgrounded.
  void reconnectNow() {
    if (!_wanted) return;
    _retry?.cancel();
    _attempt = 0;
    _teardown();
    _connect();
  }

  void sendChatMessage({
    required String clientMsgId,
    required String threadId,
    required String body,
    String topic = 'General',
    bool isUrgent = false,
    String? recipientUserId,
    String? ciphertext,
    Map<String, dynamic>? encryptionMeta,
    Map<String, dynamic>? media,
  }) {
    _sendFrame(FrameType.sendMsg, {
      'client_msg_id': clientMsgId,
      'thread_id': threadId,
      'body': body,
      'topic': topic,
      'is_urgent': isUrgent,
      if (recipientUserId != null) 'recipient_user_id': recipientUserId,
      if (ciphertext != null) 'ciphertext': ciphertext,
      if (encryptionMeta != null) 'encryption_meta': encryptionMeta,
      if (media != null) 'media': media,
    });
  }

  void sendDeliveryAck({required String messageId, required String threadId}) {
    _sendFrame(FrameType.deliveryAck, {
      'message_id': messageId,
      'thread_id': threadId,
    });
  }

  void sendReadReceipt({required String threadId, String? messageId}) {
    _sendFrame(FrameType.readReceipt, {
      'thread_id': threadId,
      if (messageId != null) 'message_id': messageId,
    });
  }

  void _sendFrame(int type, Map<String, dynamic> payload) {
    final bytes = encodeWireFrame(type, payload);
    if (_tcp != null) {
      unawaited(_tcp!.sendBytes(bytes));
    } else if (_ws != null) {
      _ws!.sink.add(bytes);
    }
  }

  void _teardown() {
    _authenticated = false;
    _heartbeat?.cancel();
    _heartbeat = null;
    _sub?.cancel();
    _sub = null;
    unawaited(_tcp?.close());
    _tcp = null;
    _ws?.sink.close();
    _ws = null;
  }

  void _startHeartbeat() {
    _heartbeat?.cancel();
    _lastPong = DateTime.now();
    _heartbeat = Timer.periodic(const Duration(seconds: 20), (_) {
      if (DateTime.now().difference(_lastPong) > const Duration(seconds: 45)) {
        _onClosed(4008);
        return;
      }
      _sendFrame(FrameType.ping, {'ts': DateTime.now().millisecondsSinceEpoch});
    });
  }

  Future<void> _connect() async {
    if (!_wanted || _connecting) return;
    final token = _api.session?.accessToken;
    if (token == null || token.isEmpty) return;
    _connecting = true;

    try {
      final apiUri = Uri.parse(AppConfig.apiUrl);

      // 1. Prefer persistent TCP socket on native mobile/desktop
      if (!kIsWeb && AppConfig.tcpPort > 0) {
        final tcp = await connectPersistentTcp(
          host: apiUri.host,
          port: AppConfig.tcpPort,
          useTls: AppConfig.tcpTls,
        );
        if (tcp != null) {
          if (!_wanted) {
            await tcp.close();
            return;
          }
          _tcp = tcp;
          final decoder = FrameStreamDecoder();
          _sub = tcp.chunks.listen(
            (chunk) {
              try {
                for (final frame in decoder.push(chunk)) {
                  _handleWireFrame(frame);
                }
              } catch (_) {
                _onClosed(4000);
              }
            },
            onDone: () => _onClosed(null),
            onError: (_) => _onClosed(null),
            cancelOnError: true,
          );
          await tcp.sendBytes(encodeWireFrame(FrameType.auth, {'token': token, 'device_id': _deviceId}));
          _startHeartbeat();
          return;
        }
      }

      // 2. WebSocket with binary framing (Web or fallback when direct TCP port is closed)
      final base = AppConfig.apiUrl.replaceFirst(RegExp(r'^http'), 'ws');
      final wsUri = Uri.parse(
        '$base/ws?token=${Uri.encodeQueryComponent(token)}&device_id=${Uri.encodeQueryComponent(_deviceId)}&framing=binary',
      );
      final ch = WebSocketChannel.connect(wsUri);
      await ch.ready;
      if (!_wanted) {
        ch.sink.close();
        return;
      }
      _ws = ch;
      _sub = ch.stream.listen(
        (data) {
          try {
            if (data is Uint8List) {
              _handleWireFrame(decodeWireFrame(data));
            } else if (data is List<int>) {
              _handleWireFrame(decodeWireFrame(Uint8List.fromList(data)));
            } else {
              final m = jsonDecode('$data');
              if (m is Map<String, dynamic>) {
                _lastPong = DateTime.now();
                if (m['type'] == 'connected') {
                  _authenticated = true;
                  _attempt = 0;
                }
                _ctrl.add(m);
              }
            }
          } catch (_) {}
        },
        onDone: () => _onClosed(ch.closeCode),
        onError: (_) => _onClosed(null),
        cancelOnError: true,
      );
      _startHeartbeat();
    } catch (e) {
      debugPrint('realtime connect failed: $e');
      _onClosed(null);
    } finally {
      _connecting = false;
    }
  }

  void _handleWireFrame(WireFrame frame) {
    _lastPong = DateTime.now();
    switch (frame.type) {
      case FrameType.authOk:
        _authenticated = true;
        _attempt = 0;
        _ctrl.add({'type': 'connected', 'payload': frame.payload});
        break;
      case FrameType.authErr:
        _onClosed(4001);
        break;
      case FrameType.ping:
        _sendFrame(FrameType.pong, {'ts': frame.payload['ts'] ?? DateTime.now().millisecondsSinceEpoch});
        break;
      case FrameType.pong:
        break;
      case FrameType.msgAck:
        _ctrl.add({'type': 'msg.ack', 'payload': frame.payload});
        break;
      case FrameType.msgDeliver:
        _ctrl.add({
          'type': 'chat.message',
          'payload': frame.payload,
        });
        break;
      case FrameType.receipt:
        _ctrl.add({'type': 'chat.receipt', 'payload': frame.payload});
        break;
      case FrameType.presence:
        _ctrl.add({'type': 'chat.presence', 'payload': frame.payload});
        break;
      case FrameType.event:
        final innerType = frame.payload['type'];
        if (innerType is String) {
          _ctrl.add(frame.payload);
        }
        break;
      case FrameType.error:
        _ctrl.add({'type': 'socket.error', 'payload': frame.payload});
        break;
    }
  }

  Future<void> _onClosed(int? code) async {
    _teardown();
    if (!_wanted) return;
    // 4001 = token expired/invalid: any authenticated call triggers the refresh interceptor.
    if (code == 4001) {
      try {
        await _api.get('/me');
      } catch (_) {}
    }
    // Jittered exponential backoff: base 500ms * 2^attempt (capped at 15s) + 0..400ms jitter
    final baseMs = (500 * (1 << _attempt.clamp(0, 5))).clamp(500, 15000);
    final jitterMs = _rng.nextInt(400);
    _attempt++;
    _retry?.cancel();
    _retry = Timer(Duration(milliseconds: baseMs + jitterMs), _connect);
  }
}
