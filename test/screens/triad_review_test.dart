import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solfege_app/core/theme/app_theme.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/practice/audio/audio_sequence.dart';
import 'package:solfege_app/features/practice/progress/attempt.dart';
import 'package:solfege_app/features/practice/progress/clock.dart';
import 'package:solfege_app/features/practice/progress/progress_store.dart';
import 'package:solfege_app/features/practice/progress/stage_progress.dart';
import 'package:solfege_app/features/practice/screens/stage_list_screen.dart';

import '../support/recording_player.dart';

void main() {
  testWidgets('PR-06/1 checks only the selected triad after a fresh delay',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final catalog =
        (await tester.runAsync(const CurriculumAssetSource().load))!;
    final set = catalog.practiceSet('PR-06');
    const major = 'ear.triad.major';
    const minor = 'ear.triad.minor';
    const delay = Duration(hours: 20);
    final clock = FixedClock(DateTime.utc(2026, 12, 1));
    final player = RecordingPlayer();
    final review = find.byKey(const Key('stage-review-PR-06-1-$major'));
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    SharedPreferencesProgressStore open() => SharedPreferencesProgressStore(
          preferences: preferences,
          clock: clock,
          rules: catalog.config.masteryRules,
        );
    var store = open()..markStagePassed(set.id, 1);

    void train(String id) {
      final profile = stageCompetencyPolicy(
          catalog: catalog, stage: set.stages.first, competencyId: id);
      store.recordSession(SessionDraft(
        competencyId: id,
        sessionId: 'train/$id/${clock.now()}',
        competencyPolicies: {id: profile},
        correct: List.filled(profile.rules.immediateWindow, true),
        policy: profile.policy,
        tonality: 'C',
      ));
      expect(store.snapshot(id).provisionalAt, clock.now());
    }

    Future<void> reopen() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await preferences.reload();
      store = open();
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.wave,
          home: StageListScreen(
              set: set,
              player: player,
              catalog: catalog,
              clock: clock,
              progress: store)));
      await tester.pumpAndSettle();
    }

    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> check({bool constant = false, int count = 6}) async {
      expect(tester.widget<TextButton>(review).onPressed, isNotNull);
      await tap(review);
      for (var i = 1; i <= count; i++) {
        expect(find.text('$i / 6'), findsOneWidget);
        final notes =
            player.played.last.events.whereType<ChordEvent>().single.midi;
        final isMajor = notes[1] - notes[0] == 4;
        await tap(find.text(constant || isMajor ? 'большое' : 'малое'));
        final attempt = store.book.attempts.last;
        expect(attempt.coldReview, isTrue);
        expect(attempt.competencyIds, [major]);
        expect(attempt.isCorrect, !constant || isMajor);
        if (i < 6) {
          expect(store.snapshot(major).status,
              CompetencyStatus.provisionallyPassed);
        }
        await tap(find.text(i == 6 ? 'Итог' : 'Дальше'));
      }
      if (count < 6) {
        await tester.pageBack();
        await tester.pumpAndSettle();
      } else {
        expect(
            find.text(constant ? 'Нужно повторить тренировку' : 'Навык освоен'),
            findsOneWidget);
        await tap(find.text('К этапам'));
      }
    }

    train(major);
    train(minor);
    final originalMinor = store.snapshot(minor).toJson();
    final trainedAt = clock.now();
    const lastSecond = Duration(seconds: 1);
    clock.advance(delay - lastSecond);
    await reopen();
    expect(store.snapshot(major).provisionalAt, trainedAt);
    expect(tester.widget<TextButton>(review).onPressed, isNull);
    expect(player.played, isEmpty);
    clock.advance(lastSecond);
    await tester.pump(lastSecond);
    await check(count: 5);
    await reopen();
    expect(store.snapshot(major).status, CompetencyStatus.provisionallyPassed);
    expect(store.book.attempts.where((a) => a.coldReview), hasLength(5));
    await check(constant: true);
    await reopen();
    expect(store.snapshot(major).status, CompetencyStatus.needsReview);
    expect(store.snapshot(major).provisionalAt, isNull);
    expect(review, findsNothing);
    expect(store.snapshot(minor).toJson(), originalMinor);
    expect(store.book.passedStages[set.id], [1]);

    train(major);
    await reopen();
    expect(tester.widget<TextButton>(review).onPressed, isNull);
    clock.advance(delay);
    await tester.pump(delay);
    await check();
    await reopen();
    expect(review, findsNothing);
    expect(store.snapshot(major).status, CompetencyStatus.mastered);
    expect(store.snapshot(minor).toJson(), originalMinor);
    expect(store.book.passedStages[set.id], [1]);
    final cold = store.book.attempts.where((a) => a.coldReview);
    expect(cold, hasLength(17));
    expect(cold.map((a) => a.sessionId).toSet(), hasLength(3));
  });
}
