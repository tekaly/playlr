import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
// ignore: implementation_imports
import 'package:playlr_audio_player/src/import.dart';
// ignore: implementation_imports
import 'package:playlr_audio_player/src/player/player.dart';
import 'package:playlr_audio_player_just_audio/src/player/object_url.dart';
import 'package:playlr_audio_player_just_audio/src/player/source.dart';

/// Not read: the just_audio events are traced through
/// `debugPlayerDumpWriteLn` (`package:playlr_audio_player/player.dart`).
var debugJustAudioPlayer = false; // devWarning(true);

/// Convert just audio state to app audio player state enum.
AppAudioPlayerStateEnum processingStateToStateEnum(
  ProcessingState processingState,
) {
  var stateEnum = AppAudioPlayerStateEnum.none;
  switch (processingState) {
    case ProcessingState.ready:
      stateEnum = AppAudioPlayerStateEnum.ready;
      break;
    case ProcessingState.idle:
      break;
    case ProcessingState.buffering:
    case ProcessingState.loading:
      stateEnum = AppAudioPlayerStateEnum.preparing;
      break;
    case ProcessingState.completed:
      stateEnum = AppAudioPlayerStateEnum.completed;
      break;
  }
  return stateEnum;
}

/// App audio player implementation using the JustAudio package.
abstract class SongAudioPlayerJustAudio implements SongAudioPlayer {}

