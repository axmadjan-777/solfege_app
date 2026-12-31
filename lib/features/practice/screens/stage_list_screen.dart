import 'dart:async';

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

/// Список стадий тренажёра. Вне MVP — «Скоро», следующая ждёт сдачи предыдущей.
class StageListScreen extends StatefulWidget {
  const StageListScreen({
    super.key,
    required this.set,
    required this.player,
    required this.catalog,
    this.progress,
    this.clock,
    this.targetStage,
  });

  final PracticeSet set;
  final PracticeAudioPlayer player;
  final CurriculumCatalog catalog;
  final ProgressStore? progress;
  final Clock? clock;
  final int? targetStage;

  @override
  State<StageListScreen> createState() => _StageListScreenState();
}

class _StageListScreenState extends State<StageListScreen> {
  Timer? _refresh;
  DateTime? _nextRefresh;

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  Set<int> get _passed {
    final stages = widget.progress?.book.passedStages[widget.set.id];
    if (stages == null) return const {};
    return stages.toSet();
  }

  @override
  Widget build(BuildContext context) {
    _refresh?.cancel();
    _nextRefresh = null;
    final passed = _passed;
    final offers = stageOffers(widget.set, passed);
    final released = offers.where((o) => o.access != StageAccess.soon).length;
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
              caption:
                  'В курсе: $released · Скоро: ${offers.length - released}',
            ),
            if (widget.targetStage == 2 &&
                widget.set.id == 'PR-03' &&
                !passed.contains(1))
              const Padding(
                  padding: EdgeInsets.fromLTRB(24, 0, 24, 16),
                  child: Text(
                      'Чтобы тренировать терции, пройдите первый этап «Шире или уже».'))
            else if (current != null &&
                passed.isEmpty &&
                widget.progress != null)
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Text('Повторение станет доступно после сдачи этапа.'),
              ),
            for (final (i, offer) in offers.indexed) ...[
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                child: _stage(
                  offer,
                  selected: offer == current,
                  passed: offer.access == StageAccess.open &&
                      passed.contains(offer.stage),
                  previous: offers
                      .take(i)
                      .where((o) => o.access != StageAccess.soon)
                      .lastOrNull,
                ),
              ),
              if (offer.access == StageAccess.open) _lastReport(offer),
              if (offer.access == StageAccess.open &&
                  passed.contains(offer.stage))
                ..._reviewActions(offer.stage),
            ],
          ],
        ),
      ),
    );
  }

  Widget _lastReport(StageOffer offer) {
    final id = '${widget.set.id}/${offer.stage}';
    final report = widget.progress?.book.stageReports[id];
    if (report == null) return const SizedBox.shrink();
    final spec = widget.set.stages.firstWhere((s) => s.stage == offer.stage);
    final median = spec.pass['metric'] == 'median_response_ms'
        ? medianResponseMs(report.responseMs)
        : null;
    final count = report.correct.where((ok) => ok).length;
    final total = report.answers.length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: Key('stage-result-$id'),
          icon: const Icon(Icons.history_rounded, size: 18),
          label: Text('Последний результат · $count из $total'),
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            showDragHandle: true,
            useSafeArea: true,
            builder: (context) => SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                children: [
                  Text(offer.title,
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(
                      '${report.passed ? "Этап пройден" : "Пока не сдано"} · $count из $total'),
                  if (median != null)
                    Text(
                        'Медиана ответа · ${median.round()} мс из допустимых ${spec.pass['threshold_ms']} мс'),
                  const Divider(),
                  for (final (i, answer) in report.answers.indexed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Text('${i + 1}'),
                      title: Text(answer),
                      subtitle: Text(report.correct[i] ? 'Верно' : 'Ошибка'),
                      trailing: Text('${report.responseMs[i]} мс'),
                    ),
                ],
              ),
            ),
          ),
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
    final label = passed && available
        ? 'Пройдено · Повторить тренировку'
        : _label(offer.access);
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

  Iterable<Widget> _reviewActions(int stage) sync* {
    final store = widget.progress;
    if (store == null) return;
    final spec = widget.set.stages.firstWhere((item) => item.stage == stage);
    final now = (widget.clock ?? const SystemClock()).now();
    for (final id in spec.competencyIds) {
      final snapshot = store.snapshot(id);
      if (snapshot.status != CompetencyStatus.provisionallyPassed) continue;
      final reason = stageReviewBlockReason(
        catalog: widget.catalog,
        set: widget.set,
        stage: stage,
        competencyId: id,
        store: store,
        now: now,
      );
      if (reason != null && snapshot.provisionalAt != null) {
        final profile = stageCompetencyPolicy(
            catalog: widget.catalog, stage: spec, competencyId: id);
        _refreshAt(now, stageReviewAt(profile, snapshot.provisionalAt!));
      }
      yield Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextButton(
              key: Key('stage-review-${widget.set.id}-$stage-$id'),
              onPressed: reason == null
                  ? () => _open(stage, reviewCompetencyId: id)
                  : null,
              child: Text(stageReviewTitle(widget.catalog, spec, id)),
            ),
            if (reason != null) Text(reason),
          ],
        ),
      );
    }
  }

  // Refresh only while a countdown is visible, including the final partial minute.
  void _refreshAt(DateTime now, DateTime readyAt) {
    if (!readyAt.isAfter(now)) return;
    final minute = now.add(const Duration(minutes: 1));
    final next = readyAt.isBefore(minute) ? readyAt : minute;
    if (_nextRefresh != null && !next.isBefore(_nextRefresh!)) return;
    _refresh?.cancel();
    _nextRefresh = next;
    _refresh = Timer(next.difference(now), () {
      if (mounted) setState(() {});
    });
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
