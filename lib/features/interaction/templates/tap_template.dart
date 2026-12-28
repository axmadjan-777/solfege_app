import 'dart:async';

import 'package:flutter/material.dart';

import '../../practice/audio/latency_calibration.dart';
import '../../practice/audio/practice_audio_player.dart';
import '../../practice/audio/pulse_exercise.dart';
import '../../practice/audio/synthetic_practice_audio_player.dart';
import '../../practice/progress/clock.dart';
import 'level01_templates.dart';

/// T09. One run uses one WAV and one monotonic origin, including the count-in.
class TapPulseTemplate extends StatefulWidget {
  const TapPulseTemplate({
    super.key,
    required this.prompt,
    required this.exercise,
    required this.profile,
    required this.onCalibrated,
    required this.onAlternative,
    required this.onResult,
    this.player,
    this.clock,
  });

  final String prompt;
  final PulseExercise exercise;
  final AudioProfile? profile;
  final ValueChanged<AudioProfile> onCalibrated;
  final VoidCallback onAlternative;
  final ValueChanged<TemplateResult> onResult;
  final PracticeAudioPlayer? player;
  final Clock? clock;

  @override
  State<TapPulseTemplate> createState() => _TapPulseTemplateState();
}

class _TapPulseTemplateState extends State<TapPulseTemplate>
    with WidgetsBindingObserver {
  final _watch = Stopwatch();
  final _taps = <int>[];
  PracticeAudioPlayer? _player;
  Timer? _timer;
  var _generation = 0;
  var _starting = false;
  var _finished = false;
  var _unstable = false;
  var _beat = -4;
  DateTime? _origin;
  String? _error;

  bool get _calibrating => widget.profile == null;
  bool get _running => _timer != null;
  int get _elapsed => _origin == null
      ? _watch.elapsedMilliseconds
      : widget.clock!.now().difference(_origin!).inMilliseconds;

  PulseExercise get _exercise => _calibrating
      ? PulseExercise(
          bpm: widget.exercise.bpm,
          beats: LatencyCalibration.tapsRequired,
          toleranceMs: widget.exercise.toleranceMs,
        )
      : widget.exercise;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cancel(dispose: true);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && (_running || _starting)) {
      _cancel();
      setState(() => _error = 'Занятие прервано. Начни ещё раз.');
    }
  }

  void _cancel({bool dispose = false}) {
    _generation++;
    _timer?.cancel();
    _timer = null;
    _watch.stop();
    _starting = false;
    final player = _player;
    if (player != null) {
      unawaited(
          dispose && widget.player == null ? player.dispose() : player.stop());
    }
  }

  Future<void> _start() async {
    if (_running || _starting || _finished) return;
    final run = ++_generation;
    final exercise = _exercise;
    setState(() {
      _starting = true;
      _unstable = false;
      _error = null;
      _taps.clear();
      _beat = -4;
    });
    try {
      final player =
          _player ??= widget.player ?? SyntheticPracticeAudioPlayer();
      await player.play(exercise.audio, onStarted: () {
        if (!mounted || run != _generation) return;
        _origin = widget.clock?.now();
        _watch
          ..reset()
          ..start();
        setState(() => _starting = false);
        _schedule(exercise);
      });
      if (mounted && run == _generation && _starting) {
        throw StateError('Playback completed before the clock started');
      }
    } catch (_) {
      if (!mounted || run != _generation) return;
      _cancel();
      setState(() => _error = 'Метроном не запустился. Попробуй ещё раз.');
    }
  }

  // Schedule from the original start, even if a frame was delayed.
  void _schedule(PulseExercise exercise) {
    final elapsed = _elapsed;
    if (elapsed >= exercise.endMs) {
      _finish(exercise);
      return;
    }
    while (
        _beat < exercise.beats - 1 && elapsed >= exercise.beatMs(_beat + 1)) {
      _beat++;
    }
    _timer =
        Timer(Duration(milliseconds: exercise.beatMs(_beat + 1) - elapsed), () {
      if (mounted) setState(() => _schedule(exercise));
    });
  }

  void _tap() {
    if (!_running) return;
    final elapsed = _elapsed;
    final exercise = _exercise;
    // Allow an early first hit, but ignore taps on the four count-in clicks.
    if (elapsed < exercise.beatMs(0) - 30000 ~/ exercise.bpm ||
        elapsed >= exercise.endMs) {
      return;
    }
    setState(() => _taps.add(elapsed));
  }

  void _finish(PulseExercise exercise) {
    _cancel();
    if (_calibrating) {
      final offset =
          const LatencyCalibration().offsetMs(exercise.deltas(_taps));
      if (offset == null || offset.abs() >= 30000 ~/ exercise.bpm) {
        _unstable = true;
        _error =
            'Не удалось измерить задержку. Попробуй ещё раз или выбери задание на слух.';
      } else {
        _taps.clear();
        widget.onCalibrated(AudioProfile(audioLatencyOffsetMs: offset));
      }
      return;
    }
    _finished = true;
    final score =
        exercise.score(_taps, offsetMs: widget.profile!.audioLatencyOffsetMs);
    widget.onResult(TemplateResult(
      correct: score.correct,
      credit: score.correct ? 1 : 0,
      feedback: score.feedback,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final exercise = _exercise;
    final quiet = exercise.silent && _beat >= 0;
    final label = _beat < 0
        ? 'Отсчёт · ${-_beat}'
        : quiet
            ? 'Продолжай в тишине'
            : 'Доля ${_beat + 1} из ${exercise.beats}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${exercise.bpm} BPM',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
            _calibrating
                ? 'Настроим задержку. После четырёх щелчков нажми 8 раз в такт.'
                : widget.prompt,
            textAlign: TextAlign.center),
        const SizedBox(height: 16),
        if (_running) ...[
          Text(label, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Semantics(
            button: true,
            label: 'В такт',
            onTap: _tap,
            child: Listener(
              key: const ValueKey('pulse-pad'),
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => _tap(),
              child: Container(
                height: 100,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  borderRadius: BorderRadius.circular(26),
                ),
                child:
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (!quiet) ...[
                    TweenAnimationBuilder<double>(
                      key: ValueKey(_beat),
                      tween: Tween(begin: 1.65, end: 1.0),
                      duration: const Duration(milliseconds: 260),
                      builder: (_, scale, child) =>
                          Transform.scale(scale: scale, child: child),
                      child: Icon(Icons.circle,
                          size: 16,
                          color: Theme.of(context).colorScheme.onPrimary),
                    ),
                    const SizedBox(width: 14),
                  ],
                  Text('В такт',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onPrimary)),
                ]),
              ),
            ),
          ),
        ] else if (!_finished) ...[
          if (_error != null) Text(_error!, textAlign: TextAlign.center),
          FilledButton(
            onPressed: _starting ? null : _start,
            child: Text(_starting
                ? 'Готовим звук…'
                : _calibrating
                    ? 'Начать калибровку'
                    : 'Запустить метроном'),
          ),
          if (_unstable)
            TextButton(
                onPressed: widget.onAlternative,
                child: const Text('Задание на слух')),
        ],
        if (_running || _finished) ...[
          const SizedBox(height: 10),
          Text('Нажатия · ${_taps.length} из ${exercise.expectedTaps}',
              textAlign: TextAlign.center),
        ],
      ],
    );
  }
}
