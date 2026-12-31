import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/core/theme/app_theme.dart';
import 'package:solfege_app/features/note_trainer/audio/note_player.dart';
import 'package:solfege_app/features/note_trainer/data/song_repository.dart';
import 'package:solfege_app/features/note_trainer/models/song.dart';
import 'package:solfege_app/features/note_trainer/screens/note_trainer_screen.dart';
import 'package:solfege_app/features/note_trainer/widgets/virtual_piano_widget.dart';
import 'package:solfege_app/features/note_trainer/widgets/sheet_music_widget.dart';

class _Player implements NotePlayer {
  final played = <String>[];
  @override
  Future<void> play(String note) async {
    played.add(note);
  }
}

void main() {
  testWidgets(
      'Narrow piano keeps labels, answer feedback and exact saved progress',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final player = _Player();
    final repository = MemorySongRepository(songs: const [
      PlayableSong(
          id: 'example',
          title: 'Две ноты',
          artist: 'Упражнение',
          difficulty: SongDifficulty.easy,
          expectedNotes: ['C4', 'Eb4'],
          notePositions: [0, 2]),
    ]);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.wave,
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!),
      home: NoteTrainerScreen(
          userId: 'user',
          repository: repository,
          player: player,
          wait: (_) async {}),
    ));
    await tester.pumpAndSettle();
    expect(player.played, ['C4', 'Eb4']);
    Future<void> tap(String key) async {
      final finder = find.byKey(Key(key));
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap('piano-eye');
    expect(find.text('До\nC4'), findsNothing);
    expect(find.text('До (C4)'), findsNothing);
    expect(
        tester
            .widget<VirtualPianoWidget>(find.byType(VirtualPianoWidget))
            .activeNote,
        isNull);
    expect(
        tester
            .widget<SheetMusicWidget>(find.byType(SheetMusicWidget))
            .showLabels,
        isFalse);
    await tap('piano-eye');
    expect(find.text('До\nC4'), findsOneWidget);
    await tap('piano-key-C5');
    expect(find.textContaining('До (C5), нужна До (C4)'), findsOneWidget);
    await tap('piano-key-Eb4');
    expect(find.textContaining('Попробуйте еще раз'), findsOneWidget);
    await tap('piano-key-C4');
    expect(find.text('Ми-бемоль (Eb4)'), findsOneWidget);
    await tap('piano-key-Eb4');
    expect(player.played, ['C4', 'Eb4', 'C4', 'Eb4']);
    expect(find.byKey(const Key('trainer-saved')), findsOneWidget);
    expect((await repository.fetchSongsWithProgress('user')).single.isCompleted,
        isTrue);
    expect(
        (await repository.fetchSongsWithProgress('other')).single.isCompleted,
        isFalse);
  });
}
