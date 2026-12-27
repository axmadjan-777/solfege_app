import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/wave_field.dart';

const practiceInset = EdgeInsets.symmetric(horizontal: 24);

/// The left edge stays quiet so that a long title can wrap over the wave.
class PracticeHeading extends StatelessWidget {
  const PracticeHeading({
    super.key,
    required this.title,
    required this.caption,
    this.action,
  });

  final String title;
  final String caption;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Stack(
        alignment: Alignment.centerLeft,
        children: [
          Positioned.fill(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => const LinearGradient(
                colors: [Colors.transparent, Color(0x22000000), Colors.black],
                stops: [0, .45, .8],
              ).createShader(rect),
              child: WaveField(height: action == null ? 150 : 240),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(caption.toUpperCase(),
                    style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4)),
                const SizedBox(height: 12),
                FractionallySizedBox(
                  widthFactor: .78,
                  alignment: Alignment.centerLeft,
                  child: Text(title,
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontSize: action == null ? 31 : 35,
                        height: 1.1,
                        letterSpacing: -1,
                        shadows: const [
                          Shadow(color: AppColors.background, blurRadius: 9)
                        ],
                      )),
                ),
                if (action != null) ...[
                  const SizedBox(height: 26),
                  action!,
                ],
              ],
            ),
          ),
        ],
      );
}

class PracticeIcon extends StatelessWidget {
  const PracticeIcon(this.icon, {super.key, this.color = AppColors.primary});
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
            color: color.withValues(alpha: .13),
            borderRadius: BorderRadius.circular(15)),
        child: Icon(icon, color: color, size: 23),
      );
}

class PracticeEmblem extends StatelessWidget {
  const PracticeEmblem(this.icon,
      {super.key, this.success = false, this.height = 200});
  final IconData icon;
  final bool success;
  final double height;
  @override
  Widget build(BuildContext context) {
    final tint = success ? AppColors.success : AppColors.primary;
    return WaveField(
      height: height,
      open: true,
      success: success,
      child: Container(
        width: 86,
        height: 86,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color:
              Color.alphaBlend(tint.withValues(alpha: .25), AppColors.surface),
          border: Border.all(color: tint.withValues(alpha: .76)),
          boxShadow: [
            BoxShadow(color: tint.withValues(alpha: .22), blurRadius: 28)
          ],
        ),
        child:
            Icon(icon, size: 40, color: success ? tint : AppColors.textPrimary),
      ),
    );
  }
}

class PracticeScore extends StatelessWidget {
  const PracticeScore(
      {super.key,
      required this.correct,
      required this.total,
      required this.passed});
  final int correct;
  final int total;
  final bool passed;
  @override
  Widget build(BuildContext context) {
    final value = total > 0 ? correct / total : 0.0;
    return WaveField(
      height: 270,
      open: true,
      success: passed,
      child: SizedBox.square(
        dimension: 185,
        child: Stack(alignment: Alignment.center, children: [
          const DecoratedBox(
            decoration:
                BoxDecoration(shape: BoxShape.circle, color: Color(0xED18182F)),
            child: SizedBox.expand(),
          ),
          Positioned.fill(
              child: CircularProgressIndicator(
            strokeWidth: 6,
            value: value,
            strokeCap: StrokeCap.round,
            backgroundColor: AppColors.border,
          )),
          Padding(
              padding: const EdgeInsets.all(16),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${(value * 100).round()}%',
                      style: Theme.of(context).textTheme.displaySmall),
                  const SizedBox(height: 6),
                  Text('$correct из $total'),
                ]),
              )),
        ]),
      ),
    );
  }
}

/// Compact exercises opened from a mix, a review or a lesson.
class PracticeSheet extends StatelessWidget {
  const PracticeSheet({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: ListView(
        children: [
          const WaveField(height: 132),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}
