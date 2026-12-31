import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/onboarding_data.dart';
import '../widgets/auth_layout.dart';
import '../widgets/primary_auth_button.dart';
import 'login_screen.dart';
import 'onboarding_name_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AuthViewport(builder: (context, size) {
      final compact = size.height < 670;
      return Padding(
        padding: EdgeInsets.only(top: compact ? 20 : 42, bottom: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: Image.asset('assets/app_icon.png',
                        width: 34, height: 34, excludeFromSemantics: true)),
                const SizedBox(width: 8),
                Flexible(child: Text('Сольфеджио', style: theme.titleLarge)),
              ],
            ),
            AuthWave(
                height: (size.height - 424).clamp(115.0, 420.0), open: true),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(children: [
                Text('Развивайте\nслух',
                    textAlign: TextAlign.center,
                    style: theme.displaySmall?.copyWith(
                      fontSize: compact || size.width < 375 ? 39 : 48,
                      height: 1.03,
                      letterSpacing: -1.65,
                    )),
                const SizedBox(height: 16),
                Text(
                    'Учитесь узнавать ноты, различать интервалы и чувствовать ритм.',
                    textAlign: TextAlign.center,
                    style: theme.bodyLarge?.copyWith(
                      fontSize: 17,
                      color: AppColors.textSecondary,
                    )),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 0),
              child: Column(
                children: [
                  PrimaryAuthButton(
                    label: 'Начать',
                    onPressed: () => Navigator.of(context).push(
                      authRoute(
                          context,
                          (_) => const OnboardingNameScreen(
                              onboardingData: OnboardingData())),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => Navigator.of(context).push(
                      authRoute(
                          context,
                          (_) => const LoginScreen(
                              onboardingData: OnboardingData())),
                    ),
                    child: const Text('Уже есть аккаунт? Войти'),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}
