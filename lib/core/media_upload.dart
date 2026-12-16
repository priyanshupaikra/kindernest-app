import 'dart:io';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import 'api.dart';

class UploadedMedia {
  UploadedMedia(this.mediaId, this.signedUrl);
  final String mediaId, signedUrl;
}

/// Same 3-step flow as the web `uploadMediaFile`: upload-url -> PUT -> complete.
Future<UploadedMedia> uploadPicked(Api api, XFile x) async {
  final name = x.name.isEmpty ? 'photo.jpg' : x.name;
  final lower = name.toLowerCase();
  final isVideo = lower.endsWith('.mp4') || lower.endsWith('.mov') || lower.endsWith('.webm');
  final ct = lower.endsWith('.png')
      ? 'image/png'
      : lower.endsWith('.webp')
          ? 'image/webp'
          : lower.endsWith('.mp4')
              ? 'video/mp4'
              : lower.endsWith('.mov')
                  ? 'video/quicktime'
                  : lower.endsWith('.webm')
                      ? 'video/webm'
                      : 'image/jpeg';
  final init = await api.post('/media/upload-url', {'filename': name, 'kind': isVideo ? 'VIDEO' : 'PHOTO', 'content_type': ct});
  final bytes = await File(x.path).readAsBytes();
  await Dio().put(init['upload_url'],
      data: Stream.fromIterable([bytes]),
      options: Options(headers: {'Content-Type': ct, 'Content-Length': bytes.length}));
  final done = await api.post('/media/${init['media_id']}/complete', {});
  return UploadedMedia('${done['media_id'] ?? init['media_id']}', '${done['signed_url'] ?? ''}');
}
