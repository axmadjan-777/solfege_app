import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/core/theme/app_theme.dart';
import 'package:solfege_app/core/widgets/wave_field.dart';
import 'package:solfege_app/features/auth/models/musician_level.dart';
import 'package:solfege_app/features/auth/screens/auth_screen.dart';
import 'package:solfege_app/features/auth/screens/forgot_password_screen.dart';
import 'package:solfege_app/features/auth/screens/login_screen.dart';
import 'package:solfege_app/features/auth/screens/register_screen.dart';
import 'package:solfege_app/features/auth/screens/welcome_screen.dart';

void main() {
  for (final config in [
    (size: const Size(390, 844), scale: 1.0, reduced: false),
    (size: const Size(320, 568), scale: 1.3, reduced: true),
    (size: const Size(900, 600), scale: 1.0, reduced: false),
  ]) {
    testWidgets('Onboarding, registration and recovery fit ${config.size}',
        (tester) async {
      await tester.binding.setSurfaceSize(config.size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(config.scale),
            disableAnimations: config.reduced,
          ),
          child: WaveMotion(child: child!),
        ),
        home: const WelcomeScreen(),
      ));

      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pump();
        await tester.tap(target);
        await tester.pump();
        // Advance the route, progress and picker animations. The wave keeps
        // painting continuously while the user is on the page.
        await tester.pump(const Duration(milliseconds: 800));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }

      await tap(find.text('Начать'));
      await tester.enterText(find.byType(TextField), ' Анна ');
      await tester.pump();
      await tap(find.text('Далее'));
      await tap(find.byTooltip('Больше'));
      await tap(find.text('Далее'));
      await tap(find.text('Профи'));
      await tap(find.text('Продолжить'));
      final data =
          tester.widget<AuthScreen>(find.byType(AuthScreen)).onboardingData;
      expect(data.displayName, 'Анна');
      expect(data.age, 19);
      expect(data.musicianLevel, MusicianLevel.pro);

      await tap(find.text('Создать аккаунт'));
      expect(find.byType(RegisterScreen), findsOneWidget);
      await tap(find.text('Зарегистрироваться'));
      expect(find.text('Введите email'), findsOneWidget);
      await tap(find.text('Уже есть аккаунт? Войти'));
      expect(find.byType(LoginScreen), findsOneWidget);
      await tap(find.text('Забыли пароль?'));
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      await tap(find.byTooltip('Назад'));
      expect(find.byType(LoginScreen), findsOneWidget);
      await tap(find.byTooltip('Назад'));
      expect(find.byType(AuthScreen), findsOneWidget);
      await tap(find.byTooltip('Назад'));
      expect(find.text('Профи'), findsOneWidget);
    });
  }
}
