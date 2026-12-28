import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/core/theme/app_theme.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_catalog.dart';
import 'package:solfege_app/features/practice/screens/practice_map_screen.dart';
import 'package:solfege_app/features/practice/screens/stage_list_screen.dart';
import 'package:solfege_app/features/theory/screens/theory_home_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CurriculumCatalog catalog;
  setUpAll(() async {
    catalog = await const CurriculumAssetSource().load();
  });

  Future<void> showList(WidgetTester tester, Widget screen) async {
    await tester.binding.setSurfaceSize(const Size(390, 3500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: screen));
  }

  void checkGaps(WidgetTester tester) {
    final cards = find.byType(Card);
    final count = cards.evaluate().length;
    expect(count, greaterThan(1));
    for (var i = 1; i < count; i++) {
      final gap = tester.getTopLeft(cards.at(i)).dy -
          tester.getBottomLeft(cards.at(i - 1)).dy;
      expect(gap, 12);
    }
  }

  testWidgets('Practice follows unlock order and starts with ear intervals',
      (tester) async {
    await showList(tester, PracticeMapScreen(catalog: catalog));
    final cards = tester.widgetList<Card>(find.byType(Card));
    const order = [3, 16, 15, 9, 8, 5, 1, 4, 7, 6, 10, 2, 11, 12, 13, 14];
    expect(cards.map((card) => card.key), [
      for (final id in order)
        Key('practice-PR-${id.toString().padLeft(2, '0')}'),
    ]);
    checkGaps(tester);
    final tiles = tester.widgetList<ListTile>(find.byType(ListTile));
    expect(tiles.where((tile) => tile.enabled), hasLength(2));
    await tester.tap(find.text('Интервалы на слух'));
    await tester.pumpAndSettle();
    expect(find.byType(StageListScreen), findsOneWidget);
  });

  testWidgets('All five deferred sets stay disabled even after full mastery',
      (tester) async {
    await showList(
        tester, PracticeMapScreen(catalog: catalog, isMastered: (_) => true));
    final tiles = tester.widgetList<ListTile>(find.byType(ListTile));
    expect(tiles.where((tile) => tile.enabled), hasLength(11));
    for (final id in ['PR-02', 'PR-11', 'PR-12', 'PR-13', 'PR-14']) {
      final card = find.byKey(Key('practice-$id'));
      final tile = tester.widget<ListTile>(
          find.descendant(of: card, matching: find.byType(ListTile)));
      expect(tile.enabled, isFalse, reason: id);
      expect(tile.onTap, isNull);
      expect((tile.subtitle as Text).data, 'Скоро');
    }
    await tester.tap(find.text('Интервалы на слух'));
    await tester.pumpAndSettle();
    expect(find.text('В КУРСЕ: 3 · СКОРО: 5'), findsOneWidget);
    for (var i = 4; i <= 8; i++) {
      final tile = tester.widget<ListTile>(find.byKey(Key('stage-PR-03-$i')));
      expect(tile.onTap, isNull);
      expect((tile.subtitle as Text).data, startsWith('Скоро'));
    }
  });

  testWidgets('Theory shows exactly the approved 56 lesson cards',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 18000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light, home: TheoryHomeScreen(catalog: catalog)));
    final cards = tester.widgetList<Card>(find.byType(Card));
    expect(cards, hasLength(56));
    expect(
        cards.map((card) => card.key),
        unorderedEquals([
          for (final lesson in catalog.lessons.where((l) => l.mvpStatus.isMvp))
            Key('lesson-${lesson.id}')
        ]));
  });

  testWidgets('Theory keeps the first lessons in order with equal gaps',
      (tester) async {
    await showList(tester, TheoryHomeScreen(catalog: catalog));
    final cards = tester.widgetList<Card>(find.byType(Card));
    expect(cards.take(2).map((card) => card.key),
        [const Key('lesson-L00-01'), const Key('lesson-L00-02')]);
    checkGaps(tester);
  });
}
