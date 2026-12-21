import 'dart:typed_data';

import 'tcp_transport_stub.dart' if (dart.library.io) 'tcp_transport_io.dart' as impl;

abstract class PersistentTcpSocket {
  Stream<Uint8List> get chunks;
  Future<void> sendBytes(Uint8List bytes);
  Future<void> close();
}

Future<PersistentTcpSocket?> connectPersistentTcp({
  required String host,
  required int port,
  required bool useTls,
  Duration timeout = const Duration(seconds: 4),
}) {
  return impl.connectPersistentTcpImpl(host: host, port: port, useTls: useTls, timeout: timeout);
}
