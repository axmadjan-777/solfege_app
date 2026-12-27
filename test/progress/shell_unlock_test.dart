import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solfege_app/core/theme/app_theme.dart';
import 'package:solfege_app/features/app/main_shell_screen.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/practice/progress/account_progress_store.dart';
import 'package:solfege_app/features/practice/progress/attempt.dart';
import 'package:solfege_app/features/practice/progress/clock.dart';
import 'package:solfege_app/features/practice/progress/practice_progress_binding.dart';
import 'package:solfege_app/features/practice/progress/progress_store.dart';
import 'package:solfege_app/features/practice/screens/daily_mix_screen.dart';
import 'package:solfege_app/features/theory/level0/level0_player.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets('Only the active account’s mastered skills unlock both maps',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final sdk = await Supabase.initialize(
      url: 'https://test.example.org',
      publishableKey: 'test',
      authOptions: FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage:
            SharedPreferencesLocalStorage(persistSessionKey: 'unlock'),
      ),
    );
    addTearDown(sdk.dispose);
    final catalog =
        (await tester.runAsync(const CurriculumAssetSource().load))!;
    final preferences = await SharedPreferences.getInstance();
    final clock = FixedClock(DateTime.utc(2026, 12, 1));
    final owner = ValueNotifier<String?>(null);
    addTearDown(owner.dispose);
    late AccountProgressStore store;
    final rules = catalog.config.masteryRules;
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Future<void> signIn(String id) async {
      owner.value = id;
      await tester.pumpWidget(const SizedBox.shrink());
      await preferences.reload();
      store = AccountProgressStore(
        preferences: preferences,
        userId: id,
        currentUserId: () => owner.value,
        clock: clock,
        rules: rules,
      );
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.wave,
        home: MainShellScreen(
          userId: id,
          sessionUserId: owner,
          progressLoader: (_, __) async => PracticeProgressBinding(
              catalog: catalog, progress: store, clock: clock),
        ),
      ));
      await tester.pumpAndSettle();
    }

    Future<void> tap(Finder target) async {
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> checkMaps({required bool open}) async {
      await tap(find.byType(NavigationDestination).at(1));
      if (open) {
        await tap(find.text('Выше и ниже'));
        expect(find.byType(Level0Player), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
      } else {
        expect(find.text('Закрыто · Сначала освойте «Музыкальный тон и шум»'),
            findsOneWidget);
      }
      await tap(find.byType(NavigationDestination).at(2));
      if (open) {
        await tap(find.text('Микс'));
        expect(find.byType(DailyMixScreen), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
      } else {
        expect(find.text('Микс'), findsNothing);
      }
    }

    Future<void> practice({required bool review}) async {
      for (final id in ['L00-01', 'L00-06']) {
        final lesson = catalog.findLesson(id)!;
        store.recordSession(SessionDraft(
          competencyId: lesson.primaryCompetency,
          sessionId: '$id-$review',
          correct: List.filled(
              review ? rules.delayedMinItems : rules.immediateWindow, true),
          policy: catalog.config.policy(lesson.coldReviewPolicyId),
          tonality: 'C',
          coldReview: review,
        ));
        expect(
            store.snapshot(lesson.primaryCompetency).status,
            review
                ? CompetencyStatus.mastered
                : CompetencyStatus.provisionallyPassed);
      }
      await store.flushLocal();
      await tester.pumpAndSettle();
    }

    await signIn('A');
    await checkMaps(open: false);
    await practice(review: false);
    await checkMaps(open: false);
    clock.advance(const Duration(days: 1));
    await practice(review: true);
    await checkMaps(open: true);
    await signIn('B');
    await checkMaps(open: false);
    await signIn('A');
    await checkMaps(open: true);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
