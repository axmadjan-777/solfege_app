import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

import '../../../core/widgets/wave_pulse.dart';
import '../../scales/services/tone_generator.dart';
import 'audio_sequence.dart';
import 'lesson_sound_renderer.dart';
import 'practice_audio_player.dart';

/// Синтез вместо банка AU-01, пока лицензия фортепиано не проверена.
class SyntheticPracticeAudioPlayer implements PracticeAudioPlayer {
  SyntheticPracticeAudioPlayer({AudioPlayer? player})
      : _player = player ?? AudioPlayer();

  final AudioPlayer _player;
  Future<void> _tail = Future.value();
  Future<void>? _disposing;
  Completer<void>? _active;

  // Serialize access to the shared backend, but always deliver the failure
  // to the requesting lesson so it can offer a free retry.
  Future<void> _enqueue(Future<void> Function() command) {
    final result = _tail.then((_) => command());
    _tail = result.catchError((Object _) {});
    return result;
  }

  bool _cancel() {
    final active = _active;
    if (active == null) return false;
    _active = null;
    if (!active.isCompleted) active.complete();
    WavePulse.stop();
    return true;
  }

  @override
  Future<void> play(AudioSequence sequence, {void Function()? onStarted}) {
    if (_disposing != null) return Future.error(StateError('Player disposed'));
    final replacing = _cancel();
    final done = _active = Completer<void>();
    return _enqueue(() async {
      try {
        if (replacing) await _player.stop();
        if (done.isCompleted || sequence.events.isEmpty) return;
        final wav = LessonSoundRenderer.render(sequence);
        final length = (wav.length - 44) ~/ 2;
        if (length == 0) return;
        final duration = Duration(
            milliseconds: (1000 * length / ToneGenerator.sampleRate).ceil());

        // Short clicks can finish before play() resolves. stop() need not emit
        // a completion event, so every request also owns its cancellation signal.
        final listener = _player.onPlayerComplete.listen((_) {
          if (!done.isCompleted) done.complete();
        }, onError: (Object error, StackTrace stack) {
          if (!done.isCompleted) done.completeError(error, stack);
        });
        try {
          await Future.wait<void>([
            done.future,
            _player.play(BytesSource(wav, mimeType: 'audio/wav')).then((_) {
              if (!done.isCompleted) {
                onStarted?.call();
                WavePulse.wav(wav);
              }
            }),
          ], eagerError: true)
              .timeout(duration + const Duration(seconds: 10));
        } finally {
          await listener.cancel();
        }
      } catch (_) {
        if (_active == done) {
          WavePulse.stop();
          await _player.stop();
          rethrow;
        }
      } finally {
        if (_active == done) _active = null;
      }
    });
  }

  @override
  Future<void> stop() {
    if (_disposing != null) return _disposing!;
    _cancel();
    return _enqueue(_player.stop);
  }

  @override
  Future<void> dispose() {
    _cancel();
    return _disposing ??= _enqueue(_player.dispose);
  }
}
