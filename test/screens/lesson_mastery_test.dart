import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solfege_app/core/theme/app_theme.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/practice/audio/audio_sequence.dart';
import 'package:solfege_app/features/practice/progress/attempt.dart';
import 'package:solfege_app/features/practice/progress/clock.dart';
import 'package:solfege_app/features/practice/progress/progress_store.dart';
import 'package:solfege_app/features/theory/level0/level0_player.dart';
import 'package:solfege_app/features/theory/screens/theory_home_screen.dart';

import '../support/recording_player.dart';

void main() {
  testWidgets(
      'a new student can earn the first unlock only after a delayed sound test',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final catalog =
        (await tester.runAsync(const CurriculumAssetSource().load))!;
    final clock = FixedClock(DateTime.utc(2026, 1, 1));
    final player = RecordingPlayer();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    late SharedPreferencesProgressStore book;
    const skill = 'snd.tone_vs_noise';
    const delay = Duration(hours: 20);
    final check = find.byKey(const Key('lesson-review-L00-01'));
    final train = find.byKey(const Key('lesson-train-L00-01'));
    Future<void> start() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await prefs.reload();
      book = SharedPreferencesProgressStore(
          preferences: prefs, clock: clock, rules: catalog.config.masteryRules);
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.wave,
          home: TheoryHomeScreen(
              catalog: catalog,
              clock: clock,
              player: player,
              progress: book,
              isMastered: (id) =>
                  book.snapshot(id).status == CompetencyStatus.mastered)));
      await tester.pumpAndSettle();
    }

    Future<void> tap(Finder what) async {
      await tester.ensureVisible(what);
      await tester.tap(what);
      await tester.pumpAndSettle();
    }

    Future<void> answerSounds({bool constant = false}) async {
      final steps =
          tester.widget<Level0Player>(find.byType(Level0Player)).plan.steps;
      for (final step in steps) {
        if (!step.isExplanation) {
          if (step.sounds.isEmpty) {
            await tap(find.text('Слушать'));
            final sound =
                player.played.last.events.whereType<SoundEvent>().single;
            final tone = [SoundKind.piano, SoundKind.voice, SoundKind.flute]
                .contains(sound.kind);
            await tap(
                find.text(constant || tone ? 'можно спеть' : 'нельзя спеть'));
          } else {
            for (var i = 0; i < step.sounds.length; i++) {
              await tap(find.text('Слушать').first);
              final sound =
                  player.played.last.events.whereType<SoundEvent>().single;
              if ([SoundKind.piano, SoundKind.voice, SoundKind.flute]
                  .contains(sound.kind)) {
                await tap(find.byType(CheckboxListTile).at(i));
              }
            }
            await tap(find.text('Проверить'));
          }
        }
        await tap(find.text('Дальше'));
      }
      await tap(find.text('К карте уроков'));
    }

    await start();
    await tap(find.text(catalog.findLesson('L00-01')!.title));
    await answerSounds();
    expect(book.book.attempts, hasLength(11));
    expect(train, findsOneWidget);
    await tap(train);
    await answerSounds();
    expect(book.snapshot(skill).status, CompetencyStatus.provisionallyPassed);
    clock.advance(delay - const Duration(seconds: 1));
    await start();
    expect(tester.widget<TextButton>(check).onPressed, isNull);
    clock.advance(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tap(check);
    await answerSounds(constant: true);
    expect(book.snapshot(skill).status, CompetencyStatus.needsReview);
    expect(book.book.attempts.where((a) => a.coldReview), hasLength(6));
    await start();
    expect(check, findsNothing);
    await tap(train);
    await answerSounds();
    expect(tester.widget<TextButton>(check).onPressed, isNull);
    clock.advance(delay);
    await start();
    await tap(check);
    await answerSounds();
    await start();
    expect(book.snapshot(skill).status, CompetencyStatus.mastered);
    expect(book.book.competencies.keys, [skill]);
    expect(book.book.passedStages, isEmpty);
    await tap(find.text('Выше и ниже'));
    expect(find.byType(Level0Player), findsOneWidget);
  });
}
