import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_asset_source.dart';
import 'package:solfege_app/features/curriculum/data/curriculum_catalog.dart';
import 'package:solfege_app/features/practice/progress/account_progress_store.dart';
import 'package:solfege_app/features/practice/progress/clock.dart';
import 'package:solfege_app/features/practice/progress/practice_progress_binding.dart';
import 'package:solfege_app/features/practice/progress/practice_book_sync.dart';
import 'package:solfege_app/features/practice/progress/progress_store.dart';

/// Only the RPC boundary is simulated. The account store, disk envelope and
/// pending queue are the same ones the app uses.
class _Server implements PracticeBookRemote {
  final books = <String, RemotePracticeBook>{};
  final requests = <({String owner, String id, int expected})>[];
  final started = Completer<void>();
  Completer<void>? hold;
  bool offline = false;
  bool loseAcknowledgement = false;

  @override
  Future<RemotePracticeBook?> pull(String userId) async => books[userId];

  @override
  Future<int> push({
    required String userId,
    required ProgressBook book,
    required int expectedRevision,
    required String writeId,
  }) async {
    requests.add((owner: userId, id: writeId, expected: expectedRevision));
    if (!started.isCompleted) started.complete();
    await hold?.future;
    if (offline) throw TimeoutException('offline');
    if ((books[userId]?.revision ?? 0) != expectedRevision) {
      throw PracticeRevisionConflict();
    }
    books[userId] = RemotePracticeBook(
      book: book,
      revision: expectedRevision + 1,
      writeId: writeId,
    );
    if (loseAcknowledgement) throw TimeoutException('lost reply');
    return expectedRevision + 1;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CurriculumCatalog catalog;
  late SharedPreferences preferences;
  late _Server server;
  late String active;
  var sequence = 0;
  setUpAll(() async {
    catalog = await const CurriculumAssetSource().load();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    server = _Server();
    active = 'A';
  });

  Future<AccountProgressStore> open(String owner) async {
    active = owner;
    await AccountProgressStore.pendingLocalWrites(owner);
    await preferences.reload();
    final store = AccountProgressStore(
      preferences: preferences,
      userId: owner,
      currentUserId: () => active,
      clock: FixedClock(DateTime.utc(2026, 12, 1)),
      rules: catalog.config.masteryRules,
      remote: server,
      newWriteId: () => 'write-${++sequence}',
    );
    addTearDown(store.dispose);
    return store;
  }

  void answer(AccountProgressStore store, bool correct) {
    store.recordSession(SessionDraft(
      competencyId: 'int.thirds',
      sessionId: 'attempt-${++sequence}',
      correct: [correct],
      policy: catalog.config.policy('RP-knowledge'),
      tonality: 'C',
    ));
  }

  List<bool> answers(AccountProgressStore store) =>
      store.book.attempts.map((item) => item.isCorrect).toList();

  test('A → B → A: a late acknowledgement stays with its original owner',
      () async {
    final a = await open('A');
    final gate = server.hold = Completer<void>();
    answer(a, true);
    await server.started.future;
    final b = await open('B');
    expect(answers(b), isEmpty);
    answer(a, false); // A stale callback cannot append after switching.
    answer(b, false);
    gate.complete();
    await Future.wait([a.waitForSync(), b.waitForSync()]);
    expect(a.state, AccountSyncState.closed);
    expect(answers(b), [false]);
    expect(server.books['B']!.book.toJson(), b.book.toJson());
    b.close();
    final resumed = await open('A');
    expect(answers(resumed), [true]);
    expect(resumed.hasPendingChanges, isTrue);
    resumed.startSync();
    await resumed.waitForSync();
    expect(resumed.state, AccountSyncState.synced);
    expect(resumed.hasPendingChanges, isFalse);
    expect(server.requests.map((r) => r.owner), ['A', 'B']);
    expect(answers(await open('B')), [false]);
  });

  test('A failed save is pending after restart and retries the same write ID',
      () async {
    server.offline = true;
    final a = await open('A');
    answer(a, true);
    await a.waitForSync();
    expect(a.state, AccountSyncState.error);
    expect(a.hasPendingChanges, isTrue);
    expect(server.books, isEmpty);
    a.close();
    final reopened = await open('A');
    expect(answers(reopened), [true]);
    expect(reopened.hasPendingChanges, isTrue);
    server.offline = false;
    await reopened.retrySync();
    expect(server.requests, [server.requests.first, server.requests.first]);
    expect(reopened.state, AccountSyncState.synced);
    expect(reopened.hasPendingChanges, isFalse);
    expect(server.books['A']!.book.attempts, hasLength(1));
  });

  test(
      'Losing a committed reply does not replay the write or duplicate the answer',
      () async {
    server.loseAcknowledgement = true;
    final a = await open('A');
    answer(a, false);
    await a.waitForSync();
    expect(a.state, AccountSyncState.error);
    expect(a.hasPendingChanges, isTrue);
    server.loseAcknowledgement = false;
    await a.retrySync();
    expect(a.state, AccountSyncState.synced);
    expect(a.remoteRevision, 1);
    expect(server.requests, hasLength(1));
    expect(answers(a), [false]);
    expect(server.books['A']!.book.attempts, hasLength(1));
  });

  test(
      'A revision conflict stops writes until an explicit choice, keeping a backup',
      () async {
    final a = await open('A');
    answer(a, true);
    await a.waitForSync();
    final original = server.books['A']!.book;
    final otherDevice = original.copyWith(passedStages: {
      'PR-01': [1]
    });
    server.books['A'] =
        RemotePracticeBook(book: otherDevice, revision: 2, writeId: 'other');
    answer(a, false);
    await a.waitForSync();
    expect(a.state, AccountSyncState.conflict);
    expect(a.hasPendingChanges, isTrue);
    expect(answers(a), [true, false]);
    a.startSync();
    await a.waitForSync();
    expect(server.requests.map((r) => r.expected), [0, 1]);
    expect(server.books['A']!.book.toJson(), otherDevice.toJson());
    await a.resolveConflict(useRemote: true);
    expect(a.state, AccountSyncState.synced);
    expect(a.book.toJson(), otherDevice.toJson());
    expect(a.hasBackup, isTrue);
    expect(server.requests.last.expected, 2);
    await a.restoreBackup();
    await a.waitForSync();
    expect(answers(a), [true, false]);
    expect(a.book.passedStages, isEmpty);
  });

  test('Damaged data is retained and only an owned cloud book can replace it',
      () async {
    final key = AccountProgressStore.keyFor('A');
    const damaged = DamagedProgress('{');
    await preferences.setString(key, damaged.raw);
    await expectLater(open('A'), throwsA(isA<DamagedProgress>()));
    Future<void> restore() => recoverDamagedProgress(
        userId: 'A',
        damaged: damaged,
        isCurrent: () => active == 'A',
        remote: server);
    await expectLater(restore(), throwsStateError);
    expect(preferences.getString(key), damaged.raw);
    server.books['A'] =
        RemotePracticeBook(book: ProgressBook.empty(userId: 'B'), revision: 1);
    await expectLater(restore(), throwsStateError);
    server.books['A'] = RemotePracticeBook(
        book: ProgressBook.empty(userId: 'A').copyWith(passedStages: {
          'PR-03': [1]
        }),
        revision: 4);
    active = 'B';
    await expectLater(restore(), throwsA(isA<PracticeAccountChanged>()));
    active = 'A';
    await restore();
    final reopened = await open('A');
    expect(reopened.remoteRevision, 4);
    expect(reopened.book.passedStages['PR-03'], [1]);
    expect(
        preferences.getString(preferences
            .getKeys()
            .singleWhere((v) => v.startsWith('$key:damaged:'))),
        damaged.raw);
    expect(server.requests, isEmpty);
    await expectLater(restore(), throwsA(isA<PracticeAccountChanged>()));
  });
}
