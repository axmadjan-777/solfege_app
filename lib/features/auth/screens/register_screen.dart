import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/onboarding_data.dart';
import '../services/auth_service.dart';
import '../widgets/auth_layout.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/primary_auth_button.dart';
import 'email_verification_pending_screen.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.onboardingData,
    this.authService,
  });

  final OnboardingData onboardingData;
  final AuthService? authService;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  late final AuthService _authService = widget.authService ?? AuthService();
  late final TextEditingController _emailController = TextEditingController();
  late final TextEditingController _passwordController =
      TextEditingController();
  late final TextEditingController _confirmPasswordController =
      TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final response = await _authService.signUpWithEmail(
        email: _emailController.text,
        password: _passwordController.text,
        onboardingData: widget.onboardingData,
      );

      if (!mounted) return;

      if (response.session == null) {
        final navigator = Navigator.of(context);
        final email = _emailController.text.trim();
        final data = widget.onboardingData;
        navigator.pushAndRemoveUntil(
          authRoute(
            context,
            (_) => EmailVerificationPendingScreen(
              email: email,
              onboardingData: data,
              authService: _authService,
              onConfirmed: () => navigator.popUntil((route) => route.isFirst),
            ),
          ),
          (route) => route.isFirst,
        );
        return;
      }

      Navigator.of(context).popUntil((route) => route.isFirst);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Аккаунт создан. Добро пожаловать!')),
      );
    } on AuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: AuthLayout(
        title: 'Создать аккаунт',
        subtitle: 'Сохраняйте прогресс между занятиями',
        content: Column(
          children: [
            AuthTextField(
              controller: _emailController,
              label: 'Электронная почта',
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: (value) {
                final email = value?.trim() ?? '';
                if (email.isEmpty) return 'Введите email';
                if (!email.contains('@') || !email.contains('.')) {
                  return 'Введите корректный email';
                }
                return null;
              },
            ),
            const SizedBox(height: 13),
            AuthTextField(
              controller: _passwordController,
              label: 'Пароль',
              obscureText: true,
              textInputAction: TextInputAction.next,
              validator: (value) {
                if ((value ?? '').length < 8) {
                  return 'Пароль должен быть не короче 8 символов';
                }
                return null;
              },
            ),
            const SizedBox(height: 13),
            AuthTextField(
              controller: _confirmPasswordController,
              label: 'Подтвердите пароль',
              obscureText: true,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _register(),
              validator: (value) {
                if (value != _passwordController.text) {
                  return 'Пароли не совпадают';
                }
                return null;
              },
            ),
          ],
        ),
        action: PrimaryAuthButton(
          label: 'Зарегистрироваться',
          isLoading: _isLoading,
          onPressed: _register,
        ),
        secondary: TextButton(
          onPressed: _isLoading
              ? null
              : () {
                  final login = LoginScreen(
                    onboardingData: widget.onboardingData,
                    initialEmail: _emailController.text.trim(),
                    authService: _authService,
                  );
                  Navigator.of(context)
                      .pushReplacement(authRoute(context, (_) => login));
                },
          child: const Text('Уже есть аккаунт? Войти'),
        ),
      ),
    );
  }
}
