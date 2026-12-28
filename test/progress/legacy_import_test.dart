import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/practice/progress/account_progress_store.dart';
import 'package:solfege_app/features/practice/progress/clock.dart';
import 'package:solfege_app/features/practice/progress/progress_store.dart';
import 'package:solfege_app/features/practice/widgets/account_progress_notice.dart';

void main() {
  testWidgets('Only a confirmed owner can import and restore local progress',
      (tester) async {
    final catalog =
        (await tester.runAsync(const CurriculumAssetSource().load))!;
    final rules = catalog.config.masteryRules;
    final clock = FixedClock(DateTime.utc(2026, 11, 11));
    final legacy = MemoryProgressStore(clock: clock, rules: rules)
      ..markStagePassed('PR-01', 1);
    final original = jsonEncode(legacy.book.toJson());
    SharedPreferences.setMockInitialValues({
      AccountProgressStore.legacyKey: original,
    });
    final prefs = await SharedPreferences.getInstance();
    String? active;

    AccountProgressStore open(String id) {
      active = id;
      final store = AccountProgressStore(
        preferences: prefs,
        userId: id,
        currentUserId: () => active,
        clock: clock,
        rules: rules,
      );
      addTearDown(store.dispose);
      return store;
    }

    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    final owner = open('A')..markStagePassed('PR-02', 1);
    await owner.flushLocal();
    final before = owner.book.toJson();
    expect(owner.book.passedStages.keys, ['PR-02']);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: AccountProgressNotice(store: owner)),
    ));
    await tap('Импортировать');
    await tap('Отмена');
    expect(prefs.getString(AccountProgressStore.legacyClaimKey), isNull);
    expect(owner.book.toJson(), before);
    expect(owner.hasBackup, isFalse);

    await tap('Импортировать');
    await tap('Подтвердить');
    await tester.pumpWidget(const SizedBox.shrink());
    owner.close();
    await prefs.reload();
    expect(prefs.getString(AccountProgressStore.legacyClaimKey), 'A');
    expect(prefs.getString(AccountProgressStore.legacyKey), original);

    final other = open('B');
    expect(other.hasLegacy, isFalse);
    expect(other.hasBackup, isFalse);
    await other.importLegacy();
    expect(other.book.toJson(), ProgressBook.empty(userId: 'B').toJson());
    other.close();

    final reopened = open('A');
    expect(reopened.hasLegacy, isFalse);
    expect(reopened.book.toJson(), {...legacy.book.toJson(), 'user_id': 'A'});
    expect(reopened.hasBackup, isTrue);
    await reopened.restoreBackup();
    expect(reopened.book.toJson(), before);
    expect(prefs.getString(AccountProgressStore.legacyKey), original);
  });
}
