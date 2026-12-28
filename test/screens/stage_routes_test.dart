import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/core/theme/app_theme.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_catalog.dart';
import 'package:solfege_app/features/practice/progress/clock.dart';
import 'package:solfege_app/features/practice/progress/progress_store.dart';
import 'package:solfege_app/features/practice/screens/practice_map_screen.dart';
import 'package:solfege_app/features/practice/screens/stage_list_screen.dart';
import 'package:solfege_app/features/practice/screens/stage_run_screen.dart';
import 'package:solfege_app/features/practice/trainers/stage_catalog.dart';
import 'package:solfege_app/features/practice/widgets/practice_controls.dart';

import '../support/recording_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CurriculumCatalog catalog;
  setUpAll(() async {
    catalog = await const CurriculumAssetSource().load();
  });

  // The two timed rounds have their own clock-driven scenarios.
  const routes = {
    'PR-01': [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12],
    'PR-03': [1, 2, 3],
    'PR-04': [1, 2],
    'PR-05': [1, 2],
    'PR-06': [1, 2, 3],
    'PR-07': [1, 2, 4],
    'PR-08': [1, 2, 3, 4, 5],
    'PR-09': [1, 2],
    'PR-10': [1, 2],
  };

  for (final entry in routes.entries) {
    final id = entry.key;
    testWidgets(
        '$id opens from the map and unlocks only the next released stage',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 4200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final clock = FixedClock(DateTime.utc(2026, 12));
      final store =
          MemoryProgressStore(clock: clock, rules: catalog.config.masteryRules);
      final set = catalog.practiceSet(id);
      final passed = <int>[];
      final skipped =
          set.stages.map((s) => s.stage).where((n) => !entry.value.contains(n));
      Finder tile(int n) => find.byKey(Key('stage-$id-$n'));
      ListTile stage(int n) => tester.widget<ListTile>(tile(n));

      Future<void> tap(Finder target, {bool navigate = false}) async {
        if (target.hitTestable().evaluate().isEmpty) {
          await tester.ensureVisible(target);
          await tester.pump();
        }
        await tester.tap(target);
        if (navigate) {
          await tester.pumpAndSettle();
        } else {
          await tester.pump();
        }
      }

      Future<void> run(int number, {bool succeed = true}) async {
        await tap(tile(number), navigate: true);
        final screen =
            tester.widget<StageRunScreen>(find.byType(StageRunScreen));
        expect(screen.set.id, id);
        expect(screen.stage, number);
        final plan =
            buildStageSession(set: set, stage: number, seed: screen.seed);
        final before = store.book.attempts.length;
        for (final (i, task) in plan.tasks.indexed) {
          expect(find.text('${i + 1} / ${plan.tasks.length}'), findsOneWidget);
          final inputs = switch (task.input) {
            StageInput.choice => [
                succeed
                    ? task.answer
                    : task.choices.firstWhere((c) => c != task.answer)
              ],
            StageInput.sequence => splitRhythmBar(task.answer),
            StageInput.tap => throw StateError('Use a timed test instead'),
          };
          for (final value in inputs) {
            if (task.input == StageInput.sequence &&
                (id == 'PR-04' || id == 'PR-07')) {
              await tap(find.byKey(
                  Key('practice-key-${60 + task.tiles.indexOf(value)}')));
            } else {
              await tap(find.descendant(
                  of: find.byType(AnswerGrid), matching: find.text(value)));
            }
          }
          await tap(find.text(i + 1 == plan.tasks.length ? 'Итог' : 'Дальше'));
        }
        expect(find.text('Итог тренировки'), findsOneWidget);
        expect(find.text(succeed ? 'Этап пройден' : 'Пока не сдано'),
            findsOneWidget);
        final report = store.book.stageReports['$id/$number']!;
        expect(report.passed, succeed);
        expect(report.answers, hasLength(plan.tasks.length));
        expect(report.correct, everyElement(succeed));
        final answers = store.book.attempts.skip(before);
        expect(
            answers,
            hasLength(plan.tasks
                .where((task) => task.competencyIds.isNotEmpty)
                .length));
        expect(
            answers.every((a) =>
                a.isCorrect == succeed &&
                a.sessionId.startsWith('$id/$number/')),
            isTrue);
        if (succeed) passed.add(number);
        expect(store.book.passedStages,
            passed.isEmpty ? isEmpty : equals({id: passed}));
        await tap(find.text('К этапам'), navigate: true);
      }

      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.wave,
          home: PracticeMapScreen(
              catalog: catalog,
              player: RecordingPlayer(),
              clock: clock,
              progress: store,
              isMastered: (_) => true)));
      await tap(find.text(set.title), navigate: true);
      expect(find.byType(StageListScreen), findsOneWidget);
      for (final n in skipped) {
        expect(stage(n).enabled, isFalse);
        expect((stage(n).subtitle as Text).data, startsWith('Скоро'));
      }
      if (id == 'PR-03') {
        await run(1, succeed: false);
        expect(stage(2).enabled, isFalse);
        await tap(find.byKey(const Key('stage-result-PR-03/1')),
            navigate: true);
        expect(find.text('Пока не сдано · 0 из 10'), findsOneWidget);
        expect(find.text('Ошибка'), findsNWidgets(10));
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      for (final (index, n) in entry.value.indexed) {
        expect(stage(n).enabled, isTrue, reason: '$id/$n');
        for (final later in entry.value.skip(index + 1)) {
          expect(stage(later).enabled, isFalse, reason: '$id/$later before $n');
        }
        if (id == 'PR-08' && n == 3 || id == 'PR-09' && n == 1) {
          store.markStagePassed(id, n);
          passed.add(n);
          await tester.pageBack();
          await tester.pumpAndSettle();
          await tap(find.text(set.title), navigate: true);
        } else {
          await run(n);
        }
      }
      for (final n in skipped) {
        expect(stage(n).enabled, isFalse);
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
    });
  }
}
