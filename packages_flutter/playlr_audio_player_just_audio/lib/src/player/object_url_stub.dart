import 'dart:typed_data';

/// Null outside the web: the bytes are played through a
/// `JustAudioBytesSource`.
String? audioBytesObjectUrl(Uint8List bytes) => null;

/// Nothing to revoke outside the web.
void revokeAudioObjectUrl(String url) {}
