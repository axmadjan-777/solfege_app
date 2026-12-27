import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_catalog.dart';
import 'package:solfege_app/features/practice/audio/audio_sequence.dart';
import 'package:solfege_app/features/theory/level0/level0_plan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CurriculumCatalog catalog;
  setUpAll(() async {
    catalog = await const CurriculumAssetSource().load();
  });

  List<Level0Step> tasks(String id) =>
      Level0Plan.fromLesson(catalog.lesson(id)).steps.skip(1).toList();

  List<SoundEvent> sounds(Level0Step step) =>
      step.audio!.events.whereType<SoundEvent>().toList();

  String answer(Level0Step step) => step.options[step.correctIndex];

  test('Pitch, duration and contour prompts do not give away the sounds', () {
    for (final id in ['L00-02', 'L00-03', 'L00-05']) {
      final steps = tasks(id);
      expect(steps, hasLength(2));
      for (final step in steps) {
        expect(
            step.body,
            isNot(matches(RegExp('относительно|контур до|контур ми',
                caseSensitive: false))));
      }
    }
  });

  test('A pitch pair changes only pitch, ending with unison', () {
    final steps = tasks('L00-02');
    expect(steps.map(answer), ['выше', 'так же']);
    for (final step in steps) {
      final pair = sounds(step);
      expect(pair, hasLength(2));
      expect(pair.map((e) => e.volume).toSet(), hasLength(1));
      expect(pair.map((e) => e.durationMs), everyElement(900));
      expect(pair.map((e) => e.kind), everyElement(SoundKind.piano));
      expect(pair.last.midi - pair.first.midi,
          step == steps.first ? greaterThanOrEqualTo(7) : equals(0));
    }
  });

  test('Duration pairs use the lesson values with the same dynamics and key',
      () {
    final steps = tasks('L00-03');
    final lengths = catalog.lesson('L00-03').exerciseParams['durations_ms'];
    expect(steps.map(answer), ['короче', 'дольше']);
    for (final step in steps) {
      final pair = sounds(step);
      expect(pair, hasLength(2));
      expect(pair.first.midi, pair.last.midi);
      expect(pair.first.volume, pair.last.volume);
      expect(pair.first.kind, pair.last.kind);
      expect(pair.map((e) => e.durationMs), everyElement(isIn(lengths)));
      expect(pair.last.durationMs < pair.first.durationMs,
          answer(step) == 'короче');
    }
  });

  test('Dynamics and timbre are isolated before the four-note transfer', () {
    final steps = tasks('L00-04');
    expect(steps, hasLength(11));
    for (final step in steps.take(3)) {
      final pair = sounds(step);
      expect(pair.first.midi, pair.last.midi);
      expect(pair.first.kind, pair.last.kind);
      expect(pair.first.volume, isNot(pair.last.volume));
      expect(pair.last.volume > pair.first.volume, answer(step) == 'громче');
    }
    final choices = steps.skip(3).take(7);
    expect(choices.map(answer).toSet(), {'тот же тембр', 'другой тембр'});
    for (final step in choices) {
      final pair = sounds(step);
      expect(pair.first.midi, pair.last.midi);
      expect(pair.first.volume, pair.last.volume);
      expect(pair.last.kind == pair.first.kind, answer(step) == 'тот же тембр');
    }
    final transfer = sounds(steps.last);
    expect(transfer, hasLength(4));
    expect(transfer.map((e) => e.midi).toSet(), hasLength(4));
    expect(transfer.map((e) => e.kind).toSet(), hasLength(3));
    expect(transfer.where((e) => e.kind == SoundKind.piano), hasLength(2));
    expect(answer(steps.last), 'фортепиано');
  });

  test('Ascending and turning examples follow the selected contour', () {
    final steps = tasks('L00-05');
    final up = sounds(steps.first).map((e) => e.midi).toList();
    final turn = sounds(steps.last).map((e) => e.midi).toList();
    expect(up.first < up[1] && up[1] < up.last, isTrue);
    expect(turn.first > turn[1] && turn[1] < turn.last, isTrue);
    expect(steps.map(answer), ['вверх', 'с поворотом']);
  });

  test('One count-in bar precedes four audible groups in both meters', () {
    final lesson = catalog.lesson('L00-07');
    final steps = tasks(lesson.id);
    expect(steps, hasLength(lesson.learningItems + lesson.checkItems + 1));
    expect(steps.map(answer).toSet(), {'на два', 'на три'});
    final beatMs = (60000 / lesson.audio['tempo_bpm']).round();
    for (final step in steps) {
      final meter = answer(step) == 'на два' ? 2 : 3;
      final events = step.audio!.events;
      expect(events, hasLength(2 * 5 * meter));
      for (int i = 0; i < events.length; i += 2) {
        expect(events[i].durationMs + events[i + 1].durationMs, beatMs);
      }
      final beats = sounds(step);
      expect(
          beats.take(meter).map((e) => e.kind), everyElement(SoundKind.click));
      final music = beats.skip(meter).toList();
      expect(music.map((e) => e.kind), isNot(contains(SoundKind.click)));
      expect(music.first.volume, greaterThan(music[1].volume));
      for (final (index, note) in music.indexed) {
        expect(note.volume,
            index % meter == 0 ? music.first.volume : music[1].volume);
      }
    }
  });

  test('Keyboard step plays the selected key, including wrong answers', () {
    final steps = tasks('L00-08');
    expect(steps.map(answer), ['до', 'ре']);
    for (final step in steps) {
      expect(step.audio, isNull);
      expect(step.options, ['до', 'ре']);
      expect(step.keyMidi, [60, 62]);
    }
  });
}
