import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_catalog.dart';
import 'package:solfege_app/features/practice/progress/clock.dart';
import 'package:solfege_app/features/practice/progress/attempt.dart';
import 'package:solfege_app/features/practice/progress/progress_rules.dart';
import 'package:solfege_app/features/practice/progress/practice_attempt.dart';
import 'package:solfege_app/features/practice/progress/progress_store.dart';
import 'package:solfege_app/features/practice/screens/daily_mix_screen.dart';
import 'package:solfege_app/features/practice/screens/practice_round_screen.dart';
import 'package:solfege_app/features/practice/screens/stage_run_screen.dart';
import 'package:solfege_app/features/practice/trainers/mix_exercises.dart';
import 'package:solfege_app/features/practice/screens/error_queue_screen.dart';
import 'package:solfege_app/features/practice/screens/practice_followup.dart';

import '../support/recording_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CurriculumCatalog catalog;
  late FixedClock clock;
  late MemoryProgressStore store;
  setUpAll(() async {
    catalog = await const CurriculumAssetSource().load();
  });
  setUp(() {
    clock = FixedClock(DateTime.utc(2026, 10, 5));
    store =
        MemoryProgressStore(clock: clock, rules: catalog.config.masteryRules);
  });

  void recordPastErrors() {
    recordLessonResult(
        store: store,
        catalog: catalog,
        lesson: catalog.findLesson('L06-03')!,
        answers: const [false]);
    for (final id in ['PR-02', 'PR-13']) {
      recordPracticeAnswer(
          store: store, catalog: catalog, setId: id, correct: false);
    }
  }

  DailyMixScreen mix() => practiceSetScreen(
      setId: 'PR-15',
      player: RecordingPlayer(),
      catalog: catalog,
      progress: store,
      clock: clock) as DailyMixScreen;

  test('Archived errors stay in the book and out of the mix', () {
    recordPastErrors();
    final ids = mix().plan.items.map((item) => item.id);
    expect(ids.where({'PR-02', 'PR-13', 'L06-03'}.contains), isEmpty);
    expect(store.openErrorTags(), containsAll(['PR-02', 'PR-13', 'L06-03']));
  });

  test('Due dates cannot put old or service tasks back into the plan', () {
    const tags = [
      'PR-13',
      'PR-02',
      'L06-03',
      'PR-15',
      'PR-16',
      'unknown',
      'PR-03',
      'L00-01'
    ];
    for (final tag in tags) {
      store.scheduleNextDayReturn(tag);
    }
    clock.advance(const Duration(days: 1));
    final screen = mix();
    expect(screen.dueNow, {'PR-03', 'L00-01'});
    expect(screen.plan.items.map((i) => i.id), ['PR-03', 'L00-01']);
    expect(store.book.returns.map((r) => r.tag), tags);
  });

  testWidgets('Only released errors are offered for repair, also by track',
      (tester) async {
    recordPastErrors();
    final lesson = catalog.findLesson('L00-01')!;
    recordLessonResult(
        store: store, catalog: catalog, lesson: lesson, answers: const [false]);
    for (final track in [null, catalog.findLesson('L06-03')!.skillTrack]) {
      await tester.pumpWidget(MaterialApp(
        home: ErrorQueueScreen(
            store: store,
            catalog: catalog,
            skillTrack: track,
            onColdReview: (_) {}),
      ));
      final included = track == null || track == lesson.skillTrack;
      expect(find.byType(ListTile), findsNWidgets(included ? 1 : 0));
      expect(find.text(lesson.title), included ? findsOneWidget : findsNothing);
      if (!included) {
        expect(find.textContaining('Очередь пуста'), findsOneWidget);
      }
    }
    expect(store.book.attempts, hasLength(4));
  });

  testWidgets(
      'Three weak skills ending on correct answers can still be repaired',
      (tester) async {
    const ids = ['L00-03', 'L00-04', 'L00-05'];
    for (final id in ids) {
      final lesson = catalog.findLesson(id)!;
      recordLessonResult(
          store: store,
          catalog: catalog,
          lesson: lesson,
          answers: const [false, true, false, true, false, true]);
      expect(store.snapshot(lesson.primaryCompetency).status,
          CompetencyStatus.needsReview);
    }
    expect(store.openErrorTags(), isEmpty);
    expect(repairTopics(catalog, store.book, track: 'perception'), ids);
    expect(repairTopics(catalog, store.book, track: 'rhythm'), isEmpty);
    expect(
        lessonGate(
            lesson: catalog.findLesson(ids.first)!,
            catalog: catalog,
            isMastered: (id) => id == 'snd.pitch_direction',
            needsReview: (id) =>
                store.snapshot(id).status == CompetencyStatus.needsReview),
        LessonGate.open);
    await tester.pumpWidget(MaterialApp(
        home: ErrorQueueScreen(
            store: store,
            catalog: catalog,
            skillTrack: 'perception',
            onColdReview: (_) {})));
    expect(find.byType(ListTile), findsNWidgets(3));
  });

  test('Mix draws distinct interval stimuli, including on retry', () {
    for (var seed = 0; seed < 30; seed++) {
      final draw = MixExercises(seed);
      final set = catalog.practiceSet('PR-03');
      final stimuli = [
        for (var i = 0; i < 4; i++) draw.next(set, store.book).task
      ];
      expect(stimuli.map((s) => s.soundedMidi.join(',')).toSet(), hasLength(4));
      expect(stimuli.map((s) => s.answer).toSet(), hasLength(2));
    }
  });

  testWidgets(
      'A single late tap cannot earn credit, completion or a second skill in a mix',
      (t) async {
    store.scheduleNextDayReturn('PR-09');
    clock.advance(const Duration(days: 1));
    await t.pumpWidget(MaterialApp(
        home: openPractice(
            setId: 'PR-15',
            player: RecordingPlayer(),
            catalog: catalog,
            progress: store,
            clock: clock)));
    expect(find.byType(PracticeRoundScreen), findsNothing);
    await t.tap(find.text('Начать'));
    await t.pumpAndSettle();
    expect(find.byType(StageRunScreen), findsOneWidget);
    clock.advance(const Duration(seconds: 10));
    await t.pump(const Duration(seconds: 10));
    await t.pumpAndSettle();
    expect(store.book.attempts.single.isCorrect, isFalse);
    expect(store.book.attempts.single.responseMs, 10000);
    expect(store.book.competencies.keys, ['rhy.pulse_tap']);
    expect(store.book.passedStages, isEmpty);
    expect(find.text('Повторить'), findsOneWidget);
    await t.tap(find.text('Дальше'));
    await t.pumpAndSettle();
    final exercise = t
        .widget<StageRunScreen>(find.byType(StageRunScreen))
        .mixExercise!
        .task
        .pulse!;
    final start = clock.now();
    for (var i = 0; i < 4; i++) {
      clock.current = start.add(Duration(milliseconds: exercise.beatMs(i)));
      final pad = find.byKey(const Key('stage-pulse'));
      await t.ensureVisible(pad);
      await t.pump();
      await t.tap(pad);
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(store.book.attempts.last.isCorrect, isTrue);
    await t.tap(find.text('Итог'));
    await t.pumpAndSettle();
    expect(find.textContaining('PR-09'), findsNothing);
    expect(find.textContaining('Завтра: Ритм'), findsOneWidget);
    expect(store.book.stageReports, isEmpty);
  });
}
