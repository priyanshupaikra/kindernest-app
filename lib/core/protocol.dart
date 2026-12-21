import 'dart:convert';
import 'dart:typed_data';

class FrameType {
  static const int auth = 0x01;
  static const int authOk = 0x02;
  static const int authErr = 0x03;
  static const int ping = 0x04;
  static const int pong = 0x05;
  static const int sendMsg = 0x10;
  static const int msgAck = 0x11;
  static const int msgDeliver = 0x12;
  static const int deliveryAck = 0x13;
  static const int readReceipt = 0x14;
  static const int receipt = 0x15;
  static const int presence = 0x20;
  static const int event = 0x30;
  static const int error = 0xff;
}

class FrameFlags {
  static const int json = 0x01;
  static const int opaqueBinary = 0x02;
}

class WireFrame {
  WireFrame({required this.type, required this.flags, required this.payload});
  final int type;
  final int flags;
  final Map<String, dynamic> payload;
}

Uint8List encodeWireFrame(int type, [Map<String, dynamic> payload = const {}, int flags = FrameFlags.json]) {
  final body = utf8.encode(jsonEncode(payload));
  final frameLen = 2 + body.length;
  final out = Uint8List(4 + frameLen);
  final bd = ByteData.sublistView(out);
  bd.setUint32(0, frameLen, Endian.big);
  out[4] = type & 0xff;
  out[5] = flags & 0xff;
  out.setRange(6, 6 + body.length, body);
  return out;
}

WireFrame decodeWireFrame(Uint8List bytes) {
  if (bytes.length < 6) throw const FormatException('Frame too short');
  final bd = ByteData.sublistView(bytes);
  final frameLen = bd.getUint32(0, Endian.big);
  if (frameLen < 2 || bytes.length < 4 + frameLen) {
    throw const FormatException('Incomplete frame');
  }
  final type = bytes[4];
  final flags = bytes[5];
  final body = bytes.sublist(6, 4 + frameLen);
  final decoded = body.isEmpty ? <String, dynamic>{} : jsonDecode(utf8.decode(body));
  return WireFrame(
    type: type,
    flags: flags,
    payload: decoded is Map<String, dynamic> ? decoded : <String, dynamic>{},
  );
}

/// Incremental decoder for persistent TCP streams (handles fragmented/coalesced chunks).
class FrameStreamDecoder {
  final BytesBuilder _buf = BytesBuilder(copy: false);

  List<WireFrame> push(List<int> chunk) {
    _buf.add(chunk);
    var data = _buf.takeBytes();
    var offset = 0;
    final frames = <WireFrame>[];

    while (data.length - offset >= 4) {
      final bd = ByteData.sublistView(data, offset, offset + 4);
      final frameLen = bd.getUint32(0, Endian.big);
      if (frameLen < 2 || frameLen > 1024 * 1024) {
        throw FormatException('Invalid TCP frame length: $frameLen');
      }
      final totalLen = 4 + frameLen;
      if (data.length - offset < totalLen) break;
      frames.add(decodeWireFrame(Uint8List.sublistView(data, offset, offset + totalLen)));
      offset += totalLen;
    }

    if (offset < data.length) {
      _buf.add(Uint8List.sublistView(data, offset));
    }
    return frames;
  }
}
