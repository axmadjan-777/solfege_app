import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/practice/progress/clock.dart';
import 'package:solfege_app/features/practice/progress/progress_store.dart';
import 'package:solfege_app/features/practice/progress/stage_progress.dart';
import 'package:solfege_app/features/practice/trainers/stage_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('A shared skill only permits review of a passed stage when due',
      () async {
    final catalog = await const CurriculumAssetSource().load();
    final set = catalog.practiceSet('PR-03');
    const skill = 'ear.interval.m3_M3';
    final profile = stageCompetencyPolicy(
        catalog: catalog, stage: set.stages.first, competencyId: skill);
    final clock = FixedClock(DateTime.utc(2026, 1, 1));
    final store =
        MemoryProgressStore(clock: clock, rules: catalog.config.masteryRules)
          ..recordSession(SessionDraft(
              competencyId: skill,
              competencyPolicies: {skill: profile},
              sessionId: 'practice',
              correct: List.filled(profile.rules.immediateWindow, true),
              policy: profile.policy,
              tonality: 'C'))
          ..markStagePassed(set.id, 1);
    final practiceCount = store.book.attempts.length;

    String? blocked(int stage) => stageReviewBlockReason(
          catalog: catalog,
          set: set,
          stage: stage,
          competencyId: skill,
          store: store,
          now: clock.now(),
        );

    bool answer(int stage) => recordStageAnswer(
          store: store,
          catalog: catalog,
          set: set,
          stage: stage,
          task: buildStageSession(set: set, stage: stage, seed: 1).tasks.first,
          correct: true,
          sessionId: 'review',
          reviewCompetencyId: skill,
          now: clock.now(),
        );

    const tick = Duration(milliseconds: 1);
    clock.advance(
        Duration(hours: profile.policy.firstDelayRangeHours.$1) - tick);
    expect(blocked(1), isNotNull);
    expect(() => answer(1), throwsStateError);
    expect(store.book.attempts, hasLength(practiceCount));

    clock.advance(tick);
    expect(blocked(1), isNull);
    expect(blocked(2), isNotNull);
    expect(() => answer(2), throwsStateError);
    expect(answer(1), isTrue);
    // Reusing a valid review session must not open the next stage.
    expect(() => answer(2), throwsStateError);
    expect(store.book.attempts, hasLength(practiceCount + 1));
    expect(store.book.attempts.last.coldReview, isTrue);
    expect(store.book.passedStages[set.id], [1]);
  });
}
