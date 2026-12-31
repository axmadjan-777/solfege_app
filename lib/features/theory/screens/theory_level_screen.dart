import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/wave_field.dart';
import '../../coach/coach_layer.dart';
import '../../curriculum/data/curriculum_catalog.dart';
import '../../curriculum/models/lesson.dart';
import '../../practice/progress/progress_rules.dart';

bool showsOnTheoryList(Lesson lesson) => lesson.mvpStatus.isMvp;

class TheoryLevelScreen extends StatelessWidget {
  const TheoryLevelScreen({
    super.key,
    required this.catalog,
    required this.isMastered,
    this.needsReview,
    this.started,
    required this.onOpen,
    this.onRepair,
    this.reviewAction,
  });

  final CurriculumCatalog catalog;
  final bool Function(String competencyId) isMastered;
  final bool Function(String competencyId)? needsReview;
  final bool Function(String)? started;
  final ValueChanged<Lesson> onOpen;
  final ValueChanged<Lesson>? onRepair;
  final Widget? Function(Lesson)? reviewAction;

  LessonGate _gate(Lesson lesson) => lessonGate(
        lesson: lesson,
        catalog: catalog,
        isMastered: isMastered,
        needsReview: needsReview,
        alreadyStarted: started?.call(lesson.primaryCompetency) ?? false,
      );

  VoidCallback? _action(BuildContext context, Lesson lesson) {
    return switch (_gate(lesson)) {
      LessonGate.open => () {
          if (lesson.id == 'L00-01') {
            CoachScope.maybeOf(context)?.note('open-lesson');
          }
          onOpen(lesson);
        },
      LessonGate.repair when onRepair != null => () => onRepair!(lesson),
      _ => null,
    };
  }

  String _status(Lesson lesson) {
    switch (_gate(lesson)) {
      case LessonGate.open:
        return 'Открыто';
      case LessonGate.repair:
        return 'Повторение';
      case LessonGate.locked:
        final required = <String>[];
        for (final reference in lesson.prerequisites) {
          final id = reference.lessonId;
          if (id == null) continue;
          final previous = catalog.findLesson(id);
          if (previous != null && !isMastered(previous.primaryCompetency)) {
            required.add('«${previous.title}»');
          }
        }
        return required.isEmpty
            ? 'Закрыто'
            : 'Закрыто · Сначала освойте ${required.join(', ')}';
    }
  }

