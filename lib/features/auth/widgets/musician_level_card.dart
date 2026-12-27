import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/musician_level.dart';

class MusicianLevelCard extends StatelessWidget {
  const MusicianLevelCard({
    super.key,
    required this.level,
    required this.isSelected,
    required this.onTap,
  });

  final MusicianLevel level;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(21);
    final (description, heights) = switch (level) {
      MusicianLevel.beginner => ('Только начинаю', [7, 14, 23, 14, 7]),
      MusicianLevel.pro => (
          'Уверенно играю или пою',
          [8, 19, 12, 25, 17, 9, 6]
        ),
      MusicianLevel.expert => (
          'Занимаюсь профессионально',
          [9, 17, 24, 10, 19, 29, 17, 10, 6]
        ),
    };
    return Semantics(
      selected: isSelected,
      button: true,
      hint: level.descriptionRu,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        constraints: const BoxConstraints(minHeight: 76),
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
              colors: isSelected
                  ? const [Color(0xFF332B58), Color(0xFF211F39)]
                  : const [Color(0xFF191A29), Color(0xFF131420)]),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
            width: 1.35,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(children: [
                SizedBox(
                  width: 44,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final height in heights)
                        Container(
                          width: 2.5,
                          height: height.toDouble(),
                          margin: const EdgeInsets.symmetric(horizontal: 1.1),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(2),
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(level.labelRu,
                          style: theme.titleMedium?.copyWith(fontSize: 18)),
                      const SizedBox(height: 3),
                      Text(description,
                          style: theme.bodyMedium?.copyWith(
                            fontSize: 13.5,
                            color: isSelected
                                ? const Color(0xFFD8D1EF)
                                : AppColors.textSecondary,
                          )),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                    isSelected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: isSelected ? AppColors.primary : AppColors.textMuted,
                    size: 23),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
