import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:playlr_audio_player_just_audio/src/player/audio_content_type.dart';

Uint8List _bytes(List<int> start) =>
    Uint8List.fromList([...start, ...List.filled(16, 0)]);

Uint8List _ascii(String text, {int offset = 0}) =>
    _bytes([...List.filled(offset, 0), ...text.codeUnits]);

void main() {
  group('audioContentTypeOf', () {
    test('known formats', () {
      expect(
        audioContentTypeOf(
          _bytes([...'RIFF'.codeUnits, 1, 2, 3, 4, ...'WAVE'.codeUnits]),
        ),
        'audio/wav',
      );
      expect(audioContentTypeOf(_ascii('ID3')), 'audio/mpeg');
      // MPEG-1 layer III frame.
      expect(audioContentTypeOf(_bytes([0xFF, 0xFB, 0x90])), 'audio/mpeg');
      // ADTS, MPEG-4 and MPEG-2.
      expect(audioContentTypeOf(_bytes([0xFF, 0xF1, 0x50])), 'audio/aac');
      expect(audioContentTypeOf(_bytes([0xFF, 0xF9, 0x50])), 'audio/aac');
      expect(audioContentTypeOf(_ascii('fLaC')), 'audio/flac');
      expect(audioContentTypeOf(_ascii('OggS')), 'audio/ogg');
      expect(audioContentTypeOf(_ascii('ftypM4A ', offset: 4)), 'audio/mp4');
      expect(
        audioContentTypeOf(
          _bytes([...'FORM'.codeUnits, 0, 0, 0, 0, ...'AIFF'.codeUnits]),
        ),
        'audio/aiff',
      );
      expect(
        audioContentTypeOf(_bytes([0x1A, 0x45, 0xDF, 0xA3])),
        'audio/webm',
      );
    });

    test('unknown or too short', () {
      expect(audioContentTypeOf(Uint8List(0)), isNull);
      expect(audioContentTypeOf(Uint8List.fromList([0xFF])), isNull);
      expect(audioContentTypeOf(_ascii('RIFF')), isNull);
      expect(audioContentTypeOf(_ascii('hello world')), isNull);
    });
  });
}
