import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_catalog.dart';
import 'package:solfege_app/features/practice/audio/audio_sequence.dart';
import 'package:solfege_app/features/practice/trainers/rhythm_dictation.dart';
import 'package:solfege_app/features/theory/level0/level0_plan.dart';
import 'package:solfege_app/features/theory/level0/listening_task.dart';

import '../support/recording_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CurriculumCatalog catalog;
  setUpAll(() async => catalog = await const CurriculumAssetSource().load());

  List<Level0Step> tasks(String id, {int seed = 0}) =>
      Level0Plan.fromLesson(catalog.lesson(id), seed: seed)
          .steps
          .skip(1)
          .toList();

  test('The first button cannot complete any released choice lesson', () {
    for (final lesson in catalog.lessons.where((l) => l.mvpStatus.isMvp)) {
      for (final seed in [0, 1, 2, 7, 19, 55]) {
        final items = tasks(lesson.id, seed: seed);
        if (lesson.level > 0) {
          expect(items.where((s) => s.kind == 'guided'),
              hasLength(lesson.learningItems),
              reason: lesson.id);
          expect(
              items.length,
              greaterThanOrEqualTo(
                  lesson.learningItems + lesson.checkItems + 1));
        }
        final choices = items.where((s) =>
            s.pulse == null && s.correctIndexes.isEmpty && s.sequence.isEmpty);
        if (choices.isNotEmpty) {
          expect(choices.every((s) => s.options.length >= 2), isTrue,
              reason: lesson.id);
          expect(
              choices.map((s) => s.correctIndex).toSet().length, greaterThan(1),
              reason: lesson.id);
        }
        for (final step in items) {
          if (step.sequence.isNotEmpty) {
            expect(
                step.sequence.every((n) => n >= 0 && n < step.options.length),
                isTrue,
                reason: lesson.id);
            expect(step.acceptsSequence(step.sequence), isTrue);
            expect(
                step.acceptsSequence(step.sequence.skip(1).toList()), isFalse);
            final wrong = step.sequence.toList();
            wrong[0] = (wrong[0] + 1) % step.options.length;
            expect(step.acceptsSequence(wrong), isFalse, reason: lesson.id);
          }
          if (step.pulse == null) {
            expect(step.feedbackCorrect, isNot(contains('38 мс')),
                reason: lesson.id);
          }
        }
      }
    }
  });

  testWidgets('Am accepts A4 and rejects B4 on the actual keyboard', (t) async {
    final step = tasks('L01-03').last;
    expect(step.body, contains('Am'));
    for (final midi in [71, 69]) {
      final grades = <bool>[];
      final player = RecordingPlayer();
      await t.pumpWidget(MaterialApp(
          home: Scaffold(
              body: ListeningTask(
                  key: ValueKey(midi),
                  step: step,
                  freeReplays: 3,
                  answered: false,
                  player: player,
                  onAnswer: grades.add))));
      await t.tap(find.byKey(Key('practice-key-$midi')));
      await t.pumpAndSettle();
      expect(grades, [midi == 69]);
      expect((player.played.single.events.single as NoteEvent).midi, midi);
    }
  });

  test(
      'Final tasks have actual pulse, notes, chord audio and dictation material',
      () {
    final pulse = tasks('L02-01').last.pulse!;
    expect(pulse.beats, 16);
    expect(pulse.audio.events.whereType<SoundEvent>(), hasLength(8));
    expect(pulse.score([38]).correct, isFalse);
    expect(pulse.score(List.generate(16, pulse.beatMs)).correct, isTrue);
    final order = tasks('L03-01').last;
    final sorted = order.sequence.map((i) => order.staff[i]).toList();
    expect(sorted, hasLength(4));
    expect(sorted, orderedEquals([...order.staff]..sort()));
    final melody = tasks('L03-04').last;
    expect(melody.staff, hasLength(8));
    expect(melody.sequence.map((i) => i + melody.pianoStart!), melody.staff);
    final chords = tasks('L08-07').where((s) => s.kind == 'transfer');
    expect(chords, hasLength(12));
    expect(
        chords
            .map((s) => (s.audio!.events.single as ChordEvent).sustained)
            .toSet(),
        {true, false});
    expect(chords.map((s) => s.options[s.correctIndex]).toSet(), hasLength(4));
    final dictation = tasks('L10-05').last;
    final tokens = dictation.sequence.map((i) => dictation.options[i]).toList();
    expect(RhythmDictation.barFits(tokens, beatsInBar: 4), isTrue);
    expect(tokens, contains('четвертная пауза'));
    expect(dictation.audio!.events.skip(8), hasLength(tokens.length));
  });

  testWidgets(
      'An audio sequence stays locked until playback and waits for the whole answer',
      (t) async {
    final step = tasks('L10-05').last;
    final grades = <bool>[];
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListeningTask(
                step: step,
                freeReplays: 2,
                answered: false,
                player: RecordingPlayer(),
                onAnswer: grades.add))));
    expect(
        t
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'четверть'))
            .onPressed,
        isNull);
    await t.tap(find.text('Слушать'));
    await t.pumpAndSettle();
    for (final i in step.sequence) {
      expect(grades, isEmpty);
      await t.tap(find.widgetWithText(FilledButton, step.options[i]));
      await t.pumpAndSettle();
    }
    expect(grades, [true]);
  });
}
