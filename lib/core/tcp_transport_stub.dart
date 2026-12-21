import 'tcp_transport.dart';

Future<PersistentTcpSocket?> connectPersistentTcpImpl({
  required String host,
  required int port,
  required bool useTls,
  Duration timeout = const Duration(seconds: 4),
}) async {
  // Web targets cannot open raw TCP sockets; RealtimeService uses wss:// binary framing.
  return null;
}
