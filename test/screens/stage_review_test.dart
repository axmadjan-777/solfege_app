import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/core/theme/app_theme.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/practice/audio/audio_sequence.dart';
import 'package:solfege_app/features/practice/progress/clock.dart';
import 'package:solfege_app/features/practice/progress/progress_store.dart';
import 'package:solfege_app/features/practice/progress/stage_progress.dart';
import 'package:solfege_app/features/practice/screens/stage_list_screen.dart';
import 'package:solfege_app/features/practice/screens/stage_run_screen.dart';

import '../support/recording_player.dart';

void main() {
  testWidgets('PR-03 repeats only a passed stage and waits for the review date',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final catalog =
        (await tester.runAsync(const CurriculumAssetSource().load))!;
    final clock = FixedClock(DateTime.utc(2026, 12, 1));
    final store =
        MemoryProgressStore(clock: clock, rules: catalog.config.masteryRules);
    final set = catalog.practiceSet('PR-03');
    final skill = set.stages.first.competencyIds.single;
    final rules = stageCompetencyPolicy(
        catalog: catalog, stage: set.stages.first, competencyId: skill);
    final player = RecordingPlayer();
    final first = find.byKey(const Key('stage-PR-03-1'));
    final second = find.byKey(const Key('stage-PR-03-2'));
    final review = find.byKey(Key('stage-review-PR-03-1-$skill'));
    final otherReview = find.byKey(Key('stage-review-PR-03-2-$skill'));
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> answer() async {
      expect(find.text('Какой интервал шире?'), findsOneWidget);
      expect(find.text('м3'), findsNothing);
      final notes = player.played.last.events
          .whereType<NoteEvent>()
          .map((n) => n.midi)
          .toList();
      expect(notes, hasLength(4));
      final wider = notes[1] - notes[0] > notes[3] - notes[2];
      await tap(find.text(wider ? 'первый шире' : 'второй шире'));
    }

    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.wave,
        home: StageListScreen(
            set: set,
            player: player,
            catalog: catalog,
            clock: clock,
            progress: store)));
    await tester.pumpAndSettle();
    expect(find.text('Повторение станет доступно после сдачи этапа.'),
        findsOneWidget);
    expect(tester.widget<ListTile>(second).enabled, isFalse);
    expect(player.played, isEmpty);
    await tap(first);
    await answer();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(store.book.passedStages, isEmpty);
    expect(tester.widget<ListTile>(second).enabled, isFalse);
    expect(review, findsNothing);
    expect(find.byKey(const Key('practice-review')), findsNothing);
    await tap(first);
    for (var i = 0; i < 10; i++) {
      await answer();
      await tap(find.text(i == 9 ? 'Итог' : 'Дальше'));
    }
    await tap(find.text('К этапам'));
    expect(store.book.passedStages['PR-03'], [1]);
    expect(find.text('Пройдено · Повторить тренировку'), findsOneWidget);
    expect(tester.widget<ListTile>(second).enabled, isTrue);
    expect(otherReview, findsNothing);
    await tap(first);
    expect(
        tester
            .widget<StageRunScreen>(find.byType(StageRunScreen))
            .reviewCompetencyId,
        isNull);
    await answer();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(store.book.attempts, hasLength(12));
    expect(store.book.attempts.every((a) => !a.coldReview), isTrue);
    expect(tester.widget<TextButton>(review).onPressed, isNull);
    expect(find.text('Отложенная проверка · Малая и большая терции'),
        findsOneWidget);
    expect(find.textContaining('Доступно через'), findsOneWidget);
    expect(otherReview, findsNothing);

    final delay = Duration(hours: rules.policy.firstDelayRangeHours.$1);
    clock.advance(delay);
    await tester.pump(delay);
    expect(tester.widget<TextButton>(review).onPressed, isNotNull);
    await tap(review);
    expect(
        tester
            .widget<StageRunScreen>(find.byType(StageRunScreen))
            .reviewCompetencyId,
        skill);
    final pair = player.played.last.events.whereType<NoteEvent>().toList();
    expect(pair, hasLength(2));
    final steps = (pair.last.midi - pair.first.midi).abs();
    expect(steps, anyOf(3, 4));
    await tap(find.text(steps == 3 ? 'м3' : 'б3'));
    expect(store.book.attempts.last.isCorrect, isTrue);
    expect(store.book.attempts.last.coldReview, isTrue);
    expect(store.book.passedStages['PR-03'], [1]);
  });
}
