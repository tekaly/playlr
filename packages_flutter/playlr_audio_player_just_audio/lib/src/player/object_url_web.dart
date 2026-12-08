import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'audio_content_type.dart';

/// An object url of a `Blob` of [bytes], typed after their content (see
/// [audioContentTypeOf]), to revoke with [revokeAudioObjectUrl].
///
/// On the web, just_audio plays a `StreamAudioSource` through a base64 data
/// url: the bytes, the base64 string and its copy in the media element were
/// all held in the page (about 4.7 times the file). The browser keeps a
/// `Blob` out of the page (on disk when large) and the media element reads
/// it in ranges.
String? audioBytesObjectUrl(Uint8List bytes) {
  var blob = web.Blob(
    <JSAny>[bytes.toJS].toJS,
    web.BlobPropertyBag(type: audioContentTypeOf(bytes) ?? ''),
  );
  return web.URL.createObjectURL(blob);
}

/// Releases the `Blob` of an [audioBytesObjectUrl] url.
void revokeAudioObjectUrl(String url) => web.URL.revokeObjectURL(url);
