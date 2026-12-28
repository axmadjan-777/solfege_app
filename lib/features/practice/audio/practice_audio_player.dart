import 'audio_sequence.dart';

/// Плеер практики. Тренажёры зависят от этого типа, не от audioplayers.
abstract interface class PracticeAudioPlayer {
  /// Call onStarted after playback begins, excluding rendering and preparation.
  Future<void> play(AudioSequence sequence, {void Function()? onStarted});

  Future<void> stop();

  Future<void> dispose();
}
