import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_config.dart';
import '../../curriculum/data/curriculum_asset_source.dart';
import '../../curriculum/data/curriculum_catalog.dart';
import 'account_progress_store.dart';
import 'clock.dart';
import 'practice_book_sync.dart';

class PracticeProgressBinding {
  const PracticeProgressBinding(
      {required this.catalog, required this.progress, required this.clock});
  final CurriculumCatalog catalog;
  final AccountProgressStore progress;
  final Clock clock;
}

/// Identity is captured before the first await. A replaced auth scope cannot
/// adopt an old asynchronous result, even after A → B → A.
Future<PracticeProgressBinding> loadPracticeProgress({
  required String userId,
  required bool Function() isCurrent,
}) async {
  void check() {
    if (!isCurrent()) throw PracticeAccountChanged();
  }

  check();
  final catalog = await const CurriculumAssetSource().load();
  check();
  final preferences = await SharedPreferences.getInstance();
  await AccountProgressStore.pendingLocalWrites(userId);
  check();
  const clock = SystemClock();
  final store = AccountProgressStore(
    preferences: preferences,
    userId: userId,
    clock: clock,
    rules: catalog.config.masteryRules,
    currentUserId: () => isCurrent() ? userId : null,
    remote: SupabaseConfig.isConfigured
        ? PracticeBookSync(Supabase.instance.client)
        : null,
  );
  store.startSync();
  return PracticeProgressBinding(
      catalog: catalog, clock: clock, progress: store);
}

/// Recovery is explicit. Keep the exact unreadable string and never replace
/// another session's book or push a blank book over an unavailable cloud copy.
Future<void> recoverDamagedProgress({
  required String userId,
  required DamagedProgress damaged,
  required bool Function() isCurrent,
  required PracticeBookRemote remote,
}) async {
  final prefs = await SharedPreferences.getInstance();
  final key = AccountProgressStore.keyFor(userId);
  Future<void> check() async {
    await AccountProgressStore.pendingLocalWrites(userId);
    await prefs.reload();
    if (!isCurrent() || prefs.getString(key) != damaged.raw) {
      throw PracticeAccountChanged();
    }
  }

  await check();
  final latest = await remote.pull(userId).timeout(const Duration(seconds: 15));
  await check();
  if (latest == null || latest.book.userId != userId) {
    throw StateError('No verified cloud book');
  }
  final backup = '$key:damaged:${DateTime.now().microsecondsSinceEpoch}';
  if (!await prefs.setString(backup, damaged.raw)) {
    throw StateError('Backup failed');
  }
  await check();
  if (!await prefs.setString(
      key,
      jsonEncode({
        'user_id': userId,
        'book': latest.book.toJson(),
        'remote_revision': latest.revision,
        'pending_write_id': null,
      }))) {
    throw StateError('Restore failed');
  }
}
