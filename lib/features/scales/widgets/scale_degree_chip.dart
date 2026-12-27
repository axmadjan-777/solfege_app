import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../utils/solfege_notes.dart';

class ScaleDegreeChip extends StatelessWidget {
  const ScaleDegreeChip({
    super.key,
    required this.degree,
    required this.note,
    this.isHighlighted = false,
    this.isPlaying = false,
    this.onTap,
  });

  final String degree;
  final String note;
  final bool isHighlighted;
  final bool isPlaying;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isPlaying
          ? AppColors.primary
          : isHighlighted
              ? AppColors.primary.withValues(alpha: .14)
              : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
            color: isHighlighted
                ? AppColors.primary.withValues(alpha: .35)
                : AppColors.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 14),
          child: Column(children: [
            Text(degree,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: isPlaying
                        ? AppColors.textOnAccent
                        : isHighlighted
                            ? AppColors.primary
                            : AppColors.textSecondary)),
            const SizedBox(height: 6),
            FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  SolfegeNotes.display(note),
                  semanticsLabel: note,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: isPlaying
                          ? AppColors.textOnAccent
                          : AppColors.textPrimary,
                      fontSize: 15),
                )),
          ]),
        ),
      ),
    );
  }
}
