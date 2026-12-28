import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../curriculum/data/curriculum_catalog.dart';
import '../../theory/level0/level0_plan.dart';
import '../../theory/level0/level0_player.dart';
import '../audio/practice_audio_player.dart';
import '../audio/synthetic_practice_audio_player.dart';
import '../progress/clock.dart';
import '../progress/practice_attempt.dart';
import '../progress/progress_rules.dart';
import '../progress/progress_store.dart';
import '../trainers/error_queue.dart';
import '../widgets/practice_visuals.dart';
import 'practice_round_screen.dart';

/// PR-16. Пустая очередь не рисуется как ошибка.
/// Метка урока открывает этот урок. Верный повтор снимает метку.
class ErrorQueueScreen extends StatefulWidget {
  const ErrorQueueScreen({
    super.key,
    required this.store,
    required this.onColdReview,
    this.catalog,
    this.player,
    this.clock,
    this.skillTrack,
  });

  final ProgressStore store;
  final ValueChanged<String> onColdReview;
  final CurriculumCatalog? catalog;
  final PracticeAudioPlayer? player;
  final Clock? clock;
  final String? skillTrack;

  @override
  State<ErrorQueueScreen> createState() => _ErrorQueueScreenState();
}

class _ErrorQueueScreenState extends State<ErrorQueueScreen> {
  @override
  Widget build(BuildContext context) {
    final catalog = widget.catalog;
    final tags = catalog == null || widget.skillTrack == null
        ? ErrorQueue.openTags(widget.store.book.attempts)
        : ErrorQueue.openTagsOnTrack(
            attempts: widget.store.book.attempts,
            catalog: catalog,
            skillTrack: widget.skillTrack!,
          );
    if (catalog != null) {
      tags.removeWhere((tag) => !isReleasedTask(catalog, tag));
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Работа над ошибками')),
      body: ListView(
        children: [
          PracticeEmblem(
              tags.isEmpty ? Icons.done_all_rounded : Icons.history_rounded,
              success: tags.isEmpty,
              height: 170),
          if (tags.isEmpty)
            const Padding(
                padding: practiceInset,
                child: Text('Очередь пуста. Новых ошибок нет.',
                    textAlign: TextAlign.center)),
          for (final tag in tags)
            Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Card(
                    child: ListTile(
                  onTap: () => _open(tag),
                  leading: const PracticeIcon(Icons.refresh_rounded),
                  title: Text(_label(tag)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                ))),
        ],
      ),
    );
  }

  String _label(String tag) {
    final catalog = widget.catalog;
    if (catalog == null) return tag;
    final lesson = catalog.findLesson(tag);
    if (lesson != null) return lesson.title;
    for (final set in catalog.practiceSets) {
      if (set.id == tag) return set.title;
    }
    return tag;
  }

  Future<void> _open(String tag) async {
    final catalog = widget.catalog;
    if (catalog == null) {
      widget.onColdReview(tag);
      return;
    }
    final lesson = catalog.findLesson(tag);
    if (lesson != null) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (routeContext) => Level0Player(
            plan: Level0Plan.fromLesson(lesson),
            player: widget.player,
            onFinished: (result) {
              recordLessonResult(
                store: widget.store,
                catalog: catalog,
                lesson: lesson,
                correct: result.correct,
                total: result.total,
              );
            },
            summaryActions: (_) => FilledButton(
              onPressed: () => Navigator.of(routeContext).pop(),
              child: const Text('К работе над ошибками'),
            ),
          ),
        ),
      );
    } else if (catalog.practiceSets.any((set) => set.id == tag)) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => PracticeRoundScreen(
            setId: tag,
            player: widget.player ?? SyntheticPracticeAudioPlayer(),
            catalog: catalog,
            progress: widget.store,
            clock: widget.clock ?? const SystemClock(),
          ),
        ),
      );
    } else {
      widget.onColdReview(tag);
      return;
    }
    if (mounted) setState(() {});
  }
}
