import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_catalog.dart';
import 'package:solfege_app/features/practice/progress/clock.dart';
import 'package:solfege_app/features/practice/progress/practice_attempt.dart';
import 'package:solfege_app/features/practice/progress/progress_store.dart';
import 'package:solfege_app/features/practice/screens/daily_mix_screen.dart';
import 'package:solfege_app/features/practice/screens/error_queue_screen.dart';
import 'package:solfege_app/features/practice/screens/practice_followup.dart';

import '../support/recording_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CurriculumCatalog catalog;
  late FixedClock clock;
  late MemoryProgressStore store;
  setUpAll(() async {
    catalog = await const CurriculumAssetSource().load();
  });
  setUp(() {
    clock = FixedClock(DateTime.utc(2026, 10, 5));
    store =
        MemoryProgressStore(clock: clock, rules: catalog.config.masteryRules);
  });

  void recordPastErrors() {
    recordLessonResult(
        store: store,
        catalog: catalog,
        lesson: catalog.findLesson('L06-03')!,
        correct: 0,
        total: 1);
    for (final id in ['PR-02', 'PR-13']) {
      recordPracticeAnswer(
          store: store, catalog: catalog, setId: id, correct: false);
    }
  }

  DailyMixScreen mix() => practiceSetScreen(
      setId: 'PR-15',
      player: RecordingPlayer(),
      catalog: catalog,
      progress: store,
      clock: clock) as DailyMixScreen;

  test('Archived errors stay in the book and out of the mix', () {
    recordPastErrors();
    final ids = mix().plan.items.map((item) => item.id);
    expect(ids.where({'PR-02', 'PR-13', 'L06-03'}.contains), isEmpty);
    expect(store.openErrorTags(), containsAll(['PR-02', 'PR-13', 'L06-03']));
  });

  test('Due dates cannot put old or service tasks back into the plan', () {
    const tags = [
      'PR-13',
      'PR-02',
      'L06-03',
      'PR-15',
      'PR-16',
      'unknown',
      'PR-03',
      'L00-01'
    ];
    for (final tag in tags) {
      store.scheduleNextDayReturn(tag);
    }
    clock.advance(const Duration(days: 1));
    final screen = mix();
    expect(screen.dueNow, {'PR-03', 'L00-01'});
    expect(screen.plan.items.map((i) => i.id), ['PR-03', 'L00-01']);
    expect(store.book.returns.map((r) => r.tag), tags);
  });

  testWidgets('Only released errors are offered for repair, also by track',
      (tester) async {
    recordPastErrors();
    final lesson = catalog.findLesson('L00-01')!;
    recordLessonResult(
        store: store, catalog: catalog, lesson: lesson, correct: 0, total: 1);
    for (final track in [null, catalog.findLesson('L06-03')!.skillTrack]) {
      await tester.pumpWidget(MaterialApp(
        home: ErrorQueueScreen(
            store: store,
            catalog: catalog,
            skillTrack: track,
            onColdReview: (_) {}),
      ));
      final included = track == null || track == lesson.skillTrack;
      expect(find.byType(ListTile), findsNWidgets(included ? 1 : 0));
      expect(find.text(lesson.title), included ? findsOneWidget : findsNothing);
      if (!included) {
        expect(find.textContaining('Очередь пуста'), findsOneWidget);
      }
    }
    expect(store.book.attempts, hasLength(4));
  });
}
