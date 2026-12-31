import 'package:flutter/material.dart';

import '../models/onboarding_data.dart';
import '../widgets/auth_layout.dart';
import '../widgets/onboarding_scaffold.dart';
import 'onboarding_age_screen.dart';

class OnboardingNameScreen extends StatefulWidget {
  const OnboardingNameScreen({
    super.key,
    this.onComplete,
    required this.onboardingData,
  });

  final OnboardingData onboardingData;
  final Future<void> Function(OnboardingData)? onComplete;

  @override
  State<OnboardingNameScreen> createState() => _OnboardingNameScreenState();
}

class _OnboardingNameScreenState extends State<OnboardingNameScreen> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.onboardingData.displayName,
  );

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _goNext() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    Navigator.of(context).push(
      authRoute(
        context,
        (_) => OnboardingAgeScreen(
          onComplete: widget.onComplete,
          onboardingData: widget.onboardingData.copyWith(displayName: name),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      title: 'Как вас зовут?',
      subtitle: 'Будем обращаться к вам по имени',
      currentStep: 1,
      totalSteps: 3,
      onBack: () => Navigator.of(context).pop(),
      onNext: _goNext,
      canGoNext: _nameController.text.trim().isNotEmpty,
      child: TextField(
        controller: _nameController,
        autofocus: true,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineSmall,
        textInputAction: TextInputAction.next,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          hintText: 'Ваше имя',
          contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 21),
        ),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _goNext(),
      ),
    );
  }
}
