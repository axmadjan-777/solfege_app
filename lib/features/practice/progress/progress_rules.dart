import '../../curriculum/data/curriculum_catalog.dart';
import '../../curriculum/models/lesson.dart';
import '../../curriculum/models/practice_set.dart';
import '../trainers/error_queue.dart';
import '../trainers/stage_catalog.dart';
import 'attempt.dart';
import 'progress_store.dart' show ProgressBook;

/// Шаг `interval_days`: ошибка назад, успешный перенос вперёд.
class ReviewStep {
  const ReviewStep({required this.index, required this.dueAt});

  final int index;
  final DateTime dueAt;

  static ReviewStep advance({
    required List<int> intervalDays,
    required int index,
    required DateTime now,
    required bool incorrect,
    required bool transfer,
  }) {
    var next = index;
    if (incorrect) {
      next = index > 0 ? index - 1 : 0;
    } else if (transfer) {
      next = index + 1 < intervalDays.length ? index + 1 : index;
    }
    return ReviewStep(
        index: next, dueAt: now.add(Duration(days: intervalDays[next])));
  }
}

class MasteryDecision {
  const MasteryDecision(
      {required this.status, required this.markedProvisionalAt});

  final CompetencyStatus status;
  final DateTime? markedProvisionalAt;

  /// Потолок тренировочной сессии — `provisionally_passed`.
  /// `mastered` ставит только cold review после минимальной задержки из политики.
  static MasteryDecision evaluate({
    required CompetencyStatus current,
    required DateTime? provisionalAt,
    required List<AttemptRecord> attempts,
    required DateTime now,
    required bool coldReview,
    required double immediateMinAccuracy,
    required int immediateWindow,
    required int immediateMaxCriticalErrors,
    required double delayedMinAccuracy,
    required int delayedMinItems,
    required double demotionAccuracyBelow,
    required int demotionWindow,
    Duration minimumDelay = const Duration(hours: 20),
  }) {
    if (coldReview) {
      if (current != CompetencyStatus.provisionallyPassed ||
          provisionalAt == null) {
        return MasteryDecision(
            status: current, markedProvisionalAt: provisionalAt);
      }
      final due = provisionalAt.add(minimumDelay);
      final coldAttempts = _currentColdReview(attempts)
          .where((answer) =>
              !answer.createdAt.isBefore(due) && !answer.createdAt.isAfter(now))
          .toList();
      final coldAccuracy = _sessionAccuracy(coldAttempts);
      final coldCount = coldAttempts.length;
      final complete = coldCount >= delayedMinItems && coldAccuracy != null;
      if (complete && coldAccuracy >= delayedMinAccuracy) {
        return MasteryDecision(
            status: CompetencyStatus.mastered,
            markedProvisionalAt: provisionalAt);
      }
      if (complete) {
        return const MasteryDecision(
            status: CompetencyStatus.needsReview, markedProvisionalAt: null);
      }
      return MasteryDecision(
          status: current, markedProvisionalAt: provisionalAt);
    }

    final demoted = _recentAccuracy(attempts, demotionWindow);
    if (demoted != null && demoted < demotionAccuracyBelow) {
      return const MasteryDecision(
          status: CompetencyStatus.needsReview, markedProvisionalAt: null);
    }

    final window = _last(attempts, immediateWindow);
    final accuracy = _recentAccuracy(attempts, immediateWindow);
    final critical = window.where((a) => a.critical && !a.isCorrect).length;
    if (window.length >= immediateWindow &&
        accuracy != null &&
        accuracy >= immediateMinAccuracy &&
        critical <= immediateMaxCriticalErrors) {
      final capped = current == CompetencyStatus.mastered
          ? CompetencyStatus.mastered
          : CompetencyStatus.provisionallyPassed;
      return MasteryDecision(
        status: capped,
        markedProvisionalAt: current == CompetencyStatus.provisionallyPassed ||
                current == CompetencyStatus.mastered
            ? provisionalAt ?? now
            : now,
      );
    }

    if (current == CompetencyStatus.locked) {
      return MasteryDecision(
          status: CompetencyStatus.practicing,
          markedProvisionalAt: provisionalAt);
    }
    return MasteryDecision(status: current, markedProvisionalAt: provisionalAt);
  }

  static List<AttemptRecord> _currentColdReview(List<AttemptRecord> attempts) {
    final cold = attempts.where((attempt) => attempt.coldReview).toList();
    if (cold.isEmpty) return const [];
    final sessionId = cold.last.sessionId;
    return cold.where((attempt) => attempt.sessionId == sessionId).toList();
  }

  static List<AttemptRecord> _last(List<AttemptRecord> attempts, int count) {
    if (attempts.length <= count) return attempts;
    return attempts.sublist(attempts.length - count);
  }

  static double? _recentAccuracy(List<AttemptRecord> attempts, int count) {
    final window = _last(attempts, count);
    if (window.length < count) return null;
    final correct = window.where((a) => a.isCorrect).length;
    return correct / window.length;
  }

  static double? _sessionAccuracy(Iterable<AttemptRecord> attempts) {
    final list = attempts.toList();
    if (list.isEmpty) return null;
    return list.where((a) => a.isCorrect).length / list.length;
  }
}

class StabilityUpdate {
  const StabilityUpdate._();

  static Stability addSession({
    required Stability current,
    required DateTime at,
    required String tonality,
    required bool successful,
  }) {
    if (!successful) return current;
    final previous = current.sessions.isEmpty ? null : current.sessions.last.at;
    if (previous != null &&
        at.difference(previous) < const Duration(hours: 20)) {
      return current;
    }
    return current.add(StabilitySession(at: at, tonality: tonality));
  }
}

