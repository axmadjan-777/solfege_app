import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/widgets/wave_field.dart';

import '../audio/note_player.dart';
import '../data/song_repository.dart';
import '../logic/note_pitch.dart';
import '../logic/note_trainer_controller.dart';
import '../models/song.dart';
import '../widgets/shake_feedback.dart';
import '../widgets/sheet_music_widget.dart';
import '../widgets/trainer_palette.dart';
import '../widgets/virtual_piano_widget.dart';

class NoteTrainerScreen extends StatefulWidget {
  const NoteTrainerScreen({
    super.key,
    this.userId = 'local',
    this.initialSongId,
    this.repository,
    this.player,
    this.controller,
    this.wait,
    this.userChanges,
  });

  final String userId;
  final String? initialSongId;
  final SongRepository? repository;
  final NotePlayer? player;
  final NoteTrainerController? controller;
  final Future<void> Function(Duration)? wait;
  final Stream<String?>? userChanges;

  @override
  State<NoteTrainerScreen> createState() => _NoteTrainerScreenState();
}

class _NoteTrainerScreenState extends State<NoteTrainerScreen> {
  late final NoteTrainerController _controller;
  late final bool _ownsController;
  AssetNotePlayer? _ownedPlayer;
  StreamSubscription<String?>? _userSubscription;
  var _showLabels = true;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
    } else {
      final NotePlayer player;
      if (widget.player != null) {
        player = widget.player!;
      } else {
        _ownedPlayer = AssetNotePlayer();
        player = _ownedPlayer!;
      }
      _controller = NoteTrainerController(
        repository: widget.repository ?? MemorySongRepository(),
        userId: widget.userId,
        player: player,
        wait: widget.wait ?? Future<void>.delayed,
      );
      _ownsController = true;
      _controller.load(initialSongId: widget.initialSongId);
    }
    _controller.addListener(_rebuild);
    final repository = _controller.repository;
    final changes = widget.userChanges ??
        (repository is SupabaseSongRepository
            ? repository.client.auth.onAuthStateChange
                .map((state) => state.session?.user.id)
            : null);
    _userSubscription = changes?.listen((userId) {
      if (userId != _controller.userId) _controller.invalidateSession();
    });
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_rebuild);
    _userSubscription?.cancel();
    if (_ownsController) _controller.dispose();
    _ownedPlayer?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final song = _controller.song;
    final notes = song?.expectedNotes ?? const <String>[];
    final active = _controller.activeNote;
    return Scaffold(
      backgroundColor: TrainerPalette.background,
      appBar: AppBar(
        backgroundColor: TrainerPalette.background,
        title: const Text('Нотный тренажёр'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (_controller.phase == TrainerPhase.loading)
            const LinearProgressIndicator(),
          if (_controller.phase == TrainerPhase.error) ...[
            Text(_controller.feedback, key: const Key('trainer-error')),
            if (!_controller.sessionExpired)
              FilledButton(
                key: const Key('trainer-retry-load'),
                onPressed: () =>
                    _controller.load(initialSongId: widget.initialSongId),
                child: const Text('Повторить загрузку'),
              ),
          ],
          _StaffCard(
            notes: notes,
            showLabels: _showLabels,
            activeIndex: _controller.phase == TrainerPhase.listening
                ? _controller.highlightIndex
                : _controller.currentNoteIndex,
            solvedCount: _controller.progressDone,
          ),
          const SizedBox(height: 16),
          Row(children: [
            const SizedBox(width: 44),
            Expanded(
                child: Text(
                    !_showLabels
                        ? 'По нотам'
                        : active == null
                            ? '—'
                            : currentNoteLabel(active),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge)),
            IconButton(
              key: const Key('piano-eye'),
              tooltip: _showLabels ? 'Скрыть подсказки' : 'Показать подсказки',
              onPressed: () => setState(() => _showLabels = !_showLabels),
              icon: Icon(
                _showLabels
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ]),
          VirtualPianoWidget(
            showLabels: _showLabels,
            activeNote: _showLabels ? active : null,
            onTap: (note) => _controller.onKeyTap(note),
          ),
          const SizedBox(height: 12),
          Center(
              child: ShakeFeedback(
            tick: _controller.shakeTick,
            text: _controller.feedback,
            tone: _controller.tone,
          )),
          if (_controller.saveError != null) ...[
            const SizedBox(height: 8),
            Text(
              _controller.saveError!,
              style:
                  TextStyle(color: TrainerPalette.amber.withValues(alpha: 0.9)),
            ),
            FilledButton(
              key: const Key('trainer-retry-save'),
              onPressed: _controller.retrySave,
              child: const Text('Повторить сохранение'),
            ),
          ],
          if (_controller.phase == TrainerPhase.saving)
            const Text('Сохраняем результат…'),
          if (_controller.phase == TrainerPhase.success)
            const Text('Мотив завершён. Результат сохранён.',
                key: Key('trainer-saved')),
          const SizedBox(height: 8),
          _StatsRow(
            title: song?.title ?? '—',
            done: _controller.progressDone,
            total: notes.length,
            played: _controller.totalPlayed,
          ),
          const SizedBox(height: 16),
          const Text('Выберите мотив'),
          const SizedBox(height: 8),
          _SongMenu(
            songs: _controller.songs,
            selectedId: song?.id,
            onSelected: (id) {
              for (final item in _controller.songs) {
                if (item.id == id) _controller.selectSong(item);
              }
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _StaffCard extends StatelessWidget {
  const _StaffCard({
    required this.notes,
    required this.showLabels,
    required this.activeIndex,
    required this.solvedCount,
  });

  final List<String> notes;
  final bool showLabels;
  final int activeIndex;
  final int solvedCount;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Text('Разминка', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 8),
      const Text('Сыграйте подсвеченную ноту', textAlign: TextAlign.center),
      const SizedBox(height: 8),
      SheetMusicWidget(
        notes: notes,
        showLabels: showLabels,
        activeIndex: activeIndex,
        solvedCount: solvedCount,
      ),
      if (MediaQuery.sizeOf(context).height > 650)
        const WaveField(height: 56, intensity: .82),
    ]);
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({
    required this.title,
    required this.done,
    required this.total,
    required this.played,
  });

  final String title;
  final int done;
  final int total;
  final int played;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Stat(label: 'Мотив', value: title),
        _Stat(label: 'Прогресс нот', value: '$done / $total'),
        _Stat(label: 'Сыграно всего', value: '$played', emphasize: true),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style:
                  const TextStyle(color: TrainerPalette.muted, fontSize: 12)),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: emphasize ? TrainerPalette.green : Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _SongMenu extends StatelessWidget {
  const _SongMenu({
    required this.songs,
    required this.selectedId,
    required this.onSelected,
  });

  final List<PlayableSong> songs;
  final String? selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: TrainerPalette.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: TrainerPalette.muted.withValues(alpha: .25)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: selectedId,
          dropdownColor: TrainerPalette.card,
          items: [
            for (final song in songs)
              DropdownMenuItem(value: song.id, child: Text(song.title)),
          ],
          onChanged: (value) {
            if (value != null) onSelected(value);
          },
        ),
      ),
    );
  }
}
