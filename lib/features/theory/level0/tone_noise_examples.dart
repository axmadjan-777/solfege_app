import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/wave_field.dart';
import '../../scales/services/tone_generator.dart';

/// Необязательные примеры из объяснения. На проверку ответа они не влияют.
class ToneNoiseExamples extends StatefulWidget {
  const ToneNoiseExamples({super.key});

  @override
  State<ToneNoiseExamples> createState() => _ToneNoiseExamplesState();
}

class _ToneNoiseExamplesState extends State<ToneNoiseExamples> {
  AudioPlayer? _player;
  bool? _playingNoise;

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _play(bool noise) async {
    if (_playingNoise != null) return;
    setState(() => _playingNoise = noise);
    try {
      final player = _player ??= AudioPlayer();
      final bytes = noise
          ? ToneGenerator.noiseExample()
          : ToneGenerator.wavFromMidi(60, durationMs: 680);
      await player.play(BytesSource(bytes));
      if (!mounted) return;
      WavePulse.wav(bytes);
      await Future<void>.delayed(const Duration(milliseconds: 680));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось воспроизвести пример')),
        );
      }
    } finally {
      if (mounted) setState(() => _playingNoise = null);
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
        alignment: Alignment.center,
        children: [
          const WaveField(height: 228),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Row(children: [
              Expanded(child: _example(false)),
              const SizedBox(width: 12),
              Expanded(child: _example(true)),
            ]),
          ),
        ],
      );

  Widget _example(bool noise) {
    final accent = noise ? const Color(0xFFFFB8D5) : const Color(0xFF96E4FF);
    final active = _playingNoise == noise;
    return Material(
      color: Color.alphaBlend(accent.withValues(alpha: .1), AppColors.surface),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: active ? accent : AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _playingNoise == null ? () => _play(noise) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 23, horizontal: 12),
          child: Column(children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: accent,
              foregroundColor: AppColors.background,
              child: Icon(active ? Icons.graphic_eq : Icons.play_arrow_rounded),
            ),
            const SizedBox(height: 13),
            Text(noise ? 'Шорох' : 'Нота',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            CustomPaint(
              size: const Size(114, 36),
              painter: _ExamplePainter(noise, accent),
            ),
          ]),
        ),
      ),
    );
  }
}

class _ExamplePainter extends CustomPainter {
  _ExamplePainter(this.noise, this.color);
  final bool noise;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(42);
    final path = Path()..moveTo(0, size.height / 2);
    for (var x = 1; x <= size.width; x++) {
      final y = noise ? random.nextDouble() * 2 - 1 : math.sin(x * .17);
      path.lineTo(x.toDouble(), size.height * (.5 + .32 * y));
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.65);
  }

  @override
  bool shouldRepaint(_ExamplePainter oldDelegate) =>
      noise != oldDelegate.noise || color != oldDelegate.color;
}
