import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/core/theme/app_theme.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_catalog.dart';
import 'package:solfege_app/features/practice/audio/audio_sequence.dart';
import 'package:solfege_app/features/practice/progress/clock.dart';
import 'package:solfege_app/features/practice/progress/progress_store.dart';
import 'package:solfege_app/features/practice/screens/practice_map_screen.dart';
import 'package:solfege_app/features/practice/screens/stage_run_screen.dart';
import 'package:solfege_app/features/practice/trainers/stage_catalog.dart';
import 'package:solfege_app/features/practice/widgets/practice_controls.dart';

import '../support/recording_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CurriculumCatalog catalog;
  late MemoryProgressStore book;
  late FixedClock clock;
  late RecordingPlayer player;
  setUpAll(() async {
    catalog = await const CurriculumAssetSource().load();
  });
  setUp(() {
    clock = FixedClock(DateTime.utc(2026, 12, 1));
    player = RecordingPlayer();
    book =
        MemoryProgressStore(clock: clock, rules: catalog.config.masteryRules);
  });

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> open(WidgetTester t, String id, int stage) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(
        theme: AppTheme.wave,
        home: StageRunScreen(
            set: catalog.practiceSet(id),
            stage: stage,
            player: player,
            catalog: catalog,
            clock: clock,
            progress: book,
            seed: 1)));
    await t.pumpAndSettle();
  }

  testWidgets(
      'Stage replay budget comes from the catalog, resets and is recorded',
      (t) async {
    await open(t, 'PR-03', 2);
    for (final n in [2, 1]) {
      await tap(t, find.text('Ещё раз ($n)'));
    }
    expect(player.played, hasLength(3));
    expect(find.text('Повторы кончились'), findsOneWidget);
    await tap(t, find.text('м3'));
    expect(book.book.attempts.single.replays, 2);
    final next = find.text('Дальше');
    await t.ensureVisible(next);
    await t.pump();
    await t.tap(next);
    await t.tap(next);
    await t.pumpAndSettle();
    expect(find.text('Ещё раз (2)'), findsOneWidget);
    expect(find.textContaining('2 / '), findsOneWidget);
  });

  testWidgets('A failed playback can be restarted without recording an answer',
      (t) async {
    player.fail = true;
    await open(t, 'PR-03', 2);
    expect(book.book.attempts, isEmpty);
    player.fail = false;
    await tap(t, find.text('Запустить звук'));
    expect(find.text('Ещё раз (2)'), findsOneWidget);
    expect(book.book.attempts, isEmpty);
  });

  for (final (id, stage) in [('PR-04', 2), ('PR-05', 1)]) {
    testWidgets('$id/$stage shows the specified keyboard', (t) async {
      await open(t, id, stage);
      expect(find.byType(PracticePiano), findsOneWidget);
      if (id == 'PR-05') {
        await tap(t, find.text('тон'));
        expect(t.widget<PracticePiano>(find.byType(PracticePiano)).selected,
            [60, 62]);
      }
    });
  }

  testWidgets(
      'Pulse waits for sound and one full bar, then judges the four real taps',
      (t) async {
    player.preparing = Completer<void>();
    await open(t, 'PR-09', 1);
    clock.advance(const Duration(seconds: 3));
    player.preparing!.complete();
    await t.pumpAndSettle();
    final pad = find.byKey(const Key('stage-pulse'));
    await tap(t, pad);
    expect(t.widget<PulsePad>(find.byType(PulsePad)).taps, 0);
    final events = player.played.single.events;
    expect(events.whereType<SoundEvent>(), hasLength(8));
    var elapsed = 0;
    var n = 0;
    for (final event in events) {
      if (event is SoundEvent && n++ >= 4) {
        clock.advance(Duration(milliseconds: elapsed));
        elapsed = 0;
        await tap(t, pad);
      }
      elapsed += event.durationMs;
    }
    expect(book.book.attempts.single.isCorrect, isTrue);
    expect(find.textContaining('0 мс'), findsOneWidget);
  });

  testWidgets(
      'PR-09/1 from map, fast taps fail, a full on-time session unlocks meter',
      (t) async {
    await t.binding.setSurfaceSize(const Size(390, 1600));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final set = catalog.practiceSet('PR-09');
    await t.pumpWidget(MaterialApp(
        theme: AppTheme.wave,
        home: PracticeMapScreen(
            catalog: catalog,
            isMastered: (_) => true,
            clock: clock,
            player: player,
            progress: book)));
    await tap(t, find.text(set.title));
    final second = find.byKey(const Key('stage-PR-09-2'));
    for (final fast in [true, false]) {
      expect(t.widget<ListTile>(second).enabled, isFalse);
      await tap(t, find.byKey(const Key('stage-PR-09-1')));
      final seed = t.widget<StageRunScreen>(find.byType(StageRunScreen)).seed;
      final tasks = buildStageSession(set: set, stage: 1, seed: seed).tasks;
      for (final (i, task) in tasks.indexed) {
        final events = player.played.last.events;
        expect(events.whereType<SoundEvent>(),
            hasLength(i < tasks.length ~/ 2 ? 8 : 4));
        final bpm = (60000 / task.gapMs).round();
        var last = 0;
        for (var j = 0; j < 4; j++) {
          final at = ((j + 4) * 60000 / bpm).round();
          clock.advance(Duration(milliseconds: fast && j > 0 ? 30 : at - last));
          await tap(t, find.byKey(const Key('stage-pulse')));
          last = at;
        }
        expect(book.book.attempts.last.isCorrect, !fast);
        await tap(t, find.text(i == tasks.length - 1 ? 'Итог' : 'Дальше'));
      }
      expect(
          find.text(fast ? 'Пока не сдано' : 'Этап пройден'), findsOneWidget);
      await tap(t, find.text('К этапам'));
    }
    expect(t.widget<ListTile>(second).enabled, isTrue);
    expect(book.book.passedStages, {
      'PR-09': [1]
    });
    expect(book.book.attempts, hasLength(16));
  });

  testWidgets(
      'Speed round has seven tappable answers at 320 px without scrolling',
      (t) async {
    await open(t, 'PR-08', 3);
    await t.binding.setSurfaceSize(const Size(320, 568));
    await t.pumpAndSettle();
    for (final name in ['до', 'ре', 'ми', 'фа', 'соль', 'ля', 'си']) {
      expect(find.text(name).hitTestable(), findsOneWidget, reason: name);
    }
  });

  testWidgets('Scale slots stay in place when a long step is selected',
      (t) async {
    await open(t, 'PR-05', 1);
    List<Rect> slots() => [
          for (int i = 0; i < 7; i++) t.getRect(find.byKey(ValueKey('slot-$i')))
        ];
    final first = slots();
    for (final move in ['тон', 'тон', 'полутон', 'тон']) {
      await t.tap(find.widgetWithText(FilledButton, move));
      await t.pumpAndSettle();
      expect(slots(), first);
    }
  });
}
