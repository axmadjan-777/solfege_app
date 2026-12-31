import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../curriculum/data/curriculum_catalog.dart';
import '../../curriculum/models/practice_set.dart';
import '../audio/practice_audio_player.dart';
import '../progress/attempt.dart';
import '../progress/clock.dart';
import '../progress/practice_attempt.dart';
import '../progress/progress_store.dart';
import '../trainers/stage_catalog.dart';
import 'practice_followup.dart';
import 'stage_list_screen.dart';

/// Одиночные задания и сервисные экраны. Зачёт навыка доступен только
/// на полноценной проверке по уроку или сданному этапу.
class PracticeRoundScreen extends StatefulWidget {
  const PracticeRoundScreen({
    super.key,
    required this.setId,
    required this.player,
    required this.catalog,
    required this.progress,
    required this.clock,
  });

  final String setId;
  final PracticeAudioPlayer player;
  final CurriculumCatalog catalog;
  final ProgressStore progress;
  final Clock clock;

  @override
  State<PracticeRoundScreen> createState() => _PracticeRoundScreenState();
}

class _PracticeRoundScreenState extends State<PracticeRoundScreen> {
  var _round = 0;
  var _answered = false;
  var _tonality = 'C';

  String get _competency => competencyOf(
        widget.catalog.practiceSets.firstWhere((set) => set.id == widget.setId),
      );

  CompetencyStatus get _status => widget.progress.snapshot(_competency).status;

  void _advance() {
    setState(() {
      _round += 1;
      _answered = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final stability = widget.progress.snapshot(_competency).stability;
    final showSaved = !_answered &&
        (stability.sessions.isNotEmpty || _status != CompetencyStatus.locked);
    return Material(
      color: AppColors.background,
      child: SafeArea(
        child: Column(
          children: [
            if (showSaved)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  children: [
                    Text(practiceStatusLabel(_status),
                        style: const TextStyle(color: AppColors.primary)),
                    Text(stabilityLabel(stability)),
                  ],
                ),
              )
            else
              const SizedBox.shrink(),
            Expanded(
              child: KeyedSubtree(
                key: ValueKey('${widget.setId}-$_round'),
                child: practiceSetScreen(
                  setId: widget.setId,
                  player: widget.player,
                  catalog: widget.catalog,
                  progress: widget.progress,
                  tonality: _tonality,
                  clock: widget.clock,
                  onAnswered: (_) => setState(() => _answered = true),
                ),
              ),
            ),
            if (_answered)
              ConstrainedBox(
                constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * .42),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 10,
                        children: [
                          Text(practiceStatusLabel(_status),
                              style: const TextStyle(color: AppColors.primary)),
                          Text(stabilityLabel(stability)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (_status != CompetencyStatus.mastered) ...[
                        FilledButton(
                          onPressed: _advance,
                          child: const Text('Повторить'),
                        ),
                        FilledButton(
                          onPressed: () => setState(
                            () => _tonality = _tonality == 'C' ? 'G' : 'C',
                          ),
                          child: Text(
                            'Тональность: ${_tonality == 'C' ? 'до' : 'соль'}',
                          ),
                        ),
                        FilledButton(
                          onPressed: _advance,
                          child: const Text('Следующее'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Widget openPractice({
  required String setId,
  required PracticeAudioPlayer player,
  required CurriculumCatalog catalog,
  ProgressStore? progress,
  Clock? clock,
}) {
  if (setId == 'PR-15' || setId == 'PR-16') {
    return practiceSetScreen(
        setId: setId,
        player: player,
        catalog: catalog,
        progress: progress,
        clock: clock);
  }
  if (!stageSessionSetIds.contains(setId)) {
    if (progress == null) {
      return practiceSetScreen(
        setId: setId,
        player: player,
        catalog: catalog,
        clock: clock,
      );
    }
    return PracticeRoundScreen(
      setId: setId,
      player: player,
      catalog: catalog,
      progress: progress,
      clock: clock ?? const SystemClock(),
    );
  }
  final PracticeSet set = catalog.practiceSets.firstWhere(
    (item) => item.id == setId,
  );
  return StageListScreen(
    set: set,
    player: player,
    catalog: catalog,
    progress: progress,
    clock: clock,
  );
}

String stabilityLabel(Stability stability) {
  if (stability.reached) return 'Стабильно';
  if (stability.sessions.length >= 3) return 'Нужна другая тональность';
  return 'Устойчивость ${stability.sessions.length}/3';
}

String practiceStatusLabel(CompetencyStatus status) {
  return switch (status) {
    CompetencyStatus.provisionallyPassed => 'Предварительно сдано',
    CompetencyStatus.mastered => 'Освоено',
    CompetencyStatus.needsReview => 'Нужно повторить',
    CompetencyStatus.practicing => 'В практике',
    _ => 'Закрыто',
  };
}
