import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/core/theme/app_theme.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/practice/audio/audio_sequence.dart';
import 'package:solfege_app/features/practice/progress/clock.dart';
import 'package:solfege_app/features/theory/level0/level0_plan.dart';
import 'package:solfege_app/features/theory/level0/level0_player.dart';

import '../support/recording_player.dart';

class _TestClock implements Clock {
  @override
  DateTime now() => TestWidgetsFlutterBinding.instance.clock.now();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Level0Plan plan;
  setUpAll(() async {
    final catalog = await const CurriculumAssetSource().load();
    plan = Level0Plan.fromLesson(catalog.findLesson('L00-06')!);
  });

  Future<RecordingPlayer> openLesson(WidgetTester tester,
      {ValueChanged<Level0Result>? onFinished}) async {
    final player = RecordingPlayer();
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.wave,
        home: Level0Player(
          plan: plan,
          pulseClock: _TestClock(),
          player: player,
          onFinished: onFinished ?? (_) {},
        )));
    await tester.tap(find.text('Дальше'));
    await tester.pumpAndSettle();
    return player;
  }

  Future<void> start(WidgetTester tester, {bool calibrate = false}) async {
    final button =
        find.text(calibrate ? 'Начать калибровку' : 'Запустить метроном');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
  }

  Future<void> perform(
    WidgetTester tester,
    int bpm,
    int beats, {
    int delay = 50,
    bool rapid = false,
    bool silent = false,
  }) async {
    final pad = find.byKey(const ValueKey('pulse-pad'));
    expect(find.text('Отсчёт · 4'), findsOneWidget);
    expect(find.text('Нажатия · 0 из $beats'), findsOneWidget);
    await tester.ensureVisible(pad);
    int target(int i) => ((4 + i) * 60000 / bpm).round();
    await tester.tap(pad);
    var elapsed = 0;
    for (var i = 0; i < beats; i++) {
      final time = (rapid ? target(0) + i * 40 : target(i)) + delay;
      await tester.pump(Duration(milliseconds: time - elapsed));
      if (silent) expect(find.text('Продолжай в тишине'), findsOneWidget);
      await tester.tap(pad);
      await tester.pump();
      expect(find.text('Нажатия · ${i + 1} из $beats'), findsOneWidget);
      elapsed = time;
    }
    await tester.pump(Duration(milliseconds: target(beats) - elapsed));
    await tester.pumpAndSettle();
  }

  testWidgets('Pulse requires the metronome before grading any taps',
      (tester) async {
    final player = await openLesson(tester);
    expect(find.byKey(const ValueKey('pulse-pad')), findsNothing);
    expect(find.text('Дальше'), findsNothing);
    await start(tester, calibrate: true);
    final label = tester.renderObject<RenderParagraph>(find.text('В такт'));
    final pad = tester.widget<Container>(find.descendant(
      of: find.byKey(const ValueKey('pulse-pad')),
      matching: find.byType(Container),
    ));
    final bg = (pad.decoration as BoxDecoration).color!.computeLuminance();
    final fg = label.text.style!.color!.computeLuminance();
    final ratio = bg > fg ? (bg + .05) / (fg + .05) : (fg + .05) / (bg + .05);
    expect(ratio, greaterThanOrEqualTo(4.5));
    expect(player.played.single.events.whereType<SoundEvent>(), hasLength(12));
    await tester.pumpWidget(const SizedBox());
    expect(player.stops, greaterThan(0));
  });

  testWidgets(
      'Starts a fresh series at 70, 84 and 100 and completes the silent transfer',
      (tester) async {
    final results = <Level0Result>[];
    final player = await openLesson(tester, onFinished: results.add);
    await start(tester, calibrate: true);
    await perform(tester, 70, 8);
    expect(find.text('Дальше'), findsNothing);
    for (var i = 0; i < 11; i++) {
      final silent = i == 10;
      final bpm = silent ? 84 : [70, 84, 100][i % 3];
      expect(find.text('$bpm BPM'), findsOneWidget);
      await start(tester);
      final clicks = player.played.last.events.whereType<SoundEvent>();
      expect(clicks, hasLength(silent ? 4 : 8));
      await perform(tester, bpm, silent ? 12 : 4, silent: silent);
      expect(find.textContaining('Среднее отклонение — 0 мс'), findsOneWidget);
      await tester.tap(find.text('Дальше'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Верно 11 из 11'), findsOneWidget);
    expect(results.single.correct, 11);
    expect(results.single.total, 11);
  });

  testWidgets('Four 40 ms taps and 180 ms late taps do not pass',
      (tester) async {
    await openLesson(tester);
    await start(tester, calibrate: true);
    await perform(tester, 70, 8);
    await start(tester);
    await perform(tester, 70, 4, rapid: true);
    expect(find.textContaining('Старайся попадать'), findsOneWidget);
    expect(find.textContaining('45 мс'), findsNothing);
    await tester.tap(find.text('Дальше'));
    await tester.pumpAndSettle();
    await start(tester);
    await perform(tester, 84, 4, delay: 230);
    expect(find.textContaining('Среднее отклонение — 180 мс'), findsOneWidget);
    expect(find.textContaining('Ты в пульсе'), findsNothing);
  });

  testWidgets(
      'Playback errors, unstable calibration and a listening alternative are ungraded',
      (tester) async {
    final results = <Level0Result>[];
    final player = await openLesson(tester, onFinished: results.add);
    player.fail = true;
    await start(tester, calibrate: true);
    await tester.pumpAndSettle();
    expect(find.textContaining('Метроном не запустился'), findsOneWidget);
    player.fail = false;
    await start(tester, calibrate: true);
    await perform(tester, 70, 8, rapid: true);
    expect(find.text('Дальше'), findsNothing);
    await tester.tap(find.text('Задание на слух'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 11; i++) {
      for (final label in ['Слушать', 'В первом', 'Дальше']) {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }
    }
    expect(results.single.total, 0);
    expect(
        find.textContaining('Точность касаний не оценивалась'), findsOneWidget);
  });

  testWidgets('File preparation never counts towards the four-click lead-in',
      (tester) async {
    final player = await openLesson(tester);
    final ready = player.preparing = Completer<void>();
    await start(tester, calibrate: true);
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('Готовим звук…'), findsOneWidget);
    expect(find.byKey(const ValueKey('pulse-pad')), findsNothing);
    ready.complete();
    await tester.idle();
    await tester.pump();
    await perform(tester, 70, 8);
    expect(find.text('Запустить метроном'), findsOneWidget);
  });
}
