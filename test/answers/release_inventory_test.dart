import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_catalog.dart';
import 'package:solfege_app/features/practice/trainers/stage_catalog.dart';
import 'package:solfege_app/features/theory/level0/level0_plan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CurriculumCatalog catalog;
  setUpAll(() async {
    catalog = await const CurriculumAssetSource().load();
  });

  test(
      'Every MVP lesson has prerequisites inside the course and a playable plan',
      () {
    final lessons = catalog.lessons.where((l) => l.mvpStatus.isMvp);
    final ids = lessons.map((l) => l.id).toSet();
    expect(ids, hasLength(56));
    for (final lesson in lessons) {
      for (final ref in lesson.prerequisites) {
        if (ref.lessonId != null) {
          expect(ids, contains(ref.lessonId), reason: lesson.id);
        }
      }
      final plan = Level0Plan.fromLesson(lesson);
      final tasks = plan.steps.where((s) => !s.isExplanation);
      expect(tasks, isNotEmpty, reason: lesson.id);
      for (final task in tasks) {
        if (task.pulse != null) {
          expect(task.pulse!.beats, greaterThan(0));
        } else if (task.templateId == 'T03' || task.sounds.isNotEmpty) {
          expect(task.correctIndexes, isNotEmpty, reason: lesson.id);
          expect(
              task.correctIndexes
                  .every((i) => i >= 0 && i < task.options.length),
              isTrue,
              reason: lesson.id);
        } else {
          expect(
              task.correctIndex, inInclusiveRange(0, task.options.length - 1),
              reason: lesson.id);
        }
      }
    }
  });

  test('Stage offers lead to answerable sessions or a clear deferral', () {
    final postponed = <String>{};
    final rounds = <String>{};
    final service = <String>{};
    for (final set in catalog.practiceSets.where((p) => p.mvpStatus.isMvp)) {
      final passed = set.stages.map((s) => s.stage).toSet();
      final offers = stageOffers(set, passed);
      for (final spec in set.stages.where((s) => s.mvpStatus.isMvp)) {
        final id = '${set.id}/${spec.stage}';
        if (!stageSessionSetIds.contains(set.id)) {
          service.add(id);
          continue;
        }
        final offer = offers.singleWhere((o) => o.stage == spec.stage);
        if (offer.access == StageAccess.soon) {
          expect(offer.unavailableReason, isNotEmpty, reason: id);
          expect(() => buildStageSession(set: set, stage: spec.stage, seed: 1),
              throwsStateError,
              reason: id);
          postponed.add(id);
          continue;
        }
        expect(offer.access, StageAccess.open, reason: id);
        final run = buildStageSession(set: set, stage: spec.stage, seed: 1);
        expect(run.tasks, isNotEmpty, reason: id);
        expect(run.tasks.every((t) => t.answerable), isTrue, reason: id);
        expect(
            run.passed(run.tasks.length,
                responseMs: List.filled(run.tasks.length, 100)),
            isTrue,
            reason: id);
        rounds.add(id);
      }
    }
    expect(rounds, hasLength(33));
    expect(service, {'PR-15/1', 'PR-16/1', 'PR-16/2'});
    expect(postponed, {'PR-01/11', 'PR-09/3', 'PR-09/4', 'PR-13/1', 'PR-13/2'});
  });
}
