import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/features/practice/audio/audio_sequence.dart';
import 'package:solfege_app/features/practice/audio/lesson_sound_renderer.dart';
import 'package:solfege_app/features/practice/audio/synthetic_practice_audio_player.dart';
import 'package:solfege_app/features/scales/services/tone_generator.dart';

class _Output extends Fake implements AudioPlayer {
  final completions = StreamController<void>.broadcast(sync: true);
  final starts = <BytesSource>[];
  int stops = 0;
  bool fail = false;
  bool completeImmediately = false;
  @override
  Stream<void> get onPlayerComplete => completions.stream;

  @override
  Future<void> play(Source source,
      {double? volume,
      double? balance,
      AudioContext? ctx,
      Duration? position,
      PlayerMode? mode}) async {
    starts.add(source as BytesSource);
    if (fail) throw StateError('audio unavailable');
    if (completeImmediately) completions.add(null);
  }

  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<void> dispose() => completions.close();
}

int _peak(Uint8List wav, {int fromMs = 0, int? toMs}) {
  final pcm = ByteData.sublistView(wav, 44);
  int offset(int ms) => 2 * (ToneGenerator.sampleRate * ms / 1000).round();
  final end = toMs == null ? pcm.lengthInBytes : offset(toMs);
  var peak = 0;
  for (int i = offset(fromMs); i < end; i += 2) {
    peak = max(peak, pcm.getInt16(i, Endian.little).abs());
  }
  return peak;
}

void main() {
  test('All timbres are distinct, reproducible, and preserve accent ratios',
      () {
    final clips = <Uint8List>[];
    for (final kind in SoundKind.values) {
      Uint8List generate(double volume) => LessonSoundRenderer.render(
          AudioSequence([SoundEvent(kind, volume: volume)]));
      final loud = generate(1);
      expect(loud, orderedEquals(generate(1)));
      final peak = _peak(loud);
      expect(peak, inInclusiveRange(10000, 31457), reason: kind.name);
      expect(_peak(generate(.75)), closeTo(peak * .75, 1));
      expect(_peak(generate(.25)), closeTo(peak * .25, 1));
      for (final clip in clips) {
        expect(loud, isNot(orderedEquals(clip)), reason: kind.name);
      }
      clips.add(loud);
    }
  });

  test('Clicks and gaps share one WAV without accumulating rounding errors',
      () async {
    final output = _Output()..completeImmediately = true;
    final player = SyntheticPracticeAudioPlayer(player: output);
    addTearDown(player.dispose);
    final sequence = AudioSequence([
      for (int i = 0; i < 12; i++) ...[
        SoundEvent(SoundKind.click, durationMs: 52, volume: i.isEven ? .8 : .4),
        const RestEvent(573),
      ],
    ]);
    await player.play(sequence);
    final wav = output.starts.single.bytes;
    expect(wav.length, 44 + 44100 * 2 * 7500 ~/ 1000);
    expect(ByteData.sublistView(wav).getUint32(40, Endian.little),
        wav.length - 44);
    final accent = _peak(wav);
    for (int start = 0; start < 7500; start += 625) {
      expect(_peak(wav, fromMs: start, toMs: start + 52),
          closeTo(start % 1250 == 0 ? accent : accent / 2, 1));
      expect(_peak(wav, fromMs: start + 52, toMs: start + 625), 0);
    }
    expect(output.completions.hasListener, isFalse);
  });

  test('Single notes and chords keep the existing practice sound', () {
    expect(LessonSoundRenderer.render(const AudioSequence([NoteEvent(69)])),
        orderedEquals(ToneGenerator.wavFromMidi(69, durationMs: 1000)));
    expect(
        LessonSoundRenderer.render(const AudioSequence([
          ChordEvent([60, 64, 67])
        ])),
        orderedEquals(
            ToneGenerator.wavFromChord([60, 64, 67], durationMs: 700)));
  });

  test('A failed start releases listeners and allows replay', () async {
    final output = _Output()..fail = true;
    final player = SyntheticPracticeAudioPlayer(player: output);
    addTearDown(player.dispose);
    const sequence = AudioSequence([SoundEvent(SoundKind.clap)]);
    await expectLater(player.play(sequence), throwsStateError);
    expect(output.completions.hasListener, isFalse);
    output
      ..fail = false
      ..completeImmediately = true;
    await player.play(sequence);
    expect(output.starts, hasLength(2));
    expect(output.completions.hasListener, isFalse);
  });

  test('A new request replaces playback and disposal cancels the last one',
      () async {
    final output = _Output();
    final player = SyntheticPracticeAudioPlayer(player: output);
    const sequence = AudioSequence([SoundEvent(SoundKind.click)]);
    final first = player.play(sequence);
    await Future<void>.delayed(Duration.zero);
    final second = player.play(sequence);
    await first;
    await Future<void>.delayed(Duration.zero);
    expect(output.starts, hasLength(2));
    expect(output.stops, 1);
    expect(output.completions.hasListener, isTrue);
    await player.dispose();
    await second;
    expect(output.completions.hasListener, isFalse);
    await player.dispose();
  });

  test('stop resolves the current request even without a completion event',
      () async {
    final output = _Output();
    final player = SyntheticPracticeAudioPlayer(player: output);
    var started = 0;
    final first = player.play(const AudioSequence([NoteEvent(60)]),
        onStarted: () => started++);
    expect(started, 0);
    await Future<void>.delayed(Duration.zero);
    expect(output.starts, hasLength(1));
    expect(started, 1);
    expect(output.completions.hasListener, isTrue);
    await player.stop();
    expect(output.completions.hasListener, isFalse);
    await first;
    await player.dispose();
  });
}
