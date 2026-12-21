import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'tcp_transport.dart';

class _IoTcpSocket implements PersistentTcpSocket {
  _IoTcpSocket(this._socket) {
    _socket.setOption(SocketOption.tcpNoDelay, true);
  }

  final Socket _socket;

  @override
  Stream<Uint8List> get chunks => _socket;

  @override
  Future<void> sendBytes(Uint8List bytes) async {
    _socket.add(bytes);
    await _socket.flush();
  }

  @override
  Future<void> close() async {
    try {
      await _socket.close();
    } catch (_) {
      _socket.destroy();
    }
  }
}

Future<PersistentTcpSocket?> connectPersistentTcpImpl({
  required String host,
  required int port,
  required bool useTls,
  Duration timeout = const Duration(seconds: 4),
}) async {
  try {
    final socket = useTls
        ? await SecureSocket.connect(host, port, timeout: timeout)
        : await Socket.connect(host, port, timeout: timeout);
    return _IoTcpSocket(socket);
  } catch (_) {
    return null;
  }
}
