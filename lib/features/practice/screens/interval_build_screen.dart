import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../widgets/practice_visuals.dart';
import '../widgets/practice_controls.dart';
import '../../scales/utils/solfege_notes.dart';

/// Стадия 2 PR-04: построить терцию и квинту от до.
class IntervalBuildScreen extends StatefulWidget {
  const IntervalBuildScreen({super.key, required this.onFinished});

  final ValueChanged<bool> onFinished;

  @override
  State<IntervalBuildScreen> createState() => _IntervalBuildScreenState();
}

class _IntervalBuildScreenState extends State<IntervalBuildScreen> {
  final _picked = <String>[];

  void _tap(String name) {
    if (_picked.length >= 2 || _picked.contains(name)) return;
    setState(() => _picked.add(name));
    if (_picked.length < 2) return;
    widget.onFinished(_picked[0] == 'ми' && _picked[1] == 'соль');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Терция и квинта')),
      body: PracticeSheet(
        children: [
          const Text('От до построй терцию, затем квинту'),
          const SizedBox(height: 12),
          if (_picked.isNotEmpty)
            Text(_picked.join(' — '), textAlign: TextAlign.center),
          const SizedBox(height: 16),
          AnswerGrid(
              options: SolfegeNotes.naturalNames.take(5).toList(),
              onPick: _tap),
        ],
      ),
    );
  }
}
