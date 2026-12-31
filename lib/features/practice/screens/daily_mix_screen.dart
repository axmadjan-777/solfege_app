import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../progress/clock.dart';
import '../progress/error_return.dart';
import '../trainers/daily_mix.dart';
import '../widgets/practice_visuals.dart';

/// Сводка плана. Если передан `taskBuilder`, «Начать» проводит задания по одному.
class DailyMixScreen extends StatefulWidget {
  const DailyMixScreen({
    super.key,
    required this.plan,
    this.taskBuilder,
    this.clock,
    this.sessionLimit,
    this.onSameSessionReturn,
    this.dueNow = const <String>{},
    this.onDueAnswer,
    this.successDays = 3,
    this.titleOf,
  });

  final DailyMixPlan plan;
  final Widget Function(MixItem item, ValueChanged<bool> onAnswered)?
      taskBuilder;
  final Clock? clock;
  final Duration? sessionLimit;
  final void Function(String tag)? onSameSessionReturn;
  final Set<String> dueNow;
  final void Function(String tag, bool correct)? onDueAnswer;
  final int successDays;
  final String Function(String id)? titleOf;

  @override
  State<DailyMixScreen> createState() => _DailyMixScreenState();
}

class _DailyMixScreenState extends State<DailyMixScreen> {
  Widget? _activeTask;
  var _started = false;
  var _index = 0;
  var _answered = false;
  bool? _lastCorrect;
  var _replay = 0;
  var _correct = 0;
  var _completed = 0;
  var _stoppedForTime = false;
  DateTime? _startedAt;
  final _tomorrow = <String>[];
  final _later = <String>[];
  late List<MixItem> _items;

  @override
  void initState() {
    super.initState();
    _items = [...widget.plan.items];
  }

  bool get _finished => _started && _index >= _items.length;

  bool get _returnItem => _index >= widget.plan.items.length;

  bool get _timeUp {
    final start = _startedAt;
    final clock = widget.clock;
    final limit = widget.sessionLimit;
    if (start == null || clock == null || limit == null) return false;
    return !clock.now().isBefore(start.add(limit));
  }

  void _accept(bool correct) {
    if (_answered) return;
    final id = _items[_index].id;
    final returning = _returnItem;
    final due = !returning && widget.dueNow.contains(id);
    setState(() {
      _answered = true;
      _lastCorrect = correct;
      _completed += 1;
      if (correct) {
        _correct += 1;
      }
      if (returning && !_tomorrow.contains(id)) {
        _tomorrow.add(id);
      }
      if (due && correct && !_later.contains(id)) {
        _later.add(id);
      }
      _items = appendSameSessionReturn(
        planned: widget.plan.items,
        running: _items,
        index: _index,
        correct: correct,
      );
    });
    if (returning) widget.onSameSessionReturn?.call(id);
    if (due) widget.onDueAnswer?.call(id, correct);
  }

  @override
  Widget build(BuildContext context) {
    if (_started && !_finished) return _task();
    return _summary();
  }

  Widget _task() {
    final item = _items[_index];
    final last = _index + 1 >= _items.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
            child: KeyedSubtree(
          key: ValueKey('mix-${item.id}-$_index-$_replay'),
          child: _activeTask ??= widget.taskBuilder!(item, _accept),
        )),
        if (_returnItem || _answered)
          ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .40),
              child: SingleChildScrollView(
                child: IgnorePointer(
                  ignoring: !_answered,
                  child: Material(
                    color: AppColors.background,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_returnItem) const Text('Повтор ошибки'),
                          if (_answered && _lastCorrect == false) ...[
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: () => setState(() {
                                _answered = false;
                                _lastCorrect = null;
                                _activeTask = null;
                                _replay += 1;
                              }),
                              child: const Text('Повторить'),
                            ),
                          ],
                          if (_answered) ...[
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: () => setState(() {
                                if (_timeUp && !last) {
                                  _stoppedForTime = true;
                                  _index = _items.length;
                                  return;
                                }
                                _activeTask = null;
                                _index += 1;
                                _answered = false;
                                _lastCorrect = null;
                              }),
                              child: Text(last || _timeUp ? 'Итог' : 'Дальше'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              )),
      ],
    );
  }

  String _name(String tag) => widget.titleOf?.call(tag) ?? tag;

  List<String> get _dueTitles => duePreviewTitles(widget.plan, widget.titleOf);

  List<String> get _recentTitles =>
      previewTitles(widget.plan, MixBucket.recent, widget.titleOf);

  List<String> get _easyTitles =>
      previewTitles(widget.plan, MixBucket.easy, widget.titleOf);

  Widget _summary() {
    final plan = widget.plan;
    final canStart =
        widget.taskBuilder != null && plan.items.isNotEmpty && !_finished;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Ежедневный микс')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (_finished)
            PracticeScore(
                correct: _correct,
                total: _completed,
                passed: _correct == _completed)
          else
            const PracticeEmblem(Icons.shuffle_rounded, height: 155),
          Padding(
              padding: practiceInset,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_finished) ...[
                      if (_stoppedForTime) const Text('Время вышло'),
                      for (final tag in _tomorrow)
                        Text('Завтра: ${_name(tag)}'),
                      for (final tag in _later)
                        Text(
                            '${returnGapLabel(widget.successDays)}: ${_name(tag)}'),
                      const SizedBox(height: 18),
                    ],
                    if (plan.items.isEmpty)
                      const Text('Заданий для повторения пока нет.',
                          textAlign: TextAlign.center),
                    if (!_finished)
                      Text('Заданий: ${plan.items.length}',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall),
                    if (canStart) ...[
                      const SizedBox(height: 18),
                      FilledButton(
                          onPressed: () => setState(() {
                                _started = true;
                                _startedAt = widget.clock?.now();
                              }),
                          child: const Text('Начать')),
                    ],
                    const SizedBox(height: 24),
                    if (!_finished)
                      for (final group in [
                        (
                          Icons.history_rounded,
                          'Пора повторить: ${plan.countOf(MixBucket.due)}',
                          [
                            if (canStart && _dueTitles.isNotEmpty) ...[
                              'Сначала: ${_dueTitles.first}',
                              for (final title in _dueTitles.skip(1))
                                'Ещё: $title'
                            ]
                          ]
                        ),
                        (
                          Icons.schedule_rounded,
                          'Недавнее: ${plan.countOf(MixBucket.recent)}',
                          [
                            if (canStart)
                              for (final title in _recentTitles)
                                'Недавно: $title'
                          ]
                        ),
                        (
                          Icons.wb_sunny_outlined,
                          'Лёгкое: ${plan.countOf(MixBucket.easy)}',
                          [
                            if (canStart)
                              for (final title in _easyTitles) 'Легко: $title'
                          ]
                        ),
                      ])
                        Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Card(
                                child: ListTile(
                              leading: PracticeIcon(group.$1),
                              title: Text(group.$2),
                              subtitle: group.$3.isEmpty
                                  ? null
                                  : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                          for (final line in group.$3)
                                            Text(line)
                                        ]),
                            ))),
                  ])),
        ],
      ),
    );
  }
}
