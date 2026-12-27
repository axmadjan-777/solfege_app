import 'package:flutter/material.dart';

import '../models/onboarding_data.dart';
import '../services/auth_service.dart';
import '../widgets/auth_layout.dart';
import '../widgets/primary_auth_button.dart';
import 'login_screen.dart';
import 'register_screen.dart';

class AuthScreen extends StatelessWidget {
  const AuthScreen({
    super.key,
    required this.onboardingData,
    this.authService,
  });

  final OnboardingData onboardingData;
  final AuthService? authService;

  @override
  Widget build(BuildContext context) {
    final authService = this.authService ?? AuthService();

    return AuthLayout(
      title: 'Почти готово, ${onboardingData.displayName}!',
      subtitle: 'Создайте аккаунт или войдите, чтобы сохранить прогресс',
      action: PrimaryAuthButton(
        label: 'Создать аккаунт',
        onPressed: () => Navigator.of(context).push(
          authRoute(
              context,
              (_) => RegisterScreen(
                    onboardingData: onboardingData,
                    authService: authService,
                  )),
        ),
      ),
      secondary: TextButton(
        onPressed: () => Navigator.of(context).push(
          authRoute(
              context,
              (_) => LoginScreen(
                    onboardingData: onboardingData,
                    authService: authService,
                  )),
        ),
        child: const Text('Уже есть аккаунт? Войти'),
      ),
    );
  }
}
