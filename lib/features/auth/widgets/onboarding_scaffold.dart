import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import 'auth_layout.dart';
import 'onboarding_progress.dart';
import 'primary_auth_button.dart';

class OnboardingScaffold extends StatelessWidget {
  const OnboardingScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.currentStep,
    required this.totalSteps,
    required this.child,
    required this.onBack,
    required this.onNext,
    this.nextLabel = 'Далее',
    this.canGoNext = true,
    this.waveIntensity = 1,
  });

  final String title;
  final String subtitle;
  final int currentStep;
  final int totalSteps;
  final Widget child;
  final VoidCallback? onBack;
  final VoidCallback? onNext;
  final String nextLabel;
  final bool canGoNext;
  final double waveIntensity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AuthViewport(builder: (context, size) {
      final compact = size.height < 690;
      final waveHeight = currentStep == totalSteps
          ? (size.height - 578).clamp(52.0, 255.0)
          : (size.height - 455).clamp(42.0, 304.0);
      return Padding(
        padding:
            EdgeInsets.only(top: compact ? 4 : 15, bottom: compact ? 14 : 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Row(
                children: [
                  SizedBox(
                    width: 52,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Navigator.canPop(context)
                          ? AuthBackButton(onPressed: onBack)
                          : null,
                    ),
                  ),
                  Expanded(
                    child: Center(
                        child: OnboardingProgress(
                      currentStep: currentStep,
                      totalSteps: totalSteps,
                    )),
                  ),
                  SizedBox(
                      width: 52,
                      child: Text(
                        '$currentStep из $totalSteps',
                        textAlign: TextAlign.end,
                        style: theme.labelLarge,
                      )),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, compact ? 14 : 24, 16, 0),
              child: Column(children: [
                Text(title,
                    textAlign: TextAlign.center,
                    style: theme.displaySmall?.copyWith(
                      fontSize: size.width < 370 || compact ? 29 : 36,
                    )),
                const SizedBox(height: 9),
                Text(subtitle,
                    textAlign: TextAlign.center,
                    style: theme.bodyLarge?.copyWith(
                      color: AppColors.textSecondary,
                    )),
              ]),
            ),
            AuthWave(height: waveHeight, intensity: waveIntensity),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: TweenAnimationBuilder<double>(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 480),
                tween: Tween(begin: 12, end: 0),
                curve: Curves.easeOutCubic,
                builder: (_, offset, content) => Transform.translate(
                    offset: Offset(0, offset), child: content),
                child: child,
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(22, compact ? 18 : 32, 22, 0),
              child: PrimaryAuthButton(
                  label: nextLabel, onPressed: canGoNext ? onNext : null),
            ),
          ],
        ),
      );
    });
  }
}
