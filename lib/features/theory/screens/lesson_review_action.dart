import 'dart:async';

import 'package:flutter/material.dart';

import '../../practice/progress/clock.dart';

/// Обновляет время только у видимой кнопки, в том числе в момент открытия.
class LessonReviewAction extends StatefulWidget {
  const LessonReviewAction(
      {super.key,
      required this.lessonId,
      required this.clock,
      required this.due,
      required this.onOpen,
      required this.count});
  final String lessonId;
  final Clock clock;
  final DateTime? due;
  final int count;
  final VoidCallback onOpen;
  @override
  State<LessonReviewAction> createState() => _LessonReviewActionState();
}

class _LessonReviewActionState extends State<LessonReviewAction> {
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _timer?.cancel();
    final due = widget.due;
    final left = due?.difference(widget.clock.now());
    final waiting = left != null && left > Duration.zero;
    String label;
    if (waiting) {
      const minute = Duration(minutes: 1);
      _timer = Timer(left < minute ? left : minute, () {
        if (mounted) setState(() {});
      });
      final minutes = (left.inMicroseconds / minute.inMicroseconds).ceil();
      final time = [
        if (minutes >= 60) '${minutes ~/ 60} ч',
        if (minutes % 60 != 0) '${minutes % 60} мин',
      ].join(' ');
      label = 'Отложенная проверка через $time';
    } else {
      label =
          '${due == null ? "Продолжить тренировку" : "Отложенная проверка"} · ${widget.count}';
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: TextButton(
          key: Key(
              'lesson-${due == null ? "train" : "review"}-${widget.lessonId}'),
          onPressed: waiting ? null : widget.onOpen,
          child: Text(label, textAlign: TextAlign.center)),
    );
  }
}
