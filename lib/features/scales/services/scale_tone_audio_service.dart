import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../models/scale.dart';
import '../models/scale_direction.dart';
import 'scale_audio_player.dart';
import 'tone_generator.dart';

typedef ScaleNoteStarted = void Function(
    int degreeIndex, bool descending, Uint8List wav);

/// Воспроизведение гамм через программно сгенерированные тоны (без audio-файлов).
class ScaleToneAudioService implements ScaleAudioPlayer {
  ScaleToneAudioService({
    this.onNote,
    this.noteDuration = const Duration(milliseconds: 420),
    this.gapBetweenNotes = const Duration(milliseconds: 60),
  });

  final ScaleNoteStarted? onNote;
  final Duration noteDuration;
  final Duration gapBetweenNotes;

  final AudioPlayer _player = AudioPlayer();
  int _run = 0;
  Completer<void>? _end;
  bool _audioPrepared = false;

  Future<void> _prepareAudio() async {
    if (_audioPrepared) return;
    await _player.setReleaseMode(ReleaseMode.stop);
    await _player.setPlayerMode(PlayerMode.lowLatency);
    await AudioPlayer.global.setAudioContext(
      AudioContext(
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
        ),
        android: const AudioContextAndroid(
          isSpeakerphoneOn: false,
          stayAwake: false,
          contentType: AndroidContentType.music,
          usageType: AndroidUsageType.media,
          audioFocus: AndroidAudioFocus.gain,
        ),
      ),
    );
    _audioPrepared = true;
  }

  @override
  Future<void> play(Scale scale, ScaleDirection direction) async {
    final run = ++_run;
    await _prepareAudio();
    final midiNotes = scale.midiSequence(direction);

    if (kDebugMode) {
      debugPrint(
        'Playing ${scale.name} (${direction.labelRu}): '
        '${scale.noteSequence(direction).join(' ')}',
      );
    }

    for (final (index, midi) in midiNotes.indexed) {
      if (_run != run) break;

      final wav = ToneGenerator.wavFromMidi(
        midi,
        durationMs: noteDuration.inMilliseconds,
      );

      final end = _end = Completer<void>();
      final subscription = _player.onPlayerComplete.listen((_) {
        if (!end.isCompleted) end.complete();
      });
      try {
        await _player.play(BytesSource(wav));
        if (_run != run) break;
        final descending = direction == ScaleDirection.descending ||
            (direction == ScaleDirection.upDown &&
                index >= scale.notes.length + 1);
        onNote?.call(
            descending ? midiNotes.length - 1 - index : index, descending, wav);
        await end.future;
      } finally {
        await subscription.cancel();
      }
      if (_run != run) break;
      await Future<void>.delayed(gapBetweenNotes);
    }
  }

  void _cancelPlayback() {
    _run++;
    final end = _end;
    if (end != null && !end.isCompleted) end.complete();
  }

  @override
  Future<void> stop() async {
    _cancelPlayback();
    await _player.stop();
  }

  @override
  Future<void> dispose() async {
    _cancelPlayback();
    await _player.dispose();
  }
}
