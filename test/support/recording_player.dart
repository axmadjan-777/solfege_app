import 'dart:async';

import 'package:solfege_app/features/practice/audio/audio_sequence.dart';
import 'package:solfege_app/features/practice/audio/practice_audio_player.dart';

class RecordingPlayer implements PracticeAudioPlayer {
  final played = <AudioSequence>[];
  int stops = 0;
  bool fail = false;
  Completer<void>? preparing;
  Completer<void>? active;

  @override
  Future<void> play(AudioSequence sequence,
      {void Function()? onStarted}) async {
    played.add(sequence);
    if (fail) throw StateError('audio unavailable');
    if (preparing != null) await preparing!.future;
    onStarted?.call();
    await active?.future;
  }

  @override
  Future<void> stop() async {
    stops++;
    active?.complete();
    active = null;
  }

  @override
  Future<void> dispose() async {}
}
