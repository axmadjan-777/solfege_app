import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../coach/coach_layer.dart';
import '../../curriculum/data/curriculum_asset_source.dart';
import '../../curriculum/data/curriculum_catalog.dart';
import '../../curriculum/models/lesson.dart';
import '../../curriculum/models/practice_set.dart';
import '../audio/practice_audio_player.dart';
import '../audio/synthetic_practice_audio_player.dart';
import '../progress/clock.dart';
import '../progress/progress_store.dart';
import '../progress/progress_rules.dart';
import '../trainers/assessment.dart';
import '../trainers/error_queue.dart';
import '../trainers/stage_catalog.dart';
import '../widgets/practice_visuals.dart';
import '../trainers/minor_degree_dictation.dart';
import 'diagnostic_screen.dart';
import 'practice_round_screen.dart';

class PracticeMapScreen extends StatelessWidget {
  const PracticeMapScreen({
    super.key,
    this.catalog,
    this.isMastered,
    this.player,
    this.progress,
    this.clock,
  });

  final CurriculumCatalog? catalog;
  final bool Function(String competencyId)? isMastered;
  final PracticeAudioPlayer? player;
  final ProgressStore? progress;
  final Clock? clock;

  bool _mastered(String id) => isMastered?.call(id) ?? false;

  @override
  Widget build(BuildContext context) {
    if (catalog != null) {
      return _MapBody(
          catalog: catalog!,
          isMastered: _mastered,
          player: player,
          progress: progress,
          clock: clock);
    }
    return FutureBuilder<CurriculumCatalog>(
      future: const CurriculumAssetSource().load(),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return _MapBody(
            catalog: snapshot.data!,
            isMastered: _mastered,
            player: player,
            progress: progress,
            clock: clock,
          );
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Не удалось загрузить практику'));
        }
        return const Center(child: CircularProgressIndicator());
      },
    );
  }
}

class _MapBody extends StatefulWidget {
  const _MapBody({
    required this.catalog,
    required this.isMastered,
    required this.player,
    required this.progress,
    required this.clock,
  });

  final CurriculumCatalog catalog;
  final bool Function(String competencyId) isMastered;
  final PracticeAudioPlayer? player;
  final ProgressStore? progress;
  final Clock? clock;

  @override
  State<_MapBody> createState() => _MapBodyState();
}

class _MapBodyState extends State<_MapBody> {
  CurriculumCatalog get catalog => widget.catalog;
  bool isMastered(String id) => widget.isMastered(id);

  List<({PracticeSet set, bool open, int order})> _entriesInUnlockOrder() {
    final lessons = [...catalog.lessons]..sort(Lesson.compareByCourseOrder);
    return catalog.practiceSets.map((set) {
      final earlyIntervals = set.id == 'PR-03';
      final minorDictation = set.id == 'PR-02';
      final open = earlyIntervals ||
          (minorDictation && pr02CanStart(isMastered)) ||
          (set.mvpStatus.isMvp &&
              isTrainerOpen(
                  set: set, catalog: catalog, isMastered: isMastered));

      // Порядок задаёт последний обязательный урок. Для PR-02 учитываем и L06-03 вне MVP.
      final soon = !set.mvpStatus.isMvp && !minorDictation;
      final order = earlyIntervals
          ? -1
          : soon
              ? lessons.length
              : lessons.lastIndexWhere((lesson) =>
                  (lesson.mvpStatus.isMvp || minorDictation) &&
                  set.openedByLessonIds.contains(lesson.id));
      return (set: set, open: open, order: order);
    }).toList()
      ..sort((a, b) {
        if (a.open != b.open) return a.open ? -1 : 1;
        final byLesson = a.order.compareTo(b.order);
        return byLesson != 0 ? byLesson : a.set.id.compareTo(b.set.id);
      });
  }