/// Implementation of [SongAudioPlayerImpl] using the JustAudio package.
class JustAudioPlayerImpl extends SongAudioPlayerImpl
    with SongAudioPlayerMixin
    implements SongAudioPlayerJustAudio {
  /// Native instance of the JustAudio player.
  late final AudioPlayer jaAudioPlayer;

  /// The source loading, kept only while pending: a completed future kept in
  /// the player would call back in the zone it was created in (a widget test
  /// awaiting it in its fake async zone would wait forever).
  Future<void>? _loading;

  /// The error of the source loading, once failed.
  Object? _loadError;
  StackTrace? _loadStackTrace;

  @override
  Future<void> get loaded {
    var loading = _loading;
    if (loading != null) {
      return loading;
    }
    var error = _loadError;
    if (error != null) {
      return Future<void>.error(error, _loadStackTrace);
    }
    return Future<void>.value();
  }

  /// The object url played on the web ([JustAudioPlayerImpl.fromBytes]),
  /// revoked at [dispose].
  final String? _objectUrl;

  /// Creates a new instance of [JustAudioPlayerImpl] from bytes.
  ///
  /// On the web, played through the object url of a `Blob` of them, not
  /// the base64 data url just_audio makes of a `StreamAudioSource` (several
  /// copies of the file held in the page).
  JustAudioPlayerImpl.fromBytes(Uint8List bytes)
    : this._fromBytes(bytes, audioBytesObjectUrl(bytes));

  JustAudioPlayerImpl._fromBytes(Uint8List bytes, String? objectUrl)
    : this._(
        objectUrl != null
            ? AudioSource.uri(Uri.parse(objectUrl))
            : JustAudioBytesSource(bytes),
        'fromBytes(${bytes.length})',
        objectUrl: objectUrl,
      );

  /// Creates a new instance of [JustAudioPlayerImpl] streaming [uri] (http
  /// `Range` requests when the server supports them).
  JustAudioPlayerImpl.fromUri(Uri uri)
    : this._(AudioSource.uri(uri), 'fromUri($uri)');

  JustAudioPlayerImpl._(
    AudioSource source,
    String debugLabel, {
    String? objectUrl,
  }) : _objectUrl = objectUrl {
    if (debugPlayerDumpWriteLn != null) {
      debugPlayerDumpWriteLn!('JustAudioPlayerImpl.$debugLabel');
    }

    jaAudioPlayer = AudioPlayer();
    jaAudioPlayer.playbackEventStream.listen((e) {
      if (debugPlayerDumpWriteLn != null) {
        // debugPlayerDumpWriteLn!('playbackEventStream ${e.processingState} ${e.updatePosition} / ${e.duration}');
        debugPlayerDumpWriteLn!(
          'playbackEventStream $e${disposed ? ' [disposed]' : ''}',
        );
      }
      if (disposed) {
        return;
      }

      stateSink.add(
        AppAudioPlayerState(
          stateEnum: processingStateToStateEnum(e.processingState),
          playing: stateValue.playing,
          position: e.updatePosition,
          duration: e.duration,
        ),
      );
      if (e.processingState == ProcessingState.ready) {
        triggerDurationGetter();
      }
    });
    jaAudioPlayer.playerStateStream.listen((e) {
      if (debugPlayerDumpWriteLn != null) {
        // debugPlayerDumpWriteLn!('$this state ${e.processingState}, playing ${e.playing}, jaPlaying: ${jaAudioPlayer.playing}');
        debugPlayerDumpWriteLn!(
          'playerStateStream $e${disposed ? ' [disposed]' : ''}',
        );
      }
      if (disposed) {
        return;
      }
      if (e.processingState == ProcessingState.completed) {
        // If completed, pause it otherwise play cannot work
        stop().unawait();
        _addCurrentState(
          stateEnum: processingStateToStateEnum(e.processingState),
          playing: false,
        );
      } else {
        _addCurrentState(
          stateEnum: processingStateToStateEnum(e.processingState),
        );
        positionSink.add(jaAudioPlayer.position);
      }
    });

    // ignore: dead_code
    if (false) {
      // devWarning(true)) {
      //if (false) {
      jaAudioPlayer.processingStateStream.listen((e) {
        if (debugPlayerDumpWriteLn != null) {
          debugPlayerDumpWriteLn!('processingStateStream $e');
        }
      });
      jaAudioPlayer.playingStream.listen((e) {
        if (debugPlayerDumpWriteLn != null) {
          debugPlayerDumpWriteLn!('playingStream $e');
        }
      });
    }
    var loading = jaAudioPlayer.setAudioSource(source);
    _loading = loading;
    // Awaited through [loaded] by the callers who want to know, the error
    // kept for them (never an uncaught error).
    loading.then(
      (_) {
        _loading = null;
      },
      onError: (Object error, StackTrace stackTrace) {
        _loadError = error;
        _loadStackTrace = stackTrace;
        _loading = null;
      },
    );
    jaAudioPlayer.positionStream.listen((e) {
      if (disposed) {
        return;
      }
      if (debugPlayerDumpWriteLn != null) {
        // debugPlayerDumpWriteLn!('position $e');
      }
      positionSink.add(e);
    });
  }

  void _addCurrentState({AppAudioPlayerStateEnum? stateEnum, bool? playing}) {
    playing ??= jaAudioPlayer.playing;
    var position = jaAudioPlayer.position;
    var duration = jaAudioPlayer.duration;

    var newState = AppAudioPlayerState(
      stateEnum: stateEnum ?? stateValue.stateEnum,
      playing: playing,
      position: position,
      duration: duration,
    );
    stateSink.add(newState);
    positionSink.add(position);
  }

  /// Trigger the duration getter to read the initial duration.
  void triggerDurationGetter() {
    pollDurationOnce(
      readDuration: () => jaAudioPlayer.duration,
      onDuration: (_) => _addCurrentState(),
    );
  }

  @override
  Future<void> resume() async {
    if (debugPlayerDumpWriteLn != null) {
      debugPlayerDumpWriteLn!('jaAudioPlayer.resume()');
    }

    await jaAudioPlayer.play();
  }

  @override
  Future<void> setPlaybackRate(double rate) async {
    await jaAudioPlayer.setSpeed(rate);
  }

  @override
  void dispose() {
    super.dispose();
    var disposing = jaAudioPlayer.dispose();
    var objectUrl = _objectUrl;
    if (objectUrl != null) {
      // Once the media element let it go: a range read after the revoke
      // would fail.
      unawaited(disposing.whenComplete(() => revokeAudioObjectUrl(objectUrl)));
    }
  }

  @override
  Future<Duration?> getCurrentPosition() async {
    // devPrint('ja position ${jaAudioPlayer.position}');
    return jaAudioPlayer.position;
  }

  @override
  Future<void> pause() => jaAudioPlayer.pause();

  @override
  Future<void> stop() async {
    await jaAudioPlayer.stop();
  }

  @override
  Future<void> setVolume(double volume) async {
    if (debugPlayerDumpWriteLn != null) {
      debugPlayerDumpWriteLn!('jaAudioPlayer.setVolume($volume)');
    }
    await jaAudioPlayer.setVolume(volume);
  }

  @override
  Future<void> seek(Duration position) async {
    // This crashes on linus if not ready
    try {
      await jaAudioPlayer.seek(position);
    } catch (e) {
      // print('error $e during seek');
    }
  }

  @override
  Future<void> play() async {
    if (debugPlayerDumpWriteLn != null) {
      debugPlayerDumpWriteLn!('jaAudioPlayer.play()');
    }

    await jaAudioPlayer.play();
  }

  @override
  Future<Duration?> getDuration() async => jaAudioPlayer.duration;

  @override
  String toString() => 'JustAudio${super.toString()}';
}
