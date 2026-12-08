import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:playlr_audio_player/player.dart';

/// Player without a platform: records the volume and the calls.
class _FakeSongPlayer extends SongAudioPlayerImpl with SongAudioPlayerMixin {
  final calls = <String>[];
  var volume = 1.0;
  var _playing = false;
  var _position = Duration.zero;
  final _duration = const Duration(seconds: 10);

  void _emit() {
    stateSink.add(
      AppAudioPlayerState(
        stateEnum: AppAudioPlayerStateEnum.ready,
        playing: _playing,
        duration: _duration,
        position: _position,
      ),
    );
  }

  /// Simulates the playback reaching [position].
  void reach(Duration position) {
    _position = position;
    positionSink.add(position);
  }

  /// Completes [loaded] when given.
  final Completer<void>? loading;

  _FakeSongPlayer({this.loading}) {
    _emit();
  }

  @override
  Future<void> get loaded => loading?.future ?? super.loaded;

  @override
  Future<Duration?> getCurrentPosition() async => _position;

  @override
  Future<Duration?> getDuration() async => _duration;

  @override
  Future<void> pause() async {
    calls.add('pause');
    _playing = false;
    _emit();
  }

  @override
  Future<void> play() async {
    calls.add('play');
    _playing = true;
    _emit();
  }

  @override
  Future<void> resume() => play();

  @override
  Future<void> seek(Duration position) async {
    calls.add('seek');
    reach(position);
  }

  @override
  Future<void> setPlaybackRate(double rate) async {}

  @override
  Future<void> setVolume(double volume) async {
    this.volume = volume;
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    _playing = false;
    _emit();
  }
}

class _FakeAppAudioPlayer extends AppAudioPlayer {
  /// The loading of the next players created, loaded at once when empty.
  final loadings = <Completer<void>>[];

  @override
  String get name => 'fake';

  @override
  SongAudioPlayer newAudioPlayerInstanceFromBytes(Uint8List data) =>
      _FakeSongPlayer(loading: loadings.isEmpty ? null : loadings.removeAt(0));
}

void main() {
  group('players', () {
    final bytes = Uint8List.fromList([1, 2, 3]);
    test('the previous one is disposed once the new one is loaded', () async {
      var appPlayer = _FakeAppAudioPlayer();
      var first = appPlayer.loadBytes(bytes);
      await first.loaded;
      var loading = Completer<void>();
      appPlayer.loadings.add(loading);
      var second = appPlayer.loadBytes(bytes);
      await Future<void>.delayed(Duration.zero);
      expect(first.disposed, isFalse);
      loading.complete();
      await second.loaded;
      await Future<void>.delayed(Duration.zero);
      expect(first.disposed, isTrue);
      expect(second.disposed, isFalse);
      expect(appPlayer.currentPlayer, same(second));
    });

    test('also when the new one fails to load', () async {
      var appPlayer = _FakeAppAudioPlayer();
      var first = appPlayer.loadBytes(bytes);
      var loading = Completer<void>();
      appPlayer.loadings.add(loading);
      var second = appPlayer.loadBytes(bytes);
      loading.completeError(StateError('cannot play'));
      await expectLater(second.loaded, throwsStateError);
      await Future<void>.delayed(Duration.zero);
      expect(first.disposed, isTrue);
      expect(appPlayer.currentPlayer, same(second));
    });

    test('loads in a row keep the current one only', () async {
      var appPlayer = _FakeAppAudioPlayer();
      var loadings = [Completer<void>(), Completer<void>()];
      appPlayer.loadings.addAll(loadings);
      var first = appPlayer.loadBytes(bytes);
      var second = appPlayer.loadBytes(bytes);
      var third = appPlayer.loadBytes(bytes);
      // The pool length: the oldest goes at once.
      expect(first.disposed, isTrue);
      await Future<void>.delayed(Duration.zero);
      // Disposed once the third is loaded (at once here).
      expect(second.disposed, isTrue);
      // The late loads change nothing.
      loadings[1].complete();
      loadings[0].complete();
      await Future<void>.delayed(Duration.zero);
      expect(third.disposed, isFalse);
      expect(appPlayer.currentPlayer, same(third));
    });
  });

  group('playFromTo', () {
    test('the volume is back once the clip ended', () async {
      var appPlayer = _FakeAppAudioPlayer();
      var player =
          appPlayer.loadBytes(Uint8List.fromList([1, 2, 3])) as _FakeSongPlayer;
      var done = appPlayer.playFromTo(
        from: const Duration(seconds: 1),
        to: const Duration(seconds: 2),
      );
      // Past the fade in, then the end of the clip.
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect(player.volume, 1);
      player.reach(const Duration(seconds: 2));
      await done;
      expect(player.calls.last, 'pause');
      // A later resume (no fade in) must be heard.
      expect(player.volume, 1);
      await appPlayer.resume();
      expect(player.volume, 1);
    }, timeout: const Timeout(Duration(seconds: 10)));
  });
}
