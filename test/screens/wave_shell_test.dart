import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solfege_app/app.dart';
import 'package:solfege_app/core/theme/app_theme.dart';
import 'package:solfege_app/core/widgets/wave_field.dart';
import 'package:solfege_app/features/ai/models/ai_chat_message.dart';
import 'package:solfege_app/features/ai/screens/ai_chat_screen.dart';
import 'package:solfege_app/features/ai/services/ai_chat_history.dart';
import 'package:solfege_app/features/app/main_shell_screen.dart';
import 'package:solfege_app/features/coach/coach_controller.dart';
import 'package:solfege_app/features/coach/coach_layer.dart';
import 'package:solfege_app/features/practice/progress/practice_progress_binding.dart';
import 'package:solfege_app/features/scales/services/tone_generator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../support/recording_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final family in ['Onest', 'Manrope']) {
      await (FontLoader(family)
            ..addFont(rootBundle.load('assets/fonts/$family.ttf')))
          .load();
    }
  });

  test('Wave takes loudness from the sound and resets on stop', () {
    addTearDown(WavePulse.stop);
    WavePulse.wav(ToneGenerator.wavFromMidi(60, durationMs: 480));
    expect(WavePulse.energy, greaterThan(0));
    WavePulse.wav(ToneGenerator.wavFromMidi(60, volume: 0, durationMs: 480));
    expect(WavePulse.energy, 0);
    WavePulse.hit(success: true);
    expect(WavePulse.success, isTrue);
    WavePulse.stop();
    expect(WavePulse.success, isFalse);
    expect(WavePulse.energy, 0);
  });

  testWidgets('Only a visible wave with motion enabled runs the ticker',
      (tester) async {
    Future<void> render(bool visible, bool reduce) async {
      await tester.pumpWidget(WaveMotion(
          child: MediaQuery(
        data: MediaQueryData(disableAnimations: reduce),
        child: TickerMode(enabled: visible, child: const WaveField()),
      )));
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.binding.transientCallbackCount, visible && !reduce ? 1 : 0);
    }

    await render(true, false);
    WavePulse.stop();
    await tester.tap(find.byType(WaveField));
    expect(WavePulse.energy, greaterThan(0));
    WavePulse.stop();
    await render(false, false);
    await render(true, true);
    await tester.tapAt(tester.getCenter(find.byType(WaveField)));
    expect(WavePulse.energy, 0);
    await render(true, false);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'First tour reaches practice. Five tabs preserve the chat draft and profile fields',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final sdk = await Supabase.initialize(
      url: 'https://test.example.org',
      publishableKey: 'test',
      authOptions: FlutterAuthClientOptions(
          autoRefreshToken: false,
          detectSessionInUri: false,
          localStorage:
              SharedPreferencesLocalStorage(persistSessionKey: 'test-shell')),
    );
    addTearDown(sdk.dispose);
    final binding = await tester.runAsync(
        () => loadPracticeProgress(userId: 'student', isCurrent: () => true));
    expect(binding, isNotNull);
    final owner = ValueNotifier<String?>('student');
    final prefs = MemoryCoachPersistence();
    final coach = CoachController(persistence: prefs);
    final navigator = GlobalKey<NavigatorState>();
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(CoachScope(
        controller: coach,
        child: MaterialApp(
          theme: AppTheme.wave,
          navigatorKey: navigator,
          builder: (context, child) => AppViewport(
              child: CoachOverlay(navigatorKey: navigator, child: child!)),
          home: MainShellScreen(
              userId: 'student',
              lessonPlayer: RecordingPlayer(),
              sessionUserId: owner,
              progressLoader: (_, __) async => binding!),
        )));

    Future<void> settle() async {
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await settle();
    Future<void> tap(Finder target) async {
      expect(target.hitTestable(), findsOneWidget);
      await tester.tap(target);
      await settle();
    }

    Finder tab(int i) => find.byType(NavigationDestination).at(i);
    expect(find.byType(NavigationDestination), findsNWidgets(5));
    await tap(find.text('Поехали'));
    final labels = ['Гаммы', 'Теория', 'Практика', 'ИИ', 'Профиль']
        .map((l) => find.descendant(
            of: find.byType(NavigationBar), matching: find.text(l)))
        .toList();
    final heights = labels.map((label) => tester.getTopLeft(label).dy).toSet();
    expect(heights, hasLength(1));
    await tap(labels[1]);
    await tap(find.text('Музыкальный тон и шум'));
    await tap(find.text('Дальше'));
    await tap(find.text('Слушать'));
    await tap(find.text('можно спеть'));
    await tap(find.text('Дальше'));
    await tap(find.text('К практике'));
    expect(coach.index, 7);
    await tap(find.text('Понятно'));
    expect(prefs.done, isTrue);
    expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        2);
    await tester.pump(const Duration(seconds: 5));
    await settle();
    await tap(tab(3));
    final input = find.byKey(const Key('ai_chat_input'));
    await tester.enterText(input, 'Что такое аккорд?');
    await tap(tab(4));
    await tap(find.byTooltip('Редактировать профиль'));
    expect(find.text('Сохранить').hitTestable(), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Анна');
    await tap(tab(0));
    await tap(tab(3));
    expect(find.text('Что такое аккорд?'), findsOneWidget);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await settle();
    await tap(tab(4));
    expect(find.text('Анна'), findsOneWidget);
    await tester.ensureVisible(find.text('Музыкальная разминка'));
    await settle();
    await tap(find.text('Музыкальная разминка'));
    expect(find.text('Сыграть'), findsWidgets);
    await tester.binding.setSurfaceSize(const Size(980, 710));
    await settle();
    expect(tester.getSize(find.byType(CoachOverlay)).width, 640);
    expect(find.text('Анна'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    coach.dispose();
    owner.dispose();
  });

  testWidgets('Local interval controls leave the saved message unchanged',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const reply = 'В большой терции на полтона больше, чем в малой терции.';
    final history = MemoryAiChatHistory(
        seed: const [AiChatMessage(role: AiChatRole.model, text: reply)]);
    var opened = false;
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.wave,
        home: AiChatScreen(history: history, onPractice: () => opened = true)));
    await tester.pumpAndSettle();
    expect(find.text(reply), findsOneWidget);
    expect(find.text('Большая терция'), findsOneWidget);
    expect(find.text('Малая терция'), findsOneWidget);
    final next = find.text('Попробовать на слух');
    await tester.ensureVisible(next);
    await tester.tap(next);
    expect(opened, isTrue);
    expect((await history.load()).single.text, reply);
  });
}
