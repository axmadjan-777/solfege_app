import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solfege_app/core/theme/app_theme.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_catalog.dart';
import 'package:solfege_app/features/practice/progress/account_progress_store.dart';
import 'package:solfege_app/features/practice/progress/clock.dart';
import 'package:solfege_app/features/practice/progress/progress_store.dart';
import 'package:solfege_app/features/practice/screens/practice_map_screen.dart';
import 'package:solfege_app/features/practice/widgets/practice_controls.dart';

import '../support/recording_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CurriculumCatalog catalog;
  late SharedPreferences preferences;

  setUpAll(() async {
    catalog = await const CurriculumAssetSource().load();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
  });

  test('An unsuccessful replay updates the report but keeps earlier passes',
      () async {
    SharedPreferencesProgressStore open() => SharedPreferencesProgressStore(
          preferences: preferences,
          clock: FixedClock(DateTime.utc(2026, 12, 1)),
          rules: catalog.config.masteryRules,
        );
    final old = open()..markStagePassed('PR-03', 3);
    expect(old.book.toJson(), isNot(contains('stage_reports')));
    await preferences.reload();
    final current = open();
    expect(current.book.stageReports, isEmpty);
    current.finishStage(
        'PR-03',
        3,
        StageReport(
          passed: false,
          answers: ['м3', 'ч5'],
          correct: [false, true],
          responseMs: [410, 780],
        ));
    await preferences.reload();
    final book = open().book;
    expect(book.passedStages['PR-03'], [3]);
    final report = book.stageReports['PR-03/3']!;
    expect(report.passed, isFalse);
    expect(report.answers, ['м3', 'ч5']);
    expect(report.correct, [false, true]);
    expect(report.responseMs, [410, 780]);
    expect(book.attempts, isEmpty);
    expect(book.competencies, isEmpty);
  });

  for (final median in [2001, 2000]) {
    testWidgets('PR-08/3 at 100% and ${median}ms median survives reopening',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final clock = FixedClock(DateTime.utc(2026, 12, 1));
      const names = {
        69: 'ля',
        71: 'си',
        72: 'до',
        74: 'ре',
        76: 'ми',
        77: 'фа',
        79: 'соль'
      };
      const id = 'PR-08';
      final passed = median == 2000;
      // The mean falls on the opposite side of the threshold in both runs.
      final times = [passed ? 2300 : 1700, ...List.filled(29, median)];

      AccountProgressStore openBook() {
        final store = AccountProgressStore(
          preferences: preferences,
          userId: 'speed-user-$median',
          currentUserId: () => 'speed-user-$median',
          clock: clock,
          rules: catalog.config.masteryRules,
        );
        addTearDown(store.dispose);
        return store;
      }

      Future<void> tap(Finder target) async {
        if (target.hitTestable().evaluate().isEmpty) {
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
        }
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      final third = find.byKey(const Key('stage-PR-08-3'));
      final fourth = find.byKey(const Key('stage-PR-08-4'));
      Future<void> openStages(AccountProgressStore store) async {
        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.wave,
          home: PracticeMapScreen(
            catalog: catalog,
            progress: store,
            clock: clock,
            isMastered: (_) => true,
            player: RecordingPlayer(),
          ),
        ));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
            find.byKey(const Key('practice-PR-08')), 280);
        await tester.pumpAndSettle();
        await tap(find.text('Чтение нот'));
        expect(tester.widget<ListTile>(third).enabled, isTrue);
      }

      final original = openBook()
        ..markStagePassed(id, 1)
        ..markStagePassed(id, 2);
      await openStages(original);
      expect(tester.widget<ListTile>(fourth).enabled, isFalse);
      await tap(third);
      final picks = <String>[];
      for (final (index, ms) in times.indexed) {
        final staff = tester.widget<ReadingStaff>(find.byType(ReadingStaff));
        expect(staff.bass, isFalse);
        clock.advance(Duration(milliseconds: ms));
        picks.add(names[staff.midi]!);
        await tap(find.text(picks.last));
        await tap(find.text(index == 29 ? 'Итог' : 'Дальше'));
      }
      expect(find.text('30 из 30'), findsOneWidget);
      expect(find.text('Медиана ответа: $median мс; нужно не более 2000 мс'),
          findsOneWidget);
      expect(
          find.text(passed ? 'Этап пройден' : 'Пока не сдано'), findsOneWidget);
      await tap(find.text('К этапам'));
      expect(tester.widget<ListTile>(fourth).enabled, passed);

      await tester.pumpWidget(const SizedBox.shrink());
      await original.flushLocal();
      original.close();
      await preferences.reload();

      final reopened = openBook();
      final report = reopened.book.stageReports['PR-08/3']!;
      expect(report.passed, passed);
      expect(report.answers, picks);
      expect(report.correct, List.filled(30, true));
      expect(report.responseMs, times);
      final answers = reopened.book.attempts;
      expect(answers.map((a) => a.responseMs), times);
      expect(
          answers.every((a) =>
              a.isCorrect &&
              a.errorTag == id &&
              a.competencyId == 'not.read_treble_a4_g5'),
          isTrue);
      expect(answers.map((a) => a.sessionId).toSet(), hasLength(1));
      expect(reopened.book.passedStages, {
        id: [1, 2, if (passed) 3]
      });
      await openStages(reopened);
      expect(tester.widget<ListTile>(fourth).enabled, passed);
      await tap(find.byKey(const Key('stage-result-PR-08/3')));
      expect(
          find.textContaining('Медиана ответа · $median мс'), findsOneWidget);
      expect(find.text(picks.first), findsWidgets);
      expect(find.text('${times.first} мс'), findsOneWidget);
    });
  }
}
