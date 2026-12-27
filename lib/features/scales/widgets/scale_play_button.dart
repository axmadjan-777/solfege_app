import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../models/scale_direction.dart';

class ScalePlayButton extends StatelessWidget {
  const ScalePlayButton({
    super.key,
    required this.direction,
    required this.onPressed,
    this.isLoading = false,
  });

  final ScaleDirection direction;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final (icon, label) = switch (direction) {
      ScaleDirection.ascending => (Icons.arrow_upward_rounded, 'Вверх'),
      ScaleDirection.descending => (Icons.arrow_downward_rounded, 'Вниз'),
      ScaleDirection.upDown => (Icons.swap_vert_rounded, 'Туда и обратно'),
    };
    return TextButton.icon(
      onPressed: isLoading ? null : onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 48),
        foregroundColor: AppColors.textPrimary,
        disabledForegroundColor: AppColors.primary,
        backgroundColor: isLoading
            ? AppColors.primary.withValues(alpha: .17)
            : AppColors.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.border)),
        padding: const EdgeInsets.symmetric(horizontal: 10),
      ),
      icon: Icon(isLoading ? Icons.graphic_eq_rounded : icon,
          size: 18, color: AppColors.primary),
      label: Text(label,
          semanticsLabel: direction.buttonLabel,
          style: const TextStyle(fontSize: 14)),
    );
  }
}
