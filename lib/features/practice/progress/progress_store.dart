import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../curriculum/models/curriculum_config.dart';
import 'attempt.dart';
import 'clock.dart';
import 'error_return.dart';
import 'progress_rules.dart';

class CompetencySnapshot {
  const CompetencySnapshot({
    required this.status,
    required this.stability,
    required this.intervalStep,
    required this.dueAt,
    required this.provisionalAt,
  });

  final CompetencyStatus status;
  final Stability stability;
  final int intervalStep;
  final DateTime? dueAt;
  final DateTime? provisionalAt;

  Map<String, Object?> toJson() => {
        'status': status.id,
        'stability': [
          for (final session in stability.sessions) session.toJson()
        ],
        'interval_step': intervalStep,
        'due_at': dueAt?.toUtc().toIso8601String(),
        'provisional_at': provisionalAt?.toUtc().toIso8601String(),
      };

  factory CompetencySnapshot.fromJson(Map<String, dynamic> json) =>
      CompetencySnapshot(
        status: CompetencyStatus.parse(json['status'] as String),
        stability: Stability(
          sessions: [
            for (final session in json['stability'] as List)
              StabilitySession.fromJson(
                Map<String, dynamic>.from(session as Map),
              ),
          ],
        ),
        intervalStep: json['interval_step'] as int,
        dueAt: json['due_at'] == null
            ? null
            : DateTime.parse(json['due_at'] as String),
        provisionalAt: json['provisional_at'] == null
            ? null
            : DateTime.parse(json['provisional_at'] as String),
      );
}

/// Последний законченный раунд, включая ответы без оценки компетенции.
class StageReport {
  StageReport({
    required this.passed,
    required List<String> answers,
    required List<bool> correct,
    required List<int> responseMs,
  })  : answers = List.unmodifiable(answers),
        correct = List.unmodifiable(correct),
        responseMs = List.unmodifiable(responseMs) {
    if (answers.length != correct.length ||
        answers.length != responseMs.length) {
      throw ArgumentError('Для каждого ответа нужны оценка и время');
    }
  }

  final bool passed;
  final List<String> answers;
  final List<bool> correct;
  final List<int> responseMs;

  Map<String, Object?> toJson() => {
        'passed': passed,
        'answers': answers,
        'correct': correct,
        'response_ms': responseMs,
      };

  factory StageReport.fromJson(Map<String, dynamic> json) => StageReport(
        passed: json['passed'] as bool,
        answers: (json['answers'] as List).cast<String>(),
        correct: (json['correct'] as List).cast<bool>(),
        responseMs: (json['response_ms'] as List).cast<int>(),
      );
}

class ProgressBook {
  const ProgressBook({
    required this.userId,
    required this.competencies,
    required this.attempts,
    this.returns = const [],
    this.passedStages = const <String, List<int>>{},
    this.stageReports = const <String, StageReport>{},
  });

  final String userId;
  final Map<String, CompetencySnapshot> competencies;
  final List<AttemptRecord> attempts;
  final List<ScheduledReturn> returns;

  /// Сданные стадии тренажёра: `PR-01` → `[1, 2]`.
  final Map<String, List<int>> passedStages;
  final Map<String, StageReport> stageReports;

  ProgressBook copyWith({
    Map<String, CompetencySnapshot>? competencies,
    List<AttemptRecord>? attempts,
    List<ScheduledReturn>? returns,
    Map<String, List<int>>? passedStages,
    Map<String, StageReport>? stageReports,
  }) {
    return ProgressBook(
      userId: userId,
      competencies: competencies ?? this.competencies,
      attempts: attempts ?? this.attempts,
      returns: returns ?? this.returns,
      passedStages: passedStages ?? this.passedStages,
      stageReports: stageReports ?? this.stageReports,
    );
  }

  Map<String, Object?> toJson() => {
        'user_id': userId,
        'competencies': {
          for (final e in competencies.entries) e.key: e.value.toJson(),
        },
        'attempts': [for (final attempt in attempts) attempt.toJson()],
        'returns': [for (final item in returns) item.toJson()],
        'passed_stages': passedStages,
        if (stageReports.isNotEmpty)
          'stage_reports': {
            for (final e in stageReports.entries) e.key: e.value.toJson(),
          },
      };

