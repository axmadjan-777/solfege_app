import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../audio/practice_audio_player.dart';
import '../trainers/scale_ear.dart';
import '../widgets/practice_controls.dart';
import '../widgets/sound_replay_button.dart';
import '../../../core/widgets/wave_field.dart';

/// Стадия 2 PR-05: мажор или минор после пяти звуков и тонического трезвучия.
class ScaleEarScreen extends StatefulWidget {
  const ScaleEarScreen({
    super.key,
    required this.major,
    required this.player,
    required this.onAnswered,
  });

  final bool major;
  final PracticeAudioPlayer player;
  final ValueChanged<bool> onAnswered;

  @override
  State<ScaleEarScreen> createState() => _ScaleEarScreenState();
}

class _ScaleEarScreenState extends State<ScaleEarScreen> {
  String? _feedback;
  var _replays = SoundReplayButton.freeReplays;

  void _playStimulus() {
    widget.player.play(scaleHearingContext(major: widget.major));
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

  void _choose(bool major) {
    if (_feedback != null) return;
    final correct = major == widget.major;
    setState(() => _feedback = correct ? 'Верно' : 'Пока не то');
    WavePulse.hit(success: correct);
    widget.onAnswered(correct);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Мажор или минор')),
      body: ListView(
        children: [
          SoundReplayButton(remaining: _replays, onPressed: _replay),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.all(20),
            child: AnswerGrid(
                options: const ['мажор', 'минор'],
                onPick: (o) => _choose(o == 'мажор')),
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
