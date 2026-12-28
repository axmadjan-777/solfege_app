import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_catalog.dart';
import 'package:solfege_app/features/practice/progress/attempt.dart';
import 'package:solfege_app/features/practice/progress/clock.dart';
import 'package:solfege_app/features/practice/progress/practice_attempt.dart';
import 'package:solfege_app/features/practice/progress/progress_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const id = 'integration';
  late CurriculumCatalog catalog;
  late FixedClock clock;
  late MemoryProgressStore store;
  setUpAll(() async {
    catalog = await const CurriculumAssetSource().load();
  });
  void record(int count, {String? review, bool correct = true}) {
    store.recordSession(SessionDraft(
      competencyId: id,
      sessionId: review ?? 'training',
      correct: List.filled(count, correct),
      coldReview: review != null,
      policy: catalog.config.policy('RP-integration'),
      tonality: 'C',
    ));
  }

  setUp(() {
    clock = FixedClock(DateTime.utc(2026, 1, 1));
    store =
        MemoryProgressStore(clock: clock, rules: catalog.config.masteryRules);
    record(12);
  });
  test('a critical miss blocks preliminary credit even when accuracy passes',
      () {
    final lesson = catalog.lesson('L00-01');
    final skill = lesson.primaryCompetency;
    final profile = lessonPolicy(catalog, lesson);
    final window = profile.rules.immediateWindow;
    store.recordSession(SessionDraft(
      competencyId: skill,
      competencyPolicies: {skill: profile},
      sessionId: 'first',
      correct: [false, ...List.filled(window - 1, true)],
      critical: const [true],
      policy: profile.policy,
      tonality: 'C',
    ));
    expect(store.snapshot(skill).provisionalAt, isNull);
    recordLessonResult(
        store: store, catalog: catalog, lesson: lesson, answers: const [true]);
    expect(store.snapshot(skill).status, CompetencyStatus.provisionallyPassed);
  });

  test('integration has a 24h minimum, including without a stage profile', () {
    clock.advance(const Duration(hours: 20));
    record(4, review: 'early');
    expect(store.snapshot(id).status, CompetencyStatus.provisionallyPassed);
    clock.advance(const Duration(hours: 4));
    record(4, review: 'ready');
    expect(store.snapshot(id).status, CompetencyStatus.mastered);
  });
  test('early evidence and other sessions cannot complete a review', () {
    clock.advance(const Duration(hours: 19));
    record(3, review: 'split');
    clock.advance(const Duration(hours: 5));
    record(1, review: 'split');
    expect(store.snapshot(id).status, CompetencyStatus.provisionallyPassed);
    record(3, review: 'another');
    expect(store.snapshot(id).status, CompetencyStatus.provisionallyPassed);
    record(1, review: 'another');
    expect(store.snapshot(id).status, CompetencyStatus.mastered);
  });
  test('demotion clears the previous training date and restarts the delay', () {
    clock.advance(const Duration(hours: 25));
    record(6, correct: false);
    expect(store.snapshot(id).status, CompetencyStatus.needsReview);
    expect(store.snapshot(id).provisionalAt, isNull);
    record(12);
    expect(store.snapshot(id).provisionalAt, clock.now());
    record(4, review: 'immediate');
    expect(store.snapshot(id).status, CompetencyStatus.provisionallyPassed);
  });
}