  factory ProgressBook.fromJson(Map<String, dynamic> json) => ProgressBook(
        userId: json['user_id'] as String? ?? 'local',
        competencies: {
          for (final entry in (json['competencies'] as Map).entries)
            entry.key as String: CompetencySnapshot.fromJson(
              Map<String, dynamic>.from(entry.value as Map),
            ),
        },
        attempts: [
          for (final attempt in json['attempts'] as List)
            AttemptRecord.fromJson(Map<String, dynamic>.from(attempt as Map)),
        ],
        returns: [
          for (final item in json['returns'] as List? ?? const [])
            ScheduledReturn.fromJson(Map<String, dynamic>.from(item as Map)),
        ],
        passedStages: {
          for (final entry
              in (json['passed_stages'] as Map? ?? const <String, dynamic>{})
                  .entries)
            entry.key as String: [
              for (final value in entry.value as List) (value as num).toInt(),
            ],
        },
        stageReports: {
          for (final entry
              in (json['stage_reports'] as Map? ?? const {}).entries)
            entry.key as String: StageReport.fromJson(
              Map<String, dynamic>.from(entry.value as Map),
            ),
        },
      );

  static ProgressBook empty({String userId = 'local'}) =>
      ProgressBook(userId: userId, competencies: {}, attempts: []);
}

/// Правила отдельной компетенции для составного задания.
class CompetencyProgressPolicy {
  const CompetencyProgressPolicy({required this.rules, required this.policy});

  final MasteryRules rules;
  final ReviewPolicy policy;
}

class SessionDraft {
  const SessionDraft({
    required this.competencyId,
    required this.sessionId,
    required this.correct,
    required this.policy,
    required this.tonality,
    this.critical = const [],
    this.coldReview = false,
    this.transfer = false,
    this.errorTag = '',
    this.itemSignature = 'item',
    this.competencyIds,
    this.competencyPolicies = const {},
    this.responseMs = const [],
    this.replays = 0,
  });

  final String competencyId;
  final String sessionId;
  final List<bool> correct;
  final ReviewPolicy policy;
  final String tonality;
  final List<bool> critical;
  final bool coldReview;
  final bool transfer;
  final String errorTag;
  final String itemSignature;
  final List<String>? competencyIds;
  final Map<String, CompetencyProgressPolicy> competencyPolicies;
  final List<int> responseMs;
  final int replays;
}

abstract interface class ProgressStore {
  ProgressBook get book;

  CompetencySnapshot snapshot(String competencyId);

  void recordSession(SessionDraft session);

  void scheduleNextDayReturn(String tag);

  void scheduleReturnInDays(String tag, int days);

  void markStagePassed(String setId, int stage);

  void finishStage(String setId, int stage, StageReport report);

  List<String> openErrorTags();
}

class MemoryProgressStore implements ProgressStore {
  MemoryProgressStore({
    required this.clock,
    required this.rules,
    ProgressBook? book,
    this.userId = 'local',
  }) : book = book ?? ProgressBook.empty(userId: userId);

  final Clock clock;
  final MasteryRules rules;
  @override
  ProgressBook book;
  final String userId;

  @override
  CompetencySnapshot snapshot(String competencyId) {
    return book.competencies[competencyId] ??
        const CompetencySnapshot(
          status: CompetencyStatus.locked,
          stability: Stability(),
          intervalStep: 0,
          dueAt: null,
          provisionalAt: null,
        );
  }

  @override
  void recordSession(SessionDraft session) {
    if (session.correct.isEmpty) return;
    final ids =
        (session.competencyIds ?? [session.competencyId]).toSet().toList();
    if (ids.isEmpty || !ids.contains(session.competencyId)) {
      throw ArgumentError(
          'Список компетенций должен содержать основную компетенцию');
    }
    final now = clock.now();
    final fresh = <AttemptRecord>[
      for (var i = 0; i < session.correct.length; i++)
        AttemptRecord(
          competencyId: session.competencyId,
          sessionId: session.sessionId,
          itemSignature: '${session.itemSignature}-$i',
          errorTag: session.errorTag,
          competencyIds: ids,
          isCorrect: session.correct[i],
          responseMs: i < session.responseMs.length ? session.responseMs[i] : 0,
          hintsUsed: 0,
          replays: session.replays,
          confidence: null,
          createdAt: now,
          tonality: session.tonality,
          critical: i < session.critical.length && session.critical[i],
          coldReview: session.coldReview,
          transfer: session.transfer,
        ),
    ];
    final attempts = [...book.attempts, ...fresh];
    final competencies =
        Map<String, CompetencySnapshot>.from(book.competencies);
    for (final id in ids) {
      final current = snapshot(id);
      final profile = session.competencyPolicies[id];
      final evidenceRules = profile?.rules ?? rules;
      final policy = profile?.policy ?? session.policy;
      final mine = attempts
          .where((a) => a.competencyId == id || a.competencyIds.contains(id))
          .toList();
      final decision = MasteryDecision.evaluate(
        current: current.status,
        provisionalAt: current.provisionalAt,
        attempts: mine,
        now: now,
        coldReview: session.coldReview,
        immediateMinAccuracy: evidenceRules.immediateMinAccuracy,
        immediateWindow: evidenceRules.immediateWindow,
        immediateMaxCriticalErrors: evidenceRules.immediateMaxCriticalErrors,
        delayedMinAccuracy: evidenceRules.delayedMinAccuracy,
        delayedMinItems: evidenceRules.delayedMinItems,
        demotionAccuracyBelow: evidenceRules.demotionAccuracyBelow,
        demotionWindow: evidenceRules.demotionWindow,
        minimumDelay: profile == null
            ? const Duration(hours: 20)
            : Duration(hours: policy.firstDelayRangeHours.$1),
      );
      final accuracy = fresh.where((a) => a.isCorrect).length / fresh.length;
      final stability = StabilityUpdate.addSession(
        current: current.stability,
        at: now,
        tonality: session.tonality,
        successful: accuracy >= evidenceRules.delayedMinAccuracy,
      );
      final step = ReviewStep.advance(
        intervalDays: policy.intervalDays,
        index: current.intervalStep,
        now: now,
        incorrect: accuracy < evidenceRules.delayedMinAccuracy,
        transfer:
            session.transfer && accuracy >= evidenceRules.delayedMinAccuracy,
      );
      competencies[id] = CompetencySnapshot(
        status: decision.status,
        stability: stability,
        intervalStep: step.index,
        dueAt: step.dueAt,
        provisionalAt: decision.markedProvisionalAt,
      );
    }
    book = book.copyWith(competencies: competencies, attempts: attempts);
  }