  Future<void> _open(PracticeSet set) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => openPractice(
        setId: set.id,
        player: widget.player ?? SyntheticPracticeAudioPlayer(),
        catalog: catalog,
        progress: widget.progress,
        clock: widget.clock,
      ),
    ));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entriesInUnlockOrder();
    final mix = entries.where((e) => e.set.id == 'PR-15' && e.open).firstOrNull;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 20),
          children: [
            Padding(
              padding: practiceInset,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  CoachTarget(
                    id: 'practice-heading',
                    child: Text('Практика',
                        style: Theme.of(context).textTheme.displaySmall),
                  ),
                  if (mix != null)
                    ActionChip(
                      avatar: const Icon(Icons.shuffle_rounded, size: 18),
                      label: const Text('Микс'),
                      onPressed: () => _open(mix.set),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            for (final (index, entry) in entries.indexed) ...[
              if (index > 0) const SizedBox(height: 12),
              _PracticeCard(
                key: Key('map-${entry.set.id}'),
                set: entry.set,
                catalog: catalog,
                open: entry.open,
                progress: widget.progress,
                onOpen: () => _open(entry.set),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PracticeCard extends StatelessWidget {
  const _PracticeCard({
    super.key,
    required this.set,
    required this.catalog,
    required this.open,
    required this.progress,
    required this.onOpen,
  });

  final PracticeSet set;
  final CurriculumCatalog catalog;
  final bool open;
  final ProgressStore? progress;
  final VoidCallback onOpen;

  Widget get _icon => switch (set.id) {
        'PR-09' || 'PR-10' => const PracticeIcon(Icons.monitor_heart_outlined,
            color: AppColors.error),
        'PR-08' || 'PR-13' => const PracticeIcon(Icons.music_note_rounded,
            color: Color(0xFF8CDBFF)),
        'PR-06' || 'PR-07' => const PracticeIcon(Icons.queue_music_rounded),
        'PR-16' =>
          const PracticeIcon(Icons.history_rounded, color: AppColors.warning),
        'PR-15' => const PracticeIcon(Icons.shuffle_rounded),
        'PR-05' => const PracticeIcon(Icons.piano_outlined),
        'PR-14' => const PracticeIcon(Icons.mic_none_rounded),
        _ => const PracticeIcon(Icons.graphic_eq_rounded),
      };

  @override
  Widget build(BuildContext context) {
    final early = set.id == 'PR-03';
    final review = set.id == 'PR-16';
    final soon = !set.mvpStatus.isMvp && set.id != 'PR-02';
    final diagnostic = set.id == 'PR-08' || set.id == 'PR-09';
    final pending = review
        ? ErrorQueue.openTags(progress?.book.attempts ?? const []).length
        : 0;
    final badge = soon
        ? 'Скоро'
        : !open
            ? 'Закрыто'
            : review
                ? (pending == 0
                    ? 'Повторение · Очередь пуста'
                    : 'Повторение · Заданий: $pending')
                : 'Открыто';
    return Card(
      key: Key('practice-${set.id}'),
      shape: const RoundedRectangleBorder(),
      color: Colors.transparent,
      margin: EdgeInsets.zero,
      child: early
          ? _intervals(context)
          : Padding(
              padding: practiceInset,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    horizontalTitleGap: 14,
                    leading: _icon,
                    title: Text(review ? 'Работа над ошибками' : set.title),
                    subtitle: Text(badge),
                    enabled: open,
                    trailing: Icon(
                        open
                            ? Icons.chevron_right_rounded
                            : soon
                                ? Icons.schedule_rounded
                                : Icons.lock_outline_rounded,
                        size: 18),
                    onTap: open ? onOpen : null,
                  ),
                  if (diagnostic)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () {
                          final rules =
                              AssessmentRules.fromConfig(catalog.config.raw);
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => DiagnosticScreen(
                                  rules: rules, onFinished: (_) {}),
                            ),
                          );
                        },
                        child: const Text('Диагностика'),
                      ),
                    ),
                  const Divider(height: 1),
                ],
              ),
            ),
    );
  }

  Widget _intervals(BuildContext context) {
    final passed = progress?.book.passedStages[set.id]?.toSet() ?? <int>{};
    final offers = stageOffers(set, passed);
    final available = offers.where((o) => o.access == StageAccess.open).length;
    final locked = offers.where((o) => o.access == StageAccess.locked).length;
    final soon = offers.length - available - locked;
    final next = offers
        .where((o) => o.access == StageAccess.open && !passed.contains(o.stage))
        .firstOrNull;
    final caption =
        next == null ? 'Повторение' : 'Этап ${next.stage} из ${offers.length}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ListTile(
        contentPadding: EdgeInsets.zero,
        minVerticalPadding: 0,
        onTap: onOpen,
        title: PracticeHeading(
          title: set.title,
          caption: caption,
          action: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: onOpen,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(passed.isEmpty ? 'Начать' : 'Продолжить'),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Text('Открыто $available · Закрыто $locked · Скоро $soon',
            style: Theme.of(context).textTheme.bodyMedium),
      ),
      Padding(
        padding: practiceInset,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Тренировки', style: Theme.of(context).textTheme.titleLarge),
            TextButton(onPressed: onOpen, child: const Text('Все этапы  ›')),
          ],
        ),
      ),
    ]);
  }
}
