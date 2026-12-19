import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solfege_app/features/auth/models/onboarding_data.dart';
import 'package:solfege_app/features/auth/screens/email_verification_pending_screen.dart';
import 'package:solfege_app/features/auth/screens/login_screen.dart';
import 'package:solfege_app/features/auth/screens/register_screen.dart';
import 'package:solfege_app/features/auth/services/auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _email = 'student@example.org';
final _session = Session(
  accessToken: 'test',
  tokenType: 'bearer',
  user: const User(
    id: 'student',
    email: _email,
    emailConfirmedAt: '2026-01-01',
    appMetadata: {},
    userMetadata: {},
    aud: 'authenticated',
    createdAt: '2026-01-01',
  ),
);

class _Auth extends AuthService {
  _Auth(this.storage) : super(sessionStorage: storage);

  final LocalStorage storage;
  User? serverUser = _session.user;

  @override
  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required OnboardingData onboardingData,
  }) async =>
      AuthResponse();

  @override
  Future<User?> reloadUser([String? accessToken]) async {
    if (accessToken != _session.accessToken) return null;
    return serverUser;
  }
}

Future<_Auth> _initAuth() async {
  SharedPreferences.setMockInitialValues({});
  final storage =
      SharedPreferencesLocalStorage(persistSessionKey: 'test-session');
  final sdk = await Supabase.initialize(
    url: 'https://test.example.org',
    publishableKey: 'test',
    authOptions: FlutterAuthClientOptions(
      localStorage: storage,
      autoRefreshToken: false,
      detectSessionInUri: false,
    ),
  );
  addTearDown(sdk.dispose);
  return _Auth(storage);
}

void main() {
  testWidgets('without a session the user can sign in with the same email',
      (tester) async {
    final auth = await _initAuth();
    await tester.pumpWidget(MaterialApp(
      home: EmailVerificationPendingScreen(email: _email, authService: auth),
    ));
    await tester.tap(find.text('Я подтвердил email'));
    await tester.pumpAndSettle();
    expect(auth.getCurrentSession(), isNull);
    await tester.tap(find.text('Войти'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text(_email), findsOneWidget);
  });

  testWidgets('only a matching, server-confirmed account can be restored',
      (tester) async {
    final auth = await _initAuth();
    await auth.storage.persistSession(jsonEncode(_session));
    expect(await auth.checkEmailConfirmation('other@example.org'), isFalse);
    expect(auth.getCurrentSession(), isNull);
    auth.serverUser =
        User.fromJson(_session.user.toJson()..remove('email_confirmed_at'));
    expect(await auth.checkEmailConfirmation(_email), isFalse);
    expect(auth.getCurrentSession(), isNull);
    await auth.storage.persistSession('invalid');
    expect(await auth.checkEmailConfirmation(_email), isFalse);
    expect(auth.getCurrentSession(), isNull);
  });

  for (final trigger in ['resume', 'button', 'event']) {
    testWidgets('registration returns to profile on $trigger', (tester) async {
      final auth = await _initAuth();
      await tester.pumpWidget(MaterialApp(
        home: StreamBuilder<AuthState>(
          stream: auth.authStateChanges,
          builder: (_, snapshot) => Scaffold(
              body: Text(
            snapshot.data?.session == null ? 'Начало' : 'Профиль',
          )),
        ),
      ));
      Navigator.of(tester.element(find.text('Начало')))
          .push(MaterialPageRoute<void>(
        builder: (_) => RegisterScreen(
            onboardingData: const OnboardingData(), authService: auth),
      ));
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        await tester.enterText(
            find.byType(TextFormField).at(i), i == 0 ? _email : 'test-only');
      }
      await tester.tap(find.text('Зарегистрироваться'));
      await tester.pumpAndSettle();
      expect(find.text('Подтвердите email'), findsOneWidget);
      final data = jsonEncode(_session);
      if (trigger != 'event') await auth.storage.persistSession(data);
      switch (trigger) {
        case 'resume':
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          tester.binding
              .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        case 'button':
          await tester.tap(find.text('Я подтвердил email'));
        case 'event':
          await Supabase.instance.client.auth.recoverSession(data);
      }
      await tester.pumpAndSettle();
      expect(find.textContaining('Откройте ссылку из письма'), findsNothing);
      expect(find.text('Подтвердите email'), findsNothing);
      expect(find.text('Профиль'), findsOneWidget);
    });
  }
}
