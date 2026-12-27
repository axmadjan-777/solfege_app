import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/wave_field.dart';

/// Три бесплатных повтора стимула. После лимита кнопка гаснет.
class SoundReplayButton extends StatelessWidget {
  const SoundReplayButton({
    super.key,
    required this.remaining,
    required this.onPressed,
  });

  static const freeReplays = 3;

  final int remaining;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final open = remaining > 0 && onPressed != null;
    final compact = MediaQuery.sizeOf(context).height < 700;
    final label = open ? 'Ещё раз ($remaining)' : 'Повторы кончились';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        WaveField(
          open: true,
          height: compact ? 170 : 244,
          child: WavePlayButton(
            onPressed: open ? onPressed : null,
            label: label,
          ),
        ),
        TextButton.icon(
          onPressed: open ? onPressed : null,
          icon: const Icon(Icons.headphones_rounded, size: 17),
          label: Text(label),
          style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
        ),
      ],
    );
  }
}