enum LessonGate { open, locked, repair }

/// Три `needs_review` на линии навыка закрывают новый урок: ученик остаётся на повторении.
LessonGate lessonGate({
  required Lesson lesson,
  required CurriculumCatalog catalog,
  required bool Function(String competencyId) isMastered,
  bool Function(String competencyId)? needsReview,
  bool alreadyStarted = false,
}) {
  if (!isLessonOpen(lesson: lesson, catalog: catalog, isMastered: isMastered)) {
    return LessonGate.locked;
  }
  if (needsReview == null ||
      alreadyStarted ||
      isMastered(lesson.primaryCompetency) ||
      needsReview(lesson.primaryCompetency)) {
    return LessonGate.open;
  }
  final waiting = catalog.competencies
      .where((competency) =>
          competency.skillTrack == lesson.skillTrack &&
          needsReview(competency.id) &&
          _hasReleasedExercise(catalog, competency.id))
      .length;
  if (ErrorQueue.repairInsteadOfNewLesson(waiting)) return LessonGate.repair;
  return LessonGate.open;
}

bool _hasReleasedExercise(CurriculumCatalog catalog, String id) =>
    catalog.lessons
        .any((l) => l.mvpStatus.isMvp && l.primaryCompetency == id) ||
    catalog.practiceSets.any((set) =>
        stageSessionSetIds.contains(set.id) &&
        set.mvpStatus.isMvp &&
        set.stages
            .any((s) => _inRelease(set, s) && s.competencyIds.contains(id)));

bool _inRelease(PracticeSet set, PracticeStage stage) =>
    stage.mvpStatus.isMvp &&
    stageUnavailableReason(set.id, stage.stage) == null;

/// Урок открыт, когда `primary_competency` каждой предпосылки-урока в `mastered`.
bool isLessonOpen({
  required Lesson lesson,
  required CurriculumCatalog catalog,
  required bool Function(String competencyId) isMastered,
}) {
  if (!lesson.mvpStatus.isMvp) return false;
  for (final ref in lesson.prerequisites) {
    final earlierId = ref.lessonId;
    if (earlierId == null) continue;
    final earlier = catalog.findLesson(earlierId);
    if (earlier == null || !isMastered(earlier.primaryCompetency)) return false;
  }
  return true;
}

/// Уроки вне текущего релиза не блокируют тренажёр.
Lesson? firstPendingPracticeLesson({
  required PracticeSet set,
  required CurriculumCatalog catalog,
  required bool Function(String competencyId) isMastered,
}) {
  for (final lessonId in set.openedByLessonIds) {
    final lesson = catalog.findLesson(lessonId);
    if (lesson == null || !lesson.mvpStatus.isMvp) continue;
    if (!isMastered(lesson.primaryCompetency)) return lesson;
  }
  return null;
}

bool isTrainerOpen({
  required PracticeSet set,
  required CurriculumCatalog catalog,
  required bool Function(String competencyId) isMastered,
}) =>
    firstPendingPracticeLesson(
        set: set, catalog: catalog, isMastered: isMastered) ==
    null;

/// У сервисных разделов нет отдельных экранов нумерованных этапов.
bool inPracticeRelease(PracticeSet set) =>
    set.mvpStatus.isMvp &&
    (set.id == 'PR-15' ||
        set.id == 'PR-16' ||
        (stageSessionSetIds.contains(set.id) &&
            set.stages.any((s) => _inRelease(set, s))));

/// Микс и очередь ошибок могут ссылаться на прежние, уже отложенные задания.
bool isReleasedTask(CurriculumCatalog catalog, String id) {
  final lesson = catalog.findLesson(id);
  if (lesson != null) return lesson.mvpStatus.isMvp;
  if (!stageSessionSetIds.contains(id)) return false;
  return catalog.practiceSets
      .any((set) => set.id == id && inPracticeRelease(set));
}

/// Один и тот же доступ с карты практики и с экрана итога урока.
bool canOpenPractice({
  required PracticeSet set,
  required CurriculumCatalog catalog,
  required bool Function(String competencyId) isMastered,
}) {
  return inPracticeRelease(set) &&
      (set.id == 'PR-03' ||
          isTrainerOpen(set: set, catalog: catalog, isMastered: isMastered));
}

/// A correct last answer can close an error tag before the skill recovers.
List<String> repairTopics(CurriculumCatalog catalog, ProgressBook book,
    {String? track}) {
  final tags = ErrorQueue.openTags(book.attempts)
      .where((tag) =>
          isReleasedTask(catalog, tag) &&
          (track == null || ErrorQueue.trackOf(catalog, tag) == track))
      .toSet();
  for (final entry in book.competencies.entries) {
    if (entry.value.status != CompetencyStatus.needsReview) continue;
    final skill = entry.key;
    final lesson = catalog.lessons
        .where((l) => l.mvpStatus.isMvp && l.primaryCompetency == skill)
        .firstOrNull;
    if (lesson != null) {
      if (track == null || lesson.skillTrack == track) tags.add(lesson.id);
      continue;
    }
    for (final set in catalog.practiceSets) {
      if (!isReleasedTask(catalog, set.id)) continue;
      if (set.stages
          .any((s) => _inRelease(set, s) && s.competencyIds.contains(skill))) {
        if (track == null || catalog.competency(skill).skillTrack == track) {
          tags.add(set.id);
        }
        break;
      }
    }
  }
  return tags.toList();
}
