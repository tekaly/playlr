import 'dart:typed_data';

/// The media type of the audio file [bytes] by their first bytes (wav,
/// mp3, aac, flac, ogg, mp4/m4a, aiff, webm), null when not recognized.
String? audioContentTypeOf(Uint8List bytes) {
  bool hasAscii(int offset, String text) {
    if (bytes.length < offset + text.length) {
      return false;
    }
    for (var i = 0; i < text.length; i++) {
      if (bytes[offset + i] != text.codeUnitAt(i)) {
        return false;
      }
    }
    return true;
  }

  if (hasAscii(0, 'RIFF') && hasAscii(8, 'WAVE')) {
    return 'audio/wav';
  }
  if (hasAscii(0, 'ID3')) {
    return 'audio/mpeg';
  }
  if (bytes.length >= 2 && bytes[0] == 0xFF) {
    var second = bytes[1];
    // ADTS (aac): 12 bits of sync, layer 0.
    if ((second & 0xF6) == 0xF0) {
      return 'audio/aac';
    }
    // MPEG audio frame (mp3): 11 bits of sync, a layer.
    if ((second & 0xE0) == 0xE0 && (second & 0x06) != 0) {
      return 'audio/mpeg';
    }
  }
  if (hasAscii(0, 'fLaC')) {
    return 'audio/flac';
  }
  if (hasAscii(0, 'OggS')) {
    return 'audio/ogg';
  }
  if (hasAscii(4, 'ftyp')) {
    return 'audio/mp4';
  }
  if (hasAscii(0, 'FORM') && (hasAscii(8, 'AIFF') || hasAscii(8, 'AIFC'))) {
    return 'audio/aiff';
  }
  if (bytes.length >= 4 &&
      bytes[0] == 0x1A &&
      bytes[1] == 0x45 &&
      bytes[2] == 0xDF &&
      bytes[3] == 0xA3) {
    return 'audio/webm';
  }
  return null;
}
