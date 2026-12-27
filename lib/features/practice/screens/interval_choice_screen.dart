import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../audio/practice_audio_player.dart';
import '../trainers/interval_ear.dart';
import '../widgets/practice_controls.dart';
import '../widgets/sound_replay_button.dart';
import '../../../core/widgets/wave_field.dart';

/// Стадии 4–8. Имя интервала считается по числу полутонов, не по подписи кнопки.
class IntervalChoiceScreen extends StatefulWidget {
  const IntervalChoiceScreen({
    super.key,
    required this.bassMidi,
    required this.steps,
    required this.labels,
    required this.harmonic,
    required this.player,
    required this.onAnswered,
  });

  final int bassMidi;
  final int steps;
  final List<String> labels;
  final bool harmonic;
  final PracticeAudioPlayer player;
  final ValueChanged<bool> onAnswered;

  @override
  State<IntervalChoiceScreen> createState() => _IntervalChoiceScreenState();
}

class _IntervalChoiceScreenState extends State<IntervalChoiceScreen> {
  String? _feedback;
  var _replays = SoundReplayButton.freeReplays;

  void _playStimulus() {
    widget.player.play(
      intervalPlayback(
        bassMidi: widget.bassMidi,
        steps: widget.steps,
        harmonic: widget.harmonic,
      ),
    );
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

  void _choose(String label) {
    if (_feedback != null) return;
    final sounded = IntervalEar.labelFor(widget.steps);
    final correct = label == sounded;
    if (!correct) {
      final chosen = IntervalEar.semitones[label];
      if (chosen != null) {
        widget.player.play(
          intervalComparison(
            bassMidi: widget.bassMidi,
            correctSemitones: widget.steps,
            chosenSemitones: chosen,
          ),
        );
      }
    }
    setState(() => _feedback = correct ? 'Верно' : 'Пока не то');
    WavePulse.hit(success: correct);
    widget.onAnswered(correct);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(widget.harmonic ? 'Гармонический интервал' : 'Интервал'),
      ),
      body: ListView(
        children: [
          SoundReplayButton(remaining: _replays, onPressed: _replay),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.all(20),
            child: AnswerGrid(options: widget.labels, onPick: _choose),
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
