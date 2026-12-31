import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../interaction/templates/tap_template.dart';
import '../audio/pulse_exercise.dart';
import '../audio/latency_calibration.dart';
import '../audio/practice_audio_player.dart';
import '../trainers/rhythm_trainer.dart';

/// Стадия 1 PR-09: тап в пульс. Без замка сессия не стартует.
class RhythmStageScreen extends StatefulWidget {
  const RhythmStageScreen({
    super.key,
    required this.unlocked,
    required this.player,
    required this.onHit,
  });

  final bool unlocked;
  final PracticeAudioPlayer player;
  final ValueChanged<bool> onHit;

  @override
  State<RhythmStageScreen> createState() => _RhythmStageScreenState();
}

class _RhythmStageScreenState extends State<RhythmStageScreen> {
  String? _feedback;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Пульс')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: widget.unlocked
            ? ListView(
                children: [
                  TapPulseTemplate(
                      prompt:
                          'После отсчёта нажмите четыре раза в такт метроному.',
                      exercise: PulseExercise(
                          bpm: 80,
                          beats: 4,
                          toleranceMs: OnsetJudge.toleranceMs(1)),
                      profile: const AudioProfile(),
                      player: widget.player,
                      onCalibrated: (_) {},
                      onAlternative: () {},
                      onResult: (result) {
                        setState(() => _feedback = result.feedback);
                        widget.onHit(result.correct);
                      }),
                  if (_feedback != null) Text(_feedback!),
                ],
              )
            : const Text('Закрыто: сначала освой пульс'),
      ),
    );
  }
}
