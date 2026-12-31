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
    this.onComplete,
    required this.onboardingData,
  });

  final OnboardingData onboardingData;
  final Future<void> Function(OnboardingData)? onComplete;

  @override
  State<OnboardingLevelScreen> createState() => _OnboardingLevelScreenState();
}

class _OnboardingLevelScreenState extends State<OnboardingLevelScreen> {
  late MusicianLevel _selectedLevel =
      widget.onboardingData.musicianLevel ?? MusicianLevel.beginner;
  bool _saving = false;
  String? _error;

  Future<void> _goNext() async {
    if (_saving) return;
    final complete = widget.onComplete;
    if (complete != null) {
      setState(() {
        _saving = true;
        _error = null;
      });
      try {
        await complete(
            widget.onboardingData.copyWith(musicianLevel: _selectedLevel));
      } catch (_) {
        if (mounted) {
          setState(() =>
              _error = 'Не удалось сохранить профиль. Повторите попытку.');
        }
      } finally {
        if (mounted) setState(() => _saving = false);
      }
      return;
    }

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
      nextLabel: widget.onComplete == null
          ? 'Продолжить'
          : (_saving ? 'Сохраняем…' : 'Сохранить'),
      onBack: () => Navigator.of(context).pop(),
      onNext: _goNext,
      canGoNext: !_saving,
      waveIntensity: .9 + _selectedLevel.index * .1,
      child: Column(
        children: [
          if (_error != null) Semantics(liveRegion: true, child: Text(_error!)),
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