  Widget _row(BuildContext context, Lesson lesson, {bool inSheet = false}) {
    final action = _action(context, lesson);
    final locked = _gate(lesson) == LessonGate.locked;
    final color = lesson.order.isEven ? AppColors.primary : AppColors.coral;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 3),
      title: Text(lesson.title),
      subtitle: Text(
        _status(lesson),
        style: TextStyle(
          fontSize: 13,
          color: locked ? AppColors.textSecondary : AppColors.primary,
        ),
      ),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.center,
        child: Icon(
            switch (lesson.id) {
              'L00-02' => Icons.height_rounded,
              'L00-03' => Icons.short_text_rounded,
              _ => Icons.music_note_rounded,
            },
            color: color,
            size: 22),
      ),
      trailing: Icon(
        locked ? Icons.lock_outline_rounded : Icons.chevron_right_rounded,
        size: 19,
      ),
      enabled: action != null,
      onTap: inSheet && action != null
          ? () => Navigator.pop(context, lesson)
          : action,
    );
  }

  Future<void> _showMap(BuildContext context, List<Lesson> lessons) async {
    final picked = await showModalBottomSheet<Lesson>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: .85,
        child: ListView.builder(
          padding: const EdgeInsets.only(bottom: 24),
          itemCount: lessons.length,
          itemBuilder: (context, index) {
            final lesson = lessons[index];
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (index == 0 || lessons[index - 1].level != lesson.level)
                    _levelLabel(lesson.level),
                  _row(context, lesson, inSheet: true),
                ]);
          },
        ),
      ),
    );
    if (context.mounted && picked != null) _action(context, picked)?.call();
  }

  Widget _levelLabel(int level) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
        child: Text('Уровень $level',
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w600,
            )),
      );

  @override
  Widget build(BuildContext context) {
    final lessons = catalog.lessons.where(showsOnTheoryList).toList()
      ..sort(Lesson.compareByCourseOrder);
    if (lessons.isEmpty) return const Center(child: Text('Нет уроков'));
    final featured = lessons.firstWhere(
      (lesson) =>
          _gate(lesson) != LessonGate.locked &&
          !isMastered(lesson.primaryCompetency),
      orElse: () => lessons.first,
    );
    final rest = lessons.where((lesson) => lesson != featured).toList();
    final onTap = _action(context, featured);
    final theme = Theme.of(context).textTheme;
    final hero = InkWell(
      onTap: onTap,
      child: Column(children: [
        WaveField(
          height: (MediaQuery.sizeOf(context).height * .32).clamp(170, 272),
          open: true,
          child: WavePlayButton(
            onPressed: onTap,
            size: 90,
            label: featured.title,
          ),
        ),
        Text(
          'УРОК ${featured.order.toString().padLeft(2, '0')}',
          style: theme.labelMedium?.copyWith(
            color: AppColors.primary,
            letterSpacing: 1.6,
            fontWeight: FontWeight.w700,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(26, 10, 26, 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 350),
            child: Text(featured.title,
                textAlign: TextAlign.center,
                style:
                    theme.headlineSmall?.copyWith(fontSize: 34, height: 1.12)),
          ),
        ),
        if (_gate(featured) != LessonGate.open) Text(_status(featured)),
      ]),
    );
    return ListView.separated(
      padding: const EdgeInsets.only(top: 18, bottom: 32),
      itemCount: lessons.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final lesson = index == 0 ? featured : rest[index - 1];
        final review = _gate(lesson) == LessonGate.open
            ? reviewAction?.call(lesson)
            : null;
        return Card(
          key: Key('lesson-${lesson.id}'),
          margin: EdgeInsets.zero,
          color: Colors.transparent,
          elevation: 0,
          shape: const RoundedRectangleBorder(),
          child: index == 0
              ? Column(children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Row(children: [
                      Expanded(
                          child: Text('Теория', style: theme.displaySmall)),
                      TextButton(
                        style: TextButton.styleFrom(
                          backgroundColor: AppColors.surface,
                          foregroundColor: AppColors.textPrimary,
                          side: const BorderSide(color: AppColors.border),
                        ),
                        onPressed: () => _showMap(context, lessons),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text('Уровень ${featured.level}'),
                          const SizedBox(width: 8),
                          const Icon(Icons.format_list_bulleted_rounded,
                              size: 18),
                        ]),
                      ),
                    ]),
                  ),
                  if (featured.id == 'L00-01')
                    CoachTarget(id: 'lesson-first', child: hero)
                  else
                    hero,
                  if (review != null) review,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 15, 16, 0),
                    child: Row(children: [
                      Expanded(
                          child: Text(
                              featured == lessons.first
                                  ? 'Дальше'
                                  : 'Все уроки',
                              style: theme.titleLarge)),
                      TextButton.icon(
                        onPressed: () => _showMap(context, lessons),
                        label: Text(
                            featured == lessons.first ? 'Все уроки' : 'Карта'),
                        iconAlignment: IconAlignment.end,
                        icon: const Icon(Icons.chevron_right_rounded, size: 17),
                      ),
                    ]),
                  ),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if ((index == 1 ? featured : rest[index - 2]).level !=
                      lesson.level)
                    _levelLabel(lesson.level),
                  if (lesson.id == 'L00-01')
                    CoachTarget(
                        id: 'lesson-first', child: _row(context, lesson))
                  else
                    _row(context, lesson),
                  if (review != null) review,
                  const Divider(indent: 24, endIndent: 24),
                ]),
        );
      },
    );
  }
}
