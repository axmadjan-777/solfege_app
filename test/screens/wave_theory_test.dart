import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solfege_app/features/practice/progress/account_progress_store.dart';
import 'package:solfege_app/features/practice/progress/attempt.dart';
import 'package:solfege_app/core/theme/app_theme.dart';
import 'package:solfege_app/features/coach/coach_layer.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_catalog.dart';
import 'package:solfege_app/features/practice/audio/audio_sequence.dart';
import 'package:solfege_app/features/practice/screens/daily_mix_screen.dart';
import 'package:solfege_app/features/practice/progress/clock.dart';
import 'package:solfege_app/features/practice/progress/progress_store.dart';
import 'package:solfege_app/features/theory/screens/theory_home_screen.dart';

import '../support/recording_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CurriculumCatalog catalog;
  setUpAll(() async {
    catalog = await const CurriculumAssetSource().load();
  });

  testWidgets('Theory keeps coach targets and saves L00-01 on a narrow phone',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    AccountProgressStore open() => AccountProgressStore(
        preferences: prefs,
        userId: 'learner',
        currentUserId: () => 'learner',
        clock: FixedClock(DateTime.utc(2026, 1, 1)),
        rules: catalog.config.masteryRules);
    final store = open();
    final player = RecordingPlayer();
    addTearDown(store.dispose);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: TheoryHomeScreen(
            catalog: catalog, progress: store, player: player)));

    Finder target(String id) =>
        find.byWidgetPredicate((w) => w is CoachTarget && w.id == id);
    Future<void> tap(String text) async {
      final label = find.text(text);
      await tester.ensureVisible(label);
      await tester.tap(label);
      await tester.pumpAndSettle();
    }

    expect(target('lesson-first'), findsOneWidget);
    await tap('Музыкальный тон и шум');
    expect(find.text('Нота'), findsOneWidget);
    expect(find.text('Шорох'), findsOneWidget);
    expect(target('lesson-next'), findsOneWidget);
    await tap('Дальше');
    // Six guided examples followed by four questions in a different order.
    for (final singable in [
      true,
      false,
      false,
      true,
      true,
      false,
      true,
      false,
      true,
      false,
    ]) {
      expect(target('lesson-answer'), findsOneWidget);
      expect(target('lesson-next'), findsNothing);
      await tap('Слушать');
      await tap(singable ? 'можно спеть' : 'нельзя спеть');
      expect(target('lesson-next'), findsOneWidget);
      await tap('Дальше');
    }
    final heard = <SoundKind>{};
    for (int i = 0; i < 6; i++) {
      final play = find.byKey(ValueKey('play-sample-$i'));
      await tester.ensureVisible(play);
      await tester.tap(play);
      await tester.pumpAndSettle();
      final kind = (player.played.last.events.single as SoundEvent).kind;
      heard.add(kind);
      expect(find.textContaining('фортепиано'), findsNothing);
      if ({SoundKind.piano, SoundKind.voice, SoundKind.flute}.contains(kind)) {
        await tap('Звук ${i + 1}');
      }
    }
    expect(heard, hasLength(6));
    expect(player.played, hasLength(16));
    await tap('Проверить');
    await tap('Дальше');
    expect(find.text('Верно 11 из 11'), findsOneWidget);
    expect(store.book.attempts, hasLength(11));
    expect(store.book.attempts.every((attempt) => attempt.isCorrect), isTrue);
    expect(find.text('Тренировать'), findsNothing);
    expect(find.textContaining('отложенн'), findsOneWidget);
    await tap('К карте уроков');
    expect(find.byType(TheoryHomeScreen), findsOneWidget);
    await store.flushLocal();
    store.close();
    await prefs.reload();
    final reopened = open();
    addTearDown(reopened.dispose);
    expect(reopened.book.attempts, hasLength(11));
    expect(reopened.snapshot('snd.tone_vs_noise').status,
        CompetencyStatus.practicing);
  });

  for (final unlocked in [false, true]) {
    testWidgets('Linked mix available: $unlocked. Only new runs add answers',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = MemoryProgressStore(
          clock: const SystemClock(), rules: catalog.config.masteryRules);
      final first = catalog.lesson('L00-01').primaryCompetency;
      final pulse = catalog.lesson('L00-06').primaryCompetency;
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.wave,
          home: TheoryHomeScreen(
              catalog: catalog,
              progress: store,
              player: RecordingPlayer(),
              isMastered: (id) => id == first || (unlocked && id == pulse))));

      Future<void> tap(String label, {bool twice = false}) async {
        final target = find.text(label);
        await tester.ensureVisible(target);
        final position = tester.getCenter(target);
        await tester.tap(target);
        // A second touch lands at the same position, even during navigation.
        if (twice) await tester.tapAt(position);
        await tester.pumpAndSettle();
      }

      for (final run in [1, 2]) {
        for (final label in [
          'Выше и ниже',
          'Дальше',
          'Слушать',
          'выше',
          'Дальше',
          'Слушать',
          'так же'
        ]) {
          await tap(label);
        }
        await tap('Дальше', twice: true);
        expect(find.text('Верно 2 из 2'), findsOneWidget);
        expect(store.book.attempts, hasLength(2 * run));
        expect(store.book.attempts.every((a) => a.isCorrect), isTrue);
        expect(store.snapshot('snd.pitch_direction').status,
            CompetencyStatus.practicing);
        if (unlocked) {
          expect(find.text('Ежедневный микс'), findsOneWidget);
          await tap('Тренировать', twice: true);
          expect(find.byType(DailyMixScreen), findsOneWidget);
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(find.text('Верно 2 из 2'), findsOneWidget);
        } else {
          expect(find.text('Тренировать'), findsNothing);
          expect(find.textContaining('Пульс'), findsOneWidget);
        }
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(TheoryHomeScreen), findsOneWidget);
        expect(store.book.attempts, hasLength(2 * run));
      }
    });
  }
}
