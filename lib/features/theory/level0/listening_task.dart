import 'dart:async';

import 'package:flutter/material.dart';

import '../../practice/audio/audio_sequence.dart';
import '../../practice/audio/practice_audio_player.dart';
import '../../practice/audio/synthetic_practice_audio_player.dart';
import 'level0_plan.dart';

/// One exercise owns its replay counts, including a separate count per sample.
class ListeningTask extends StatefulWidget {
  const ListeningTask({
    super.key,
    required this.step,
    required this.freeReplays,
    required this.answered,
    required this.onAnswer,
    this.player,
  });

  final Level0Step step;
  final int freeReplays;
  final bool answered;
  final ValueChanged<bool> onAnswer;
  final PracticeAudioPlayer? player;

  @override
  State<ListeningTask> createState() => _ListeningTaskState();
}

class _ListeningTaskState extends State<ListeningTask> {
  PracticeAudioPlayer? _player;
  final _plays = <int, int>{};
  final _selected = <int>{};
  int? _playing;
  int? _failed;

  Level0Step get step => widget.step;
  bool get _enabled => !widget.answered && _playing == null;
  int _remaining(int i) => widget.freeReplays + 1 - (_plays[i] ?? 0);

  @override
  void dispose() {
    final player = _player;
    if (player != null) {
      unawaited(widget.player == null ? player.dispose() : player.stop());
    }
    super.dispose();
  }

  Future<void> _play(int index, AudioSequence audio,
      {bool answer = false}) async {
    if (!_enabled || _remaining(index) <= 0) return;
    setState(() {
      _playing = index;
      _failed = null;
    });
    try {
      final player =
          _player ??= widget.player ?? SyntheticPracticeAudioPlayer();
      await player.play(audio);
    } catch (_) {
      if (mounted) {
        setState(() {
          _playing = null;
          _failed = index;
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _playing = null;
      _plays[index] = (_plays[index] ?? 0) + 1;
    });
    if (answer) widget.onAnswer(index == step.correctIndex);
  }

  String _label(int index) {
    if (_playing == index) return 'Звучит…';
    if (_failed == index) return 'Повторить звук';
    if (!_plays.containsKey(index)) return 'Слушать';
    if (_remaining(index) == 0) return 'Повторы закончились';
    return 'Ещё раз (${_remaining(index)})';
  }

  @override
  Widget build(BuildContext context) {
    final audio = step.audio;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(step.body,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        if (_failed != null)
          Semantics(
              liveRegion: true,
              child: const Text(
                'Не удалось воспроизвести звук. Попробуйте ещё раз.',
                textAlign: TextAlign.center,
              )),
        if (audio != null && !widget.answered) ...[
          OutlinedButton.icon(
            onPressed:
                _enabled && _remaining(0) > 0 ? () => _play(0, audio) : null,
            icon: const Icon(Icons.headphones_rounded),
            label: Text(_label(0)),
          ),
          const SizedBox(height: 8),
        ],
        if (step.sounds.isNotEmpty)
          ..._soundChoices()
        else
          for (final (index, label) in step.options.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FilledButton(
                onPressed: _enabled && (audio == null || _plays.containsKey(0))
                    ? () => _select(index)
                    : null,
                child: Text(_playing == index && step.keyMidi.isNotEmpty
                    ? 'Звучит…'
                    : label),
              ),
            ),
        if (widget.answered && step.reveal != null)
          Text('Источник — ${step.reveal}', textAlign: TextAlign.center),
      ],
    );
  }

  void _select(int index) {
    if (step.keyMidi.isEmpty) {
      widget.onAnswer(index == step.correctIndex);
    } else {
      final note = SoundEvent(SoundKind.piano, midi: step.keyMidi[index]);
      _play(index, AudioSequence([note]), answer: true);
    }
  }

  Iterable<Widget> _soundChoices() sync* {
    for (final (i, sample) in step.sounds.indexed) {
      final heard = _plays.containsKey(i);
      yield Row(children: [
        Expanded(
          child: CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _selected.contains(i),
            title: Text(widget.answered ? step.options[i] : 'Звук ${i + 1}'),
            onChanged: _enabled && heard
                ? (value) => setState(() {
                      if (value == true) {
                        _selected.add(i);
                      } else {
                        _selected.remove(i);
                      }
                    })
                : null,
          ),
        ),
        if (!widget.answered)
          Flexible(
              child: TextButton(
            key: ValueKey('play-sample-$i'),
            onPressed:
                _enabled && _remaining(i) > 0 ? () => _play(i, sample) : null,
            child: Text(_label(i)),
          )),
      ]);
    }
    if (!widget.answered) {
      final ready = _plays.length == step.sounds.length &&
          _selected.length == step.correctIndexes.length;
      yield Text(
          'Прослушано ${_plays.length} из ${step.sounds.length} · '
          'Выбрано ${_selected.length} из ${step.correctIndexes.length}',
          textAlign: TextAlign.center);
      yield FilledButton(
        onPressed: _enabled && ready
            ? () => widget.onAnswer(_selected.containsAll(step.correctIndexes))
            : null,
        child: const Text('Проверить'),
      );
    }
  }
}
