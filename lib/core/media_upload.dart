import 'dart:io';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import 'api.dart';

class UploadedMedia {
  UploadedMedia(this.mediaId, this.signedUrl);
  final String mediaId, signedUrl;
}

/// Same 3-step flow as the web `uploadMediaFile`: upload-url -> PUT -> complete.
const maxMediaFileBytes = 50 * 1024 * 1024; // 50 MB, matches web MAX_MEDIA_FILE_BYTES

const _mimeByExt = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
  'gif': 'image/gif',
  'heic': 'image/heic',
  'heif': 'image/heif',
  'mp4': 'video/mp4',
  'webm': 'video/webm',
  'mov': 'video/quicktime',
  'm4v': 'video/x-m4v',
};

Future<UploadedMedia> uploadPicked(Api api, XFile x) async {
  final name = x.name.isEmpty ? 'photo.jpg' : x.name;
  final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  final ct = ext.isEmpty ? 'image/jpeg' : _mimeByExt[ext];
  if (ct == null) {
    throw ApiError('VALIDATION_ERROR',
        'Only image and video files are allowed (PDFs and documents are not supported).');
  }
  final isVideo = ct.startsWith('video/');
  final size = await File(x.path).length();
  if (size > maxMediaFileBytes) {
    throw ApiError('VALIDATION_ERROR', 'File size exceeds the 50 MB maximum limit.');
  }
  final init = await api.post('/media/upload-url', {'filename': name, 'kind': isVideo ? 'VIDEO' : 'PHOTO', 'content_type': ct, 'file_size': size});
  final bytes = await File(x.path).readAsBytes();
  await Dio().put(init['upload_url'],
      data: Stream.fromIterable([bytes]),
      options: Options(headers: {'Content-Type': ct, 'Content-Length': bytes.length}));
  final done = await api.post('/media/${init['media_id']}/complete', {});
  return UploadedMedia('${done['media_id'] ?? init['media_id']}', '${done['signed_url'] ?? ''}');
}
