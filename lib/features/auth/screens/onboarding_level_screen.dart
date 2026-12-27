import 'package:flutter/material.dart';

import '../../../core/widgets/wave_field.dart';
import '../models/musician_level.dart';
import '../models/onboarding_data.dart';
import '../widgets/auth_layout.dart';
import '../widgets/musician_level_card.dart';
import '../widgets/onboarding_scaffold.dart';
import 'auth_screen.dart';

class OnboardingLevelScreen extends StatefulWidget {
  const OnboardingLevelScreen({
    super.key,
    required this.onboardingData,
  });

  final OnboardingData onboardingData;

  @override
  State<OnboardingLevelScreen> createState() => _OnboardingLevelScreenState();
}

class _OnboardingLevelScreenState extends State<OnboardingLevelScreen> {
  MusicianLevel? _selectedLevel = MusicianLevel.beginner;

  void _goNext() {
    if (_selectedLevel == null) return;

    Navigator.of(context).push(
      authRoute(
        context,
        (_) => AuthScreen(
          onboardingData: widget.onboardingData.copyWith(
            musicianLevel: _selectedLevel,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      title: 'Ваш уровень',
      subtitle: 'Выберите, что вам ближе',
      currentStep: 3,
      totalSteps: 3,
      nextLabel: 'Продолжить',
      onBack: () => Navigator.of(context).pop(),
      onNext: _goNext,
      canGoNext: _selectedLevel != null,
      waveIntensity: .9 + (_selectedLevel?.index ?? 0) * .1,
      child: Column(
        children: [
          for (final level in MusicianLevel.values) ...[
            if (level != MusicianLevel.values.first) const SizedBox(height: 11),
            MusicianLevelCard(
              level: level,
              isSelected: _selectedLevel == level,
              onTap: () {
                setState(() => _selectedLevel = level);
                WavePulse.hit();
              },
            ),
          ],
        ],
      ),
    );
  }
}
