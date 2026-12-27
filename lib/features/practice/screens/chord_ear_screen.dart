import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../audio/audio_sequence.dart';
import '../audio/practice_audio_player.dart';
import '../trainers/triad_formulas.dart';
import '../widgets/practice_controls.dart';
import '../widgets/sound_replay_button.dart';
import '../../../core/widgets/wave_field.dart';

/// Стадия 1 PR-06. Вид аккорда считается по звукам, а не по подписи кнопки.
class ChordEarScreen extends StatefulWidget {
  const ChordEarScreen({
    super.key,
    required this.pitches,
    required this.player,
    required this.onAnswered,
  });

  final List<int> pitches;
  final PracticeAudioPlayer player;
  final ValueChanged<bool> onAnswered;

  @override
  State<ChordEarScreen> createState() => _ChordEarScreenState();
}

class _ChordEarScreenState extends State<ChordEarScreen> {
  String? _feedback;
  var _replays = SoundReplayButton.freeReplays;

  void _playStimulus() {
    widget.player.play(AudioSequence([ChordEvent(widget.pitches)]));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _playStimulus());
  }

  void _replay() {
    if (_replays <= 0) return;
    setState(() => _replays -= 1);
    _playStimulus();
  }

  void _choose(String name) {
    if (_feedback != null) return;
    final correct = TriadFormulas.classify(widget.pitches) == name;
    setState(() => _feedback = correct ? 'Верно' : 'Пока не то');
    WavePulse.hit(success: correct);
    widget.onAnswered(correct);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Большое или малое')),
      body: ListView(
        children: [
          SoundReplayButton(remaining: _replays, onPressed: _replay),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.all(20),
            child: AnswerGrid(
                options: const ['большое', 'малое'],
                onPick: (o) => _choose(o == 'большое' ? 'major' : 'minor')),
          ),
          if (_feedback != null)
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(_feedback!, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}