  @override
  void scheduleNextDayReturn(String tag) => scheduleReturnInDays(tag, 1);

  @override
  void scheduleReturnInDays(String tag, int days) {
    book = book.copyWith(
      returns: scheduleAfter(
        current: book.returns,
        tag: tag,
        at: clock.now(),
        days: days,
      ),
    );
  }

  Map<String, List<int>> _withPass(String setId, int stage) {
    final stages = book.passedStages[setId] ?? const <int>[];
    if (stages.contains(stage)) return book.passedStages;
    return {
      ...book.passedStages,
      setId: [...stages, stage]
    };
  }

  @override
  void markStagePassed(String setId, int stage) {
    book = book.copyWith(passedStages: _withPass(setId, stage));
  }

  @override
  void finishStage(String setId, int stage, StageReport report) {
    book = book.copyWith(
      stageReports: {...book.stageReports, '$setId/$stage': report},
      passedStages: report.passed ? _withPass(setId, stage) : null,
    );
  }

  @override
  List<String> openErrorTags() {
    final latest = <String, bool>{};
    for (final attempt in book.attempts) {
      if (attempt.errorTag.isEmpty) continue;
      latest[attempt.errorTag] = attempt.isCorrect;
    }
    return [
      for (final entry in latest.entries)
        if (!entry.value) entry.key,
    ];
  }
}

class SharedPreferencesProgressStore implements ProgressStore {
  SharedPreferencesProgressStore({
    required SharedPreferences preferences,
    required this.clock,
    required this.rules,
    this.userId = 'local',
    this.storageKey = 'practice_progress_v1',
  }) : _preferences = preferences {
    final raw = _preferences.getString(storageKey);
    _memory = MemoryProgressStore(
      clock: clock,
      rules: rules,
      userId: userId,
      book: raw == null
          ? ProgressBook.empty(userId: userId)
          : ProgressBook.fromJson(jsonDecode(raw) as Map<String, dynamic>),
    );
  }

  final SharedPreferences _preferences;
  final Clock clock;
  final MasteryRules rules;
  final String userId;
  final String storageKey;
  late MemoryProgressStore _memory;

  @override
  ProgressBook get book => _memory.book;

  @override
  CompetencySnapshot snapshot(String competencyId) =>
      _memory.snapshot(competencyId);

  @override
  void recordSession(SessionDraft session) {
    _memory.recordSession(session);
    _preferences.setString(storageKey, jsonEncode(book.toJson()));
  }

  @override
  void scheduleNextDayReturn(String tag) => scheduleReturnInDays(tag, 1);

  @override
  void scheduleReturnInDays(String tag, int days) {
    _memory.scheduleReturnInDays(tag, days);
    _preferences.setString(storageKey, jsonEncode(book.toJson()));
  }

  @override
  void markStagePassed(String setId, int stage) {
    _memory.markStagePassed(setId, stage);
    _preferences.setString(storageKey, jsonEncode(book.toJson()));
  }

  @override
  void finishStage(String setId, int stage, StageReport report) {
    _memory.finishStage(setId, stage, report);
    _preferences.setString(storageKey, jsonEncode(book.toJson()));
  }

  @override
  List<String> openErrorTags() => _memory.openErrorTags();
}
