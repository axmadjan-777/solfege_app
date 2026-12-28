import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_catalog.dart';
import 'package:solfege_app/features/practice/audio/audio_sequence.dart';
import 'package:solfege_app/features/practice/trainers/degree_dictation.dart';
import 'package:solfege_app/features/practice/trainers/stage_catalog.dart';
import 'package:solfege_app/features/practice/trainers/triad_formulas.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CurriculumCatalog catalog;
  setUpAll(() async {
    catalog = await const CurriculumAssetSource().load();
  });

  List<StageTask> tasks(String id, int stage) =>
      buildStageSession(set: catalog.practiceSet(id), stage: stage, seed: 11)
          .tasks;

  test('All 33 rounds respect size, accuracy, input and visible hints', () {
    var count = 0;
    for (final set in catalog.practiceSets
        .where((p) => stageSessionSetIds.contains(p.id))) {
      for (final spec in set.stages.where((s) =>
          s.mvpStatus.isMvp &&
          stageUnavailableReason(set.id, s.stage) == null)) {
        final id = '${set.id}/${spec.stage}';
        final params = spec.params;
        final run = buildStageSession(set: set, stage: spec.stage, seed: 7);
        count++;
        expect(run.tasks, hasLength(params['items_per_session'] as int),
            reason: id);
        expect(run.minItems, spec.pass['min_items'], reason: id);
        expect(run.minAccuracy, spec.pass['min_accuracy'], reason: id);
        final enough = (run.tasks.length * run.minAccuracy).ceil();
        final times = List.filled(run.tasks.length, 100);
        expect(run.passed(enough, responseMs: times), isTrue, reason: id);
        expect(run.passed(enough - 1, responseMs: times), isFalse, reason: id);
        for (final task in run.tasks) {
          expect(task.showNotation, spec.showsNotation, reason: id);
          if (task.showNotation) {
            expect(task.visible, isNotEmpty, reason: id);
          } else {
            expect(task.visible, isNull, reason: id);
          }
          if (params.containsKey('options')) {
            expect(
                task.input == StageInput.choice
                    ? task.choices.length
                    : task.tiles.length,
                params['options'],
                reason: id);
          }
          if (params.containsKey('keys')) {
            expect(params['keys'], contains(task.tonality), reason: id);
          }
          if (params.containsKey('midi_low')) {
            expect(task.soundedMidi, isNotEmpty, reason: id);
            expect(
                task.soundedMidi,
                everyElement(
                    inInclusiveRange(params['midi_low'], params['midi_high'])),
                reason: id);
          }
        }
      }
    }
    expect(count, 33);
  });

  test('Ear tasks use the configured note lengths in actual playback', () {
    for (final id in ['PR-01', 'PR-03']) {
      for (final spec in catalog.practiceSet(id).stages.where((s) =>
          s.mvpStatus.isMvp && stageUnavailableReason(id, s.stage) == null)) {
        for (final task in tasks(id, spec.stage)) {
          final notes = task.audio!.events.whereType<NoteEvent>();
          expect(notes.map((n) => n.midi), task.soundedMidi);
          expect(notes.map((n) => n.durationMs),
              everyElement(spec.params['note_duration_ms']),
              reason: '$id/${spec.stage}');
        }
      }
    }
  });

  test('PR-01/12 cadence and target share the announced major key', () {
    const tonic = {'G': 67, 'F': 65, 'D': 62, 'Bb': 70, 'A': 69};
    final transfer = tasks('PR-01', 12);
    expect(transfer.map((t) => t.tonality).toSet(), tonic.keys.toSet());
    for (final (i, task) in transfer.indexed) {
      final root = tonic[task.tonality]!;
      final chords = task.audio!.events.whereType<ChordEvent>();
      expect(chords.map((c) => c.midi.first % 12),
          [root % 12, root % 12, (root + 2) % 12, root % 12]);
      expect(DegreeDictation.degreeNumber(root, task.soundedMidi.single),
          int.parse(task.answer));
      if (i.isOdd) expect(task.tonality, transfer[i - 1].tonality);
    }
  });

  test('PR-06 uses different roots without repeating the same triad', () {
    for (final stage in catalog
        .practiceSet('PR-06')
        .stages
        .where((s) => s.mvpStatus.isMvp)) {
      final round = tasks('PR-06', stage.stage);
      expect(
          round.map((t) => t.soundedMidi.first).toSet().length, greaterThan(1));
      expect(round.map((t) => t.soundedMidi.join(',')).toSet(),
          hasLength(round.length));
      expect(round.map((t) => TriadFormulas.classify(t.soundedMidi)).toSet(),
          unorderedEquals(stage.params['chord_types'] as List));
      for (final task in round) {
        expect(task.audio!.events.whereType<ChordEvent>().single.midi,
            task.soundedMidi);
      }
    }
  });

  test('PR-08 respects treble A3–G5, bass C3–C4 and alternating clefs', () {
    final treble = tasks('PR-08', 2).map((t) => t.soundedMidi.single);
    expect(treble, everyElement(inInclusiveRange(57, 79)));
    expect(treble,
        containsAll([57, 59, 60, 62, 64, 65, 67, 69, 71, 72, 74, 76, 77, 79]));
    for (final task in tasks('PR-08', 4)) {
      expect(task.soundedMidi.single, inInclusiveRange(48, 60));
    }
    for (final (i, task) in tasks('PR-08', 5).indexed) {
      expect(task.visible!.startsWith('Басовый'), i.isEven);
      expect(task.soundedMidi.single,
          i.isEven ? inInclusiveRange(48, 60) : inInclusiveRange(57, 79));
    }
  });

  test('PR-04/2 uses keyboard tiles for the upper note', () {
    for (final task in tasks('PR-04', 2)) {
      expect(task.tiles, hasLength(12));
      expect(task.tiles.indexOf(task.answer) + 60, task.soundedMidi.single);
    }
  });

  test('PR-10 progresses from choices to assembling one and two bars', () {
    for (final stage in [1, 2]) {
      final round = tasks('PR-10', stage);
      for (final (i, task) in round.indexed) {
        expect(task.answer.split(' / '), hasLength(stage));
        if (stage == 1 && i < round.length ~/ 2) {
          expect(task.choices.toSet(), hasLength(3));
        } else {
          expect(task.input, StageInput.sequence);
          expect(task.sequenceLength, splitRhythmBar(task.answer).length);
          expect(task.answerable, isTrue);
          if (stage == 2) {
            expect(task.tiles,
                containsAll(['четвертная пауза', 'половинная пауза', '/']));
          }
        }
      }
    }
  });
}
