import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_catalog.dart';
import 'package:solfege_app/features/practice/progress/stage_progress.dart';
import 'package:solfege_app/features/practice/trainers/interval_ear.dart';
import 'package:solfege_app/features/practice/trainers/stage_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CurriculumCatalog catalog;
  setUpAll(() async {
    catalog = await const CurriculumAssetSource().load();
  });

  for (final seed in [0, 2, 11, 99]) {
    test('Every choice review requires discrimination (seed $seed)', () {
      for (final set in catalog.practiceSets
          .where((set) => stageSessionSetIds.contains(set.id))) {
        for (final spec in set.stages.where((spec) =>
            spec.mvpStatus.isMvp &&
            stageUnavailableReason(set.id, spec.stage) == null)) {
          final normal =
              buildStageSession(set: set, stage: spec.stage, seed: seed);
          final inputs = normal.tasks.map((task) => task.input).toSet();
          if (!inputs.contains(StageInput.choice)) continue;
          for (final id in spec.competencyIds) {
            final key = '${set.id}/${spec.stage} $id';
            final rules = stageCompetencyPolicy(
                    catalog: catalog, stage: spec, competencyId: id)
                .rules;
            final plan = buildStageReviewSession(
              catalog: catalog,
              set: set,
              stage: spec.stage,
              competencyId: id,
              seed: seed,
            );
            expect(plan.setId, set.id, reason: key);
            expect(plan.stage, spec.stage, reason: key);
            expect(plan.minItems, rules.delayedMinItems, reason: key);
            expect(plan.tasks, hasLength(rules.delayedMinItems), reason: key);
            expect(plan.minAccuracy, rules.delayedMinAccuracy, reason: key);
            expect(plan.passed(plan.tasks.length), isTrue, reason: key);
            // PR-10/1 combines choosing a rhythm with assembling a bar.
            expect(plan.tasks.map((task) => task.input).toSet(),
                unorderedEquals(inputs),
                reason: key);
            for (final task in plan.tasks) {
              expect(task.competencyIds, [id], reason: key);
              expect(task.answerable, isTrue, reason: key);
            }
            final answers = plan.tasks.map((task) => task.answer).toList();
            for (final label in answers.toSet()) {
              final correct = answers.where((a) => a == label).length;
              expect(plan.passed(correct), isFalse, reason: '$key $answers');
            }
            _checkCoverage(plan, id, key);
          }
        }
      }
    });
  }
}

void _checkCoverage(StageSessionPlan plan, String id, String key) {
  final tasks = plan.tasks;
  final answers = tasks.map((task) => task.answer).toList();
  final choices = tasks.first.choices;
  final target = switch (id) {
    'ear.triad.major' => 'большое',
    'ear.triad.minor' => 'малое',
    'ear.triad.dim' => 'уменьшённое',
    'ear.triad.aug' => 'увеличенное',
    _ when id.startsWith('ear.degree.major.') => id.split('.').last,
    _ => null,
  };
  if (target != null) {
    final positives = answers.where((answer) => answer == target);
    expect(positives, hasLength((answers.length / 2).ceil()), reason: key);
    final contrasts = answers.where((answer) => answer != target).toSet();
    expect(contrasts.length, (choices.length - 1).clamp(1, answers.length ~/ 2),
        reason: key);
  }
  if (plan.setId == 'PR-03') {
    for (final task in tasks) {
      final notes = task.soundedMidi;
      expect(notes, hasLength(2), reason: key);
      expect(task.audio, isNotNull, reason: key);
      expect(IntervalEar.labelFor(notes.last - notes.first), task.answer,
          reason: key);
    }
    final labels = plan.stage <= 2 ? ['м3', 'б3'] : ['ч4', 'ч5'];
    expect(answers.toSet(), unorderedEquals(labels), reason: key);
  }
  if (choices.length == 2) {
    expect(answers.where((a) => a == choices.first),
        hasLength(answers.length ~/ 2),
        reason: key);
  }
  if (id == 'ear.degree.transfer_keys') {
    expect(answers, unorderedEquals(choices), reason: key);
    expect(tasks.map((task) => task.tonality), containsAll(['G', 'F']),
        reason: key);
  }
  if (id == 'chd.compare_four_types' || plan.setId == 'PR-09') {
    expect(answers, containsAll(choices), reason: key);
  }
  if (plan.setId == 'PR-08' && plan.stage == 2) {
    for (final task in tasks) {
      final note = task.soundedMidi.single;
      final expected = id == 'not.ledger_lines'
          ? note <= 60 || note >= 81
          : note >= 69 && note <= 79;
      expect(expected, isTrue, reason: key);
    }
  }
}
