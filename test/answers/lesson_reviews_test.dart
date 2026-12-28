import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/practice/progress/practice_attempt.dart';
import 'package:solfege_app/features/theory/level0/lesson_review.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
      '56 lesson reviews test the right skill with varied answers and positions',
      () async {
    final catalog = await const CurriculumAssetSource().load();
    final lessons = catalog.lessons.where((l) => l.mvpStatus.isMvp);
    expect(lessons, hasLength(56));
    for (final lesson in lessons) {
      final skill = catalog.competency(lesson.primaryCompetency);
      final rules = lessonPolicy(catalog, lesson).rules;
      expect(rules.immediateMinAccuracy,
          greaterThanOrEqualTo(skill.initialPassMinAccuracy));
      expect(rules.delayedMinAccuracy,
          greaterThanOrEqualTo(skill.coldReviewMinAccuracy));
      expect(rules.delayedMinAccuracy,
          greaterThanOrEqualTo(skill.delayedThreshold));
      expect(rules.delayedMinItems,
          greaterThanOrEqualTo(skill.coldReviewMinItems));
      expect(rules.delayedMinItems,
          greaterThanOrEqualTo(lesson.raw['cold_review']['check_items']));
      for (final seed in [0, 1, 7, 23, 50, 91]) {
        final plan = lessonReviewPlan(lesson,
            count: rules.delayedMinItems, seed: seed, coldReview: true);
        expect(plan.primaryCompetency, skill.id);
        expect(plan.steps, hasLength(rules.delayedMinItems));
        final answers = <Object, int>{};
        for (final step in plan.steps) {
          if (step.pulse != null) {
            expect(
                ['L00-06', 'L02-01', 'L02-05', 'L02-06'], contains(lesson.id));
            expect(step.calibrate, isTrue);
            continue;
          }
          expect(step.options.toSet(), hasLength(step.options.length),
              reason: lesson.id);
          expect(step.options.length, greaterThanOrEqualTo(2),
              reason: lesson.id);
          if (step.keyMidi.isNotEmpty) {
            expect(step.keyMidi, hasLength(step.options.length));
          }
          if (skill.skillType == 'aural') {
            expect(step.audio, isNotNull, reason: lesson.id);
          }
          for (final key in [
            step.correctIndex,
            step.options[step.correctIndex]
          ]) {
            final count = answers.update(key, (n) => n + 1, ifAbsent: () => 1);
            expect(
                count / plan.steps.length, lessThan(rules.delayedMinAccuracy),
                reason: '${lesson.id}: $key');
          }
        }
      }
    }
  });
}
