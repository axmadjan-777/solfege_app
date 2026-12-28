import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/core/theme/app_theme.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_catalog.dart';
import 'package:solfege_app/features/practice/audio/audio_sequence.dart';
import 'package:solfege_app/features/practice/audio/practice_audio_player.dart';
import 'package:solfege_app/features/practice/progress/clock.dart';
import 'package:solfege_app/features/practice/progress/progress_store.dart';
import 'package:solfege_app/features/practice/screens/practice_map_screen.dart';
import 'package:solfege_app/features/practice/screens/practice_round_screen.dart';
import 'package:solfege_app/features/practice/screens/stage_list_screen.dart';
import 'package:solfege_app/features/practice/screens/stage_run_screen.dart';
import 'package:solfege_app/features/practice/widgets/practice_controls.dart';
import 'package:solfege_app/features/practice/trainers/stage_catalog.dart';

class _SilentPlayer implements PracticeAudioPlayer {
  @override
  Future<void> play(AudioSequence sequence,
      {void Function()? onStarted}) async {
    onStarted?.call();
  }

  @override
  Future<void> dispose() async {}
  @override
  Future<void> stop() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CurriculumCatalog catalog;
  setUpAll(() async {
    catalog = await const CurriculumAssetSource().load();
  });

  testWidgets('Saved status does not cover the interval heading at 320px',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final clock = FixedClock(DateTime.utc(2026, 1, 1));
    final store =
        MemoryProgressStore(clock: clock, rules: catalog.config.masteryRules);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: PracticeRoundScreen(
          setId: 'PR-03',
          player: _SilentPlayer(),
          clock: clock,
          progress: store,
          catalog: catalog),
    ));
    await tester.tap(find.text('м3'));
    await tester.pump();
    await tester.tap(find.text('Следующее'));
    await tester.pump();
    final title = tester.getRect(find.text('Интервал'));
    final status = tester.getRect(find.text('В практике'));
    expect(title.overlaps(status), isFalse);
    for (final size in [const Size(390, 844), const Size(640, 760)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpAndSettle();
      expect(
          tester
              .getRect(find.text('Интервал'))
              .overlaps(tester.getRect(find.text('В практике'))),
          isFalse);
    }
  });

  for (final (id, firstLesson) in [
    ('PR-08', 'Ноты C4–G4'),
    ('PR-09', 'Пульс'),
  ]) {
    testWidgets('$id shows its prerequisite without an empty diagnostic',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = MemoryProgressStore(
          clock: const SystemClock(), rules: catalog.config.masteryRules);
      final card = find.byKey(Key('practice-$id'));
      final tile = find.descendant(of: card, matching: find.byType(ListTile));
      for (final unlocked in [false, true]) {
        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.wave,
          home: PracticeMapScreen(
              key: UniqueKey(),
              catalog: catalog,
              progress: store,
              isMastered: (_) => unlocked,
              player: _SilentPlayer()),
        ));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(card, 280);
        await tester.pumpAndSettle();
        expect(find.descendant(of: card, matching: find.text('Диагностика')),
            findsNothing);
        expect(tester.widget<ListTile>(tile).enabled, unlocked);
        if (!unlocked) {
          expect(
              find.descendant(
                  of: card,
                  matching:
                      find.text('Закрыто · Сначала освойте «$firstLesson»')),
              findsOneWidget);
          expect(tester.widget<ListTile>(tile).onTap, isNull);
          expect(find.descendant(of: card, matching: find.byType(TextButton)),
              findsNothing);
        } else {
          await tester.tap(tile);
          await tester.pumpAndSettle();
          final stages =
              tester.widget<StageListScreen>(find.byType(StageListScreen));
          expect(stages.set.id, id);
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(find.byType(PracticeMapScreen), findsOneWidget);
        }
        expect(store.book.attempts, isEmpty);
        expect(store.book.competencies, isEmpty);
      }
    });
  }

  testWidgets('Stage and review counts follow the actual queue',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = MemoryProgressStore(
        clock: const SystemClock(), rules: catalog.config.masteryRules);
    Future<void> render() async {
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.wave,
          home: PracticeMapScreen(
              key: UniqueKey(),
              catalog: catalog,
              progress: store,
              player: _SilentPlayer())));
      await tester.pumpAndSettle();
    }

    await render();
    expect(find.text('Открыто 1 · Закрыто 2 · Скоро 5'), findsOneWidget);
    expect(find.text('Повторение · Очередь пуста'), findsOneWidget);
    for (final correct in [false, true]) {
      store.recordSession(SessionDraft(
          competencyId: 'int.thirds',
          sessionId: 'session-$correct',
          correct: [correct],
          errorTag: 'PR-03',
          policy: catalog.config.policy('RP-knowledge'),
          tonality: 'C'));
      await render();
      expect(
          find.text(correct
              ? 'Повторение · Очередь пуста'
              : 'Повторение · Заданий: 1'),
          findsOneWidget);
    }
    await tester.tap(find.text('Начать'));
    await tester.pumpAndSettle();
    expect(find.text('Закрыто · Сначала пройдите этап 1'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Начать'), findsOneWidget);
  });

  testWidgets(
      'Stage controls accept ear, keyboard, staff and rhythm input at 320px',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final player = _SilentPlayer();
    final clock = FixedClock(DateTime.utc(2026, 12, 1));
    Future<void> start(String id, int stage) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.wave,
        home: StageRunScreen(
          key: ValueKey(id),
          set: catalog.practiceSet(id),
          stage: stage,
          player: player,
          catalog: catalog,
          clock: clock,
          seed: 1,
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    Future<void> pick(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await start('PR-03', 2);
    expect(find.byType(PracticePiano), findsNothing);
    final interval =
        buildStageSession(set: catalog.practiceSet('PR-03'), stage: 2, seed: 1)
            .tasks
            .first;
    await pick(find.text(interval.answer));
    expect(find.text('Верно'), findsOneWidget);
    expect(find.byType(PracticePiano), findsOneWidget);
    await start('PR-07', 1);
    for (final pitch in [60, 64, 67]) {
      await pick(find.byKey(Key('practice-key-$pitch')));
    }
    expect(find.text('Верно'), findsOneWidget);
    await start('PR-08', 1);
    expect(find.byType(ReadingStaff), findsOneWidget);
    await pick(find.text('до'));
    expect(find.byType(ReadingStaff), findsNothing);
    await start('PR-09', 1);
    final pulse =
        buildStageSession(set: catalog.practiceSet('PR-09'), stage: 1, seed: 1)
            .tasks
            .first
            .pulse!;
    clock.advance(Duration(milliseconds: pulse.beatMs(0)));
    await pick(find.byKey(const Key('stage-pulse')));
    expect(tester.widget<PulsePad>(find.byType(PulsePad)).taps, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
