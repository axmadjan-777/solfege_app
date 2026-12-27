import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/core/theme/app_theme.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_catalog.dart';
import 'package:solfege_app/features/practice/audio/audio_sequence.dart';
import 'package:solfege_app/features/theory/level0/level0_plan.dart';
import 'package:solfege_app/features/theory/level0/level0_player.dart';
import 'package:solfege_app/features/theory/screens/theory_home_screen.dart';

import '../support/recording_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CurriculumCatalog catalog;
  setUpAll(() async {
    catalog = await const CurriculumAssetSource().load();
  });

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<RecordingPlayer> start(WidgetTester tester) async {
    final player = RecordingPlayer();
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.wave,
        home: TheoryHomeScreen(catalog: catalog, player: player)));
    await tap(tester, 'Музыкальный тон и шум');
    await tap(tester, 'Дальше');
    return player;
  }

  testWidgets('A sound must be heard before the source is revealed',
      (tester) async {
    final player = await start(tester);
    expect(find.textContaining('фортепиано'), findsNothing);
    await tap(tester, 'можно спеть');
    expect(find.text('Дальше'), findsNothing);
    await tap(tester, 'Слушать');
    expect(player.played, hasLength(1));
    await tap(tester, 'можно спеть');
    expect(find.textContaining('фортепиано'), findsOneWidget);
    expect(find.text('Дальше'), findsOneWidget);
  });

  testWidgets('Only completed plays spend the lesson replay budget',
      (tester) async {
    final player = await start(tester);
    player.fail = true;
    await tap(tester, 'Слушать');
    expect(find.textContaining('Не удалось'), findsOneWidget);
    expect(find.text('Дальше'), findsNothing);
    player.fail = false;
    await tap(tester, 'Повторить звук');
    final limit = catalog.lesson('L00-01').audio['replays_free'] as int;
    for (var n = limit; n > 0; n--) {
      await tap(tester, 'Ещё раз ($n)');
    }
    await tap(tester, 'Повторы закончились');
    expect(player.played, hasLength(limit + 2));
    expect(player.played.toSet(), hasLength(1));
    await tap(tester, 'можно спеть');
    await tap(tester, 'Дальше');
    expect(player.stops, greaterThan(0));
    expect(find.text('Слушать'), findsOneWidget);
    await tap(tester, 'Слушать');
    expect(
        (player.played.last.events.single as SoundEvent).kind, SoundKind.clap);
  });

  testWidgets('Back while playing stops sound, reopening resets the step',
      (tester) async {
    final player = await start(tester);
    player.active = Completer<void>();
    final stops = player.stops;
    await tap(tester, 'Слушать');
    expect(find.text('Звучит…'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(player.stops, greaterThan(stops));
    expect(player.active, isNull);
    await tap(tester, 'Музыкальный тон и шум');
    await tap(tester, 'Нота');
    await tap(tester, 'Шорох');
    expect(player.played.map((s) => (s.events.single as SoundEvent).kind),
        [SoundKind.piano, SoundKind.piano, SoundKind.shaker]);
    await tap(tester, 'Дальше');
    expect(find.text('Слушать'), findsOneWidget);
  });

  for (final id in [
    'L00-02',
    'L00-03',
    'L00-04',
    'L00-05',
    'L00-07',
    'L00-08'
  ]) {
    testWidgets('$id plays its own exercise through the lesson player',
        (tester) async {
      final player = RecordingPlayer();
      final plan = Level0Plan.fromLesson(catalog.lesson(id));
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.wave,
          home: Level0Player(
            plan: plan,
            player: player,
            onFinished: (_) {},
          )));
      await tap(tester, 'Дальше');
      final step = plan.steps[1];
      if (id == 'L00-08') {
        await tap(tester, step.options.last);
        expect((player.played.single.events.single as SoundEvent).midi,
            step.keyMidi.last);
      } else {
        await tap(tester, 'Слушать');
        expect(player.played.single, same(step.audio));
        expect(
            find.text('Ещё раз (${catalog.lesson(id).audio['replays_free']})'),
            findsOneWidget);
      }
    });
  }
}
