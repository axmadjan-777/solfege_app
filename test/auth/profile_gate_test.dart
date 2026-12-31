import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solfege_app/features/auth/models/gender.dart';
import 'package:solfege_app/features/auth/models/musician_level.dart';
import 'package:solfege_app/features/auth/models/onboarding_data.dart';
import 'package:solfege_app/features/auth/models/user_profile.dart';
import 'package:solfege_app/features/auth/screens/auth_gate.dart';
import 'package:solfege_app/features/auth/services/auth_service.dart';
import 'package:solfege_app/features/auth/services/profile_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Session extends AuthService {
  _Session() : super(sessionStorage: const EmptyLocalStorage());
  @override
  bool get isConfigured => true;
  @override
  Stream<AuthState> get authStateChanges => const Stream.empty();
  @override
  User getCurrentUser() => const User(
      id: 'B',
      email: 'boris@example.invalid',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-01-01',
      emailConfirmedAt: '2026-01-01');
  @override
  Session getCurrentSession() =>
      Session(accessToken: 'test', tokenType: 'bearer', user: getCurrentUser());
}

class _Profile extends ProfileService {
  int reads = 0;
  String? owner;
  OnboardingData? saved;
  @override
  Future<UserProfile> ensureCurrentUserProfile() async {
    if (reads++ == 0) throw TimeoutException('offline');
    if (saved == null) throw const IncompleteProfile(OnboardingData());
    // Stop at the gate so the test doesn't need a backend for the shell.
    throw TimeoutException('offline');
  }

  @override
  Future<UserProfile> upsertProfile(
      {required OnboardingData onboardingData,
      bool onboardingCompleted = true,
      Gender? gender,
      String? authUserId}) async {
    owner = authUserId;
    saved = onboardingData;
    return UserProfile(
        id: authUserId!,
        displayName: onboardingData.displayName,
        age: onboardingData.age,
        musicianLevel: onboardingData.musicianLevel,
        onboardingCompleted: true);
  }
}

void main() {
  test('Login and transport failures have short safe messages', () {
    expect(authErrorMessage(const AuthException('Invalid login credentials')),
        'Неверная почта или пароль.');
    expect(
        authErrorMessage(
            const AuthException('rate limit exceeded', statusCode: '429')),
        isNot(contains('SMTP')));
    expect(authErrorMessage(Exception('https://qa.invalid/auth/v1/token')),
        isNot(contains('qa.invalid')));
  });

  testWidgets(
      'Profile retry opens the current account form without reusing a draft or asking for another login',
      (t) async {
    SharedPreferences.setMockInitialValues({
      'pending_registration_email': 'anna@example.invalid',
      'pending_onboarding_json':
          '{"displayName":"Анна","age":16,"musicianLevel":"pro"}',
    });
    final profile = _Profile();
    await t.pumpWidget(MaterialApp(
        home: AuthGate(authService: _Session(), profileService: profile)));
    await t.pumpAndSettle();
    Future<void> tap(String label) async {
      await t.ensureVisible(find.text(label));
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }

    expect(find.text('Выйти из аккаунта'), findsOneWidget);
    await tap('Повторить');
    expect(find.text('Анна'), findsNothing);
    await t.enterText(find.byType(TextField), 'Борис');
    await t.pump();
    await tap('Далее');
    await tap('Далее');
    await tap('Профи');
    await tap('Сохранить');
    expect(profile.owner, 'B');
    expect(profile.saved?.displayName, 'Борис');
    expect(profile.saved?.age, 18);
    expect(profile.saved?.musicianLevel, MusicianLevel.pro);
    expect(find.text('Создать аккаунт'), findsNothing);
  });
}
