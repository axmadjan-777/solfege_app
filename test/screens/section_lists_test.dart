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
    const order = [3, 16, 15, 9, 8, 13, 5, 1, 4, 2, 7, 6, 10, 11, 12, 14];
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

  testWidgets('An unlocked minor dictation precedes locked practice sets',
      (tester) async {
    await showList(
        tester,
        PracticeMapScreen(
          catalog: catalog,
          isMastered: (id) => id == 'sca.minor_degrees',
        ));
    final cards = tester.widgetList<Card>(find.byType(Card));
    expect(cards.elementAt(2).key, const Key('practice-PR-02'));
    expect(
        tester.widgetList<ListTile>(find.byType(ListTile)).elementAt(2).enabled,
        isTrue);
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
