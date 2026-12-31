import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/wave_field.dart';
import '../models/onboarding_data.dart';
import '../widgets/auth_layout.dart';
import '../widgets/onboarding_scaffold.dart';
import 'onboarding_level_screen.dart';

class OnboardingAgeScreen extends StatefulWidget {
  const OnboardingAgeScreen(
      {super.key, this.onComplete, required this.onboardingData});

  final OnboardingData onboardingData;
  final Future<void> Function(OnboardingData)? onComplete;

  @override
  State<OnboardingAgeScreen> createState() => _OnboardingAgeScreenState();
}

class _OnboardingAgeScreenState extends State<OnboardingAgeScreen> {
  static const _minAge = 6;
  static const _maxAge = 90;

  late int _selectedAge =
      widget.onboardingData.hasAge ? widget.onboardingData.age! : 18;
  late final _wheel =
      FixedExtentScrollController(initialItem: _selectedAge - _minAge);

  @override
  void dispose() {
    _wheel.dispose();
    super.dispose();
  }

  void _step(int delta) {
    final index = _selectedAge - _minAge + delta;
    if (MediaQuery.disableAnimationsOf(context)) {
      _wheel.jumpToItem(index);
    } else {
      _wheel.animateToItem(index,
          duration: const Duration(milliseconds: 160), curve: Curves.easeOut);
    }
  }

  void _goNext() {
    Navigator.of(context).push(
      authRoute(
          context,
          (_) => OnboardingLevelScreen(
                onComplete: widget.onComplete,
                onboardingData:
                    widget.onboardingData.copyWith(age: _selectedAge),
              )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final extent = MediaQuery.textScalerOf(context).scale(36) + 22;
    return OnboardingScaffold(
      title: 'Сколько вам лет?',
      subtitle: 'Подберём подходящий темп занятий',
      currentStep: 2,
      totalSteps: 3,
      onBack: () => Navigator.of(context).pop(),
      onNext: _goNext,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        height: extent * 1.4,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(children: [
          IconButton.filled(
            tooltip: 'Меньше',
            onPressed: _selectedAge > _minAge ? () => _step(-1) : null,
            icon: const Icon(Icons.remove_rounded),
          ),
          Expanded(
            child: SizedBox(
                height: extent,
                child: CupertinoPicker.builder(
                  scrollController: _wheel,
                  itemExtent: extent,
                  selectionOverlay: null,
                  onSelectedItemChanged: (index) {
                    setState(() => _selectedAge = _minAge + index);
                    WavePulse.hit();
                  },
                  childCount: _maxAge - _minAge + 1,
                  itemBuilder: (context, index) => Center(
                    child: Text('${_minAge + index}',
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(fontSize: 33)),
                  ),
                )),
          ),
          IconButton.filled(
            tooltip: 'Больше',
            onPressed: _selectedAge < _maxAge ? () => _step(1) : null,
            icon: const Icon(Icons.add_rounded),
          ),
        ]),
      ),
    );
  }
}
