import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../audio/practice_audio_player.dart';
import '../trainers/degree_dictation.dart';
import '../widgets/practice_controls.dart';
import '../widgets/sound_replay_button.dart';
import '../../../core/widgets/wave_field.dart';

/// Стадия 1 PR-01: каденция, затем «вернулось домой» или «висит в воздухе».
class DegreeStageScreen extends StatefulWidget {
  const DegreeStageScreen({
    super.key,
    required this.tonicMidi,
    required this.noteMidi,
    required this.player,
    required this.onAnswered,
    this.feedbackCorrect = 'Верно: фраза закончилась на тонике.',
    this.feedbackError = 'Послушай, вернулся ли звук домой.',
  });

  final int tonicMidi;
  final int noteMidi;
  final PracticeAudioPlayer player;
  final ValueChanged<bool> onAnswered;
  final String feedbackCorrect;
  final String feedbackError;

  @override
  State<DegreeStageScreen> createState() => _DegreeStageScreenState();
}

class _DegreeStageScreenState extends State<DegreeStageScreen> {
  String? _feedback;
  var _replays = SoundReplayButton.freeReplays;

  void _playStimulus() {
    widget.player.play(
      DegreeDictation.prompt(
        tonicMidi: widget.tonicMidi,
        noteMidi: widget.noteMidi,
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

  void _choose(bool home) {
    if (_feedback != null) return;
    final correct =
        home == DegreeDictation.arrivedHome(widget.tonicMidi, widget.noteMidi);
    setState(
      () => _feedback = correct ? widget.feedbackCorrect : widget.feedbackError,
    );
    WavePulse.hit(success: correct);
    widget.onAnswered(correct);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Ступеневый диктант')),
      body: ListView(
        children: [
          SoundReplayButton(remaining: _replays, onPressed: _replay),
          const SizedBox(height: 12),
          const Text('Ноты скрыты до ответа', textAlign: TextAlign.center),
          Padding(
            padding: const EdgeInsets.all(20),
            child: AnswerGrid(
                options: const ['вернулось домой', 'висит в воздухе'],
                onPick: (o) => _choose(o == 'вернулось домой')),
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
