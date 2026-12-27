import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class OnboardingProgress extends StatelessWidget {
  const OnboardingProgress(
      {super.key, required this.currentStep, required this.totalSteps});
  final int currentStep;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 164),
      child: Row(
        children: [
          for (int step = 1; step <= totalSteps; step++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2.5),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(
                        begin: step < currentStep ? 1 : 0,
                        end: step <= currentStep ? 1 : 0),
                    curve: Curves.easeOutCubic,
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 660),
                    builder: (_, value, __) => LinearProgressIndicator(
                      value: value,
                      minHeight: 5,
                      backgroundColor: AppColors.surfaceVariant,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
