import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../curriculum/data/curriculum_catalog.dart';
import '../../curriculum/models/practice_set.dart';
import '../audio/practice_audio_player.dart';
import '../progress/clock.dart';
import '../progress/attempt.dart';
import '../progress/progress_store.dart';
import '../progress/stage_progress.dart';
import '../trainers/stage_catalog.dart';
import '../widgets/practice_visuals.dart';
import 'stage_run_screen.dart';
import 'practice_round_screen.dart';

/// Список стадий тренажёра. Вне MVP — «Скоро», следующая ждёт сдачи предыдущей.
class StageListScreen extends StatefulWidget {
  const StageListScreen({
    super.key,
    required this.set,
    required this.player,
    required this.catalog,
    this.progress,
    this.clock,
  });

  final PracticeSet set;
  final PracticeAudioPlayer player;
  final CurriculumCatalog catalog;
  final ProgressStore? progress;
  final Clock? clock;

  @override
  State<StageListScreen> createState() => _StageListScreenState();
}

class _StageListScreenState extends State<StageListScreen> {
  Set<int> get _passed {
    final stages = widget.progress?.book.passedStages[widget.set.id];
    if (stages == null) return const {};
    return stages.toSet();
  }

  @override
  Widget build(BuildContext context) {
    final passed = _passed;
    final offers = stageOffers(widget.set, passed);
    final current = offers
        .where((o) => o.access == StageAccess.open && !passed.contains(o.stage))
        .firstOrNull;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Практика')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            PracticeHeading(
              title: widget.set.title,
              caption: 'Этапов: ${offers.length}',
            ),
            for (final (i, offer) in offers.indexed) ...[
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                child: _stage(
                  offer,
                  selected: offer == current,
                  passed: passed.contains(offer.stage),
                  previous: offers
                      .take(i)
                      .where((o) => o.access != StageAccess.soon)
                      .lastOrNull,
                ),
              ),
              if (offer.access == StageAccess.open)
                ..._reviewActions(offer.stage),
            ],
            if (widget.progress != null &&
                offers.any((offer) => offer.access != StageAccess.soon))
              ListTile(
                key: const Key('practice-review'),
                leading: const PracticeIcon(Icons.history_rounded),
                title: const Text('Повторение и холодная проверка'),
                subtitle: const Text(
                    'Проверка освоения после отложенного повторения'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _openReview,
              ),
          ],
        ),
      ),
    );
  }

  Widget _stage(StageOffer offer,
      {required bool selected,
      required bool passed,
      required StageOffer? previous}) {
    final available = offer.access == StageAccess.open;
    final color = selected
        ? AppColors.primary
        : passed
            ? AppColors.success
            : AppColors.textSecondary;
    final label =
        passed && available ? 'Пройдено · Повторить' : _label(offer.access);
    final reason = offer.unavailableReason ??
        (offer.access == StageAccess.locked && previous != null
            ? 'Сначала пройдите этап ${previous.stage}'
            : null);
    return Material(
      clipBehavior: Clip.antiAlias,
      color: selected ? const Color(0xFF282340) : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: selected
            ? const BorderSide(color: AppColors.primary)
            : BorderSide.none,
      ),
      child: ListTile(
        key: Key('stage-${widget.set.id}-${offer.stage}'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        horizontalTitleGap: 12,
        minVerticalPadding: selected ? 16 : 9,
        leading: CircleAvatar(
          radius: 18,
          backgroundColor: Color.alphaBlend(
              color.withValues(alpha: .13), AppColors.background),
          foregroundColor: color,
          child: selected
              ? const Icon(Icons.graphic_eq_rounded, size: 21)
              : passed
                  ? const Icon(Icons.check_rounded, size: 21)
                  : Text('${offer.stage}'),
        ),
        title: Text(offer.title),
        subtitle: Text(reason == null ? label : '$label · $reason',
            style: TextStyle(color: color, fontSize: 13)),
        trailing: selected
            ? const CircleAvatar(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textOnAccent,
                child: Icon(Icons.play_arrow_rounded))
            : Icon(
                available
                    ? Icons.replay_rounded
                    : offer.access == StageAccess.soon
                        ? Icons.schedule_rounded
                        : Icons.lock_outline_rounded,
                size: 18),
        enabled: available,
        onTap: available ? () => _open(offer.stage) : null,
      ),
    );
  }

  List<Widget> _reviewActions(int stage) {
    final store = widget.progress;
    if (store == null) return const [];
    final spec = widget.set.stages.firstWhere((item) => item.stage == stage);
    return [
      for (final id in spec.competencyIds)
        if (store.snapshot(id).status == CompetencyStatus.provisionallyPassed)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton(
                  key: Key('stage-review-${widget.set.id}-$stage-$id'),
                  onPressed: stageReviewBlockReason(
                            catalog: widget.catalog,
                            set: widget.set,
                            stage: stage,
                            competencyId: id,
                            store: store,
                            now: (widget.clock ?? const SystemClock()).now(),
                          ) ==
                          null
                      ? () => _open(stage, reviewCompetencyId: id)
                      : null,
                  child: Text(
                      'Холодная проверка: ${widget.catalog.competency(id).title}'),
                ),
                if (stageReviewBlockReason(
                  catalog: widget.catalog,
                  set: widget.set,
                  stage: stage,
                  competencyId: id,
                  store: store,
                  now: (widget.clock ?? const SystemClock()).now(),
                )
                    case final String reason)
                  Text(reason),
              ],
            ),
          ),
    ];
  }

  Future<void> _openReview() async {
    final progress = widget.progress;
    if (progress == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PracticeRoundScreen(
          setId: widget.set.id,
          player: widget.player,
          catalog: widget.catalog,
          progress: progress,
          clock: widget.clock ?? const SystemClock(),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _open(int stage, {String? reviewCompetencyId}) async {
    final attempts = widget.progress?.book.attempts.length ?? 0;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StageRunScreen(
          set: widget.set,
          stage: stage,
          player: widget.player,
          catalog: widget.catalog,
          progress: widget.progress,
          clock: widget.clock ?? const SystemClock(),
          seed: stageSessionSeed(widget.set.id, stage, attempts),
          reviewCompetencyId: reviewCompetencyId,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  String _label(StageAccess access) {
    return switch (access) {
      StageAccess.open => 'Открыто',
      StageAccess.locked => 'Закрыто',
      StageAccess.soon => 'Скоро',
    };
  }
}
