import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/core/theme/app_theme.dart';
import 'package:solfege_app/features/coach/coach_layer.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_catalog.dart';
import 'package:solfege_app/features/practice/audio/audio_sequence.dart';
import 'package:solfege_app/features/practice/audio/practice_audio_player.dart';
import 'package:solfege_app/features/practice/screens/daily_mix_screen.dart';
import 'package:solfege_app/features/practice/progress/clock.dart';
import 'package:solfege_app/features/practice/progress/progress_store.dart';
import 'package:solfege_app/features/theory/screens/theory_home_screen.dart';

class _SilentPlayer implements PracticeAudioPlayer {
  @override
  Future<void> play(AudioSequence sequence) async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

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
    final store = MemoryProgressStore(
        clock: FixedClock(DateTime.utc(2026, 1, 1)),
        rules: catalog.config.masteryRules);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: TheoryHomeScreen(catalog: catalog, progress: store)));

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
      await tap(singable ? 'можно спеть' : 'нельзя спеть');
      expect(target('lesson-next'), findsOneWidget);
      await tap('Дальше');
    }
    for (final option in ['фортепиано', 'голос', 'флейта']) {
      await tap(option);
    }
    await tap('Проверить');
    await tap('Дальше');
    expect(find.text('Верно 11 из 11'), findsOneWidget);
    expect(store.book.attempts, isEmpty);
    await tap('Тренировать');
    expect(store.book.attempts, hasLength(11));
    expect(store.book.attempts.every((attempt) => attempt.isCorrect), isTrue);
  });

  testWidgets(
      'A linked lesson opens its practice and returns to the saved summary',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = MemoryProgressStore(
        clock: const SystemClock(), rules: catalog.config.masteryRules);
    final first = catalog.findLesson('L00-01')!;
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.wave,
        home: TheoryHomeScreen(
            catalog: catalog,
            progress: store,
            player: _SilentPlayer(),
            isMastered: (id) => id == first.primaryCompetency)));
    for (final label in [
      'Выше и ниже',
      'Дальше',
      'выше',
      'Дальше',
      'так же',
      'Дальше',
      'Тренировать'
    ]) {
      final target = find.text(label);
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }
    expect(find.byType(DailyMixScreen), findsOneWidget);
    expect(store.book.attempts.map((a) => a.isCorrect), [true, true]);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Верно 2 из 2'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(TheoryHomeScreen), findsOneWidget);
  });
}
