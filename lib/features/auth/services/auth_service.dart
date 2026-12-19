import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_client_provider.dart';
import '../../../core/supabase/supabase_config.dart';
import '../models/onboarding_data.dart';
import '../models/onboarding_metadata.dart';
import 'pending_registration_store.dart';
import 'profile_service.dart';

/// Чем закончилась попытка завершить подтверждение по ссылке из письма.
enum EmailLinkOutcome {
  /// В адресе нет данных подтверждения — обрабатывать нечего.
  none,

  /// Почта успешно подтверждена, сессия создана.
  confirmed,

  /// Ссылка устарела или уже была использована.
  expired,

  /// Подтвердить не удалось по иной причине.
  failed,
}

/// Результат разбора ссылки подтверждения: исход и текст для пользователя.
class EmailLinkResult {
  const EmailLinkResult(this.outcome, [this.message]);

  final EmailLinkOutcome outcome;
  final String? message;
}

class AuthService {
  AuthService({
    ProfileService? profileService,
    PendingRegistrationStore? pendingStore,
    LocalStorage? sessionStorage,
  })  : _profileService = profileService ?? const ProfileService(),
        _pendingStore = pendingStore ?? const PendingRegistrationStore(),
        _sessionStorage =
            sessionStorage ?? SupabaseClientProvider.sessionStorage;

  final ProfileService _profileService;
  final PendingRegistrationStore _pendingStore;
  final LocalStorage _sessionStorage;

  bool get isConfigured => SupabaseConfig.isConfigured;

  Stream<AuthState> get authStateChanges =>
      SupabaseClientProvider.client.auth.onAuthStateChange;

  User? getCurrentUser() => SupabaseClientProvider.client.auth.currentUser;

  Session? getCurrentSession() =>
      SupabaseClientProvider.client.auth.currentSession;

  bool get isEmailConfirmed {
    final user = getCurrentUser();
    return user?.emailConfirmedAt != null;
  }

  /// Похож ли адрес на возврат по ссылке подтверждения из письма.
  ///
  /// Стандартное письмо (implicit-флоу) возвращает токены во фрагменте
  /// (`#access_token=...&type=signup`); кастомный шаблон может прислать
  /// `token_hash`; старый PKCE-вариант — `code`. Также сюда попадает адрес с
  /// текстом ошибки (устаревшая/использованная ссылка).
  bool isEmailConfirmationLink([Uri? uri]) {
    final params = _linkParameters(uri ?? Uri.base);
    if (params['type'] == 'recovery') return false;
    return params.containsKey('access_token') ||
        params.containsKey('token_hash') ||
        params.containsKey('code') ||
        params.containsKey('error_description') ||
        params.containsKey('error_code');
  }

  bool isPasswordRecoveryLink([Uri? uri]) {
    final params = _linkParameters(uri ?? Uri.base);
    return params['type'] == 'recovery';
  }

  /// Завершает подтверждение почты по ссылке из письма.
  ///
  /// Стандартное письмо ведёт на сервер Supabase, который сам подтверждает почту
  /// (на любом устройстве) и затем перенаправляет в приложение с токенами во
  /// фрагменте адреса — их SDK поднимает в сессию автоматически при запуске.
  /// Этот метод дополнительно: 1) обрабатывает кастомный шаблон с `token_hash`
  /// через `verifyOTP`; 2) показывает понятные сообщения для устаревших ссылок и
  /// для случая, когда PKCE-ссылку открыли в другом браузере.
  ///
  /// [uri] по умолчанию берётся из текущего адреса страницы ([Uri.base]).
  Future<EmailLinkResult> handleEmailConfirmationLink([Uri? uri]) async {
    final current = uri ?? Uri.base;
    final params = _linkParameters(current);

    final errorCode = params['error_code'];
    final errorDescription = params['error_description'] ?? params['error'];
    if ((errorCode != null && errorCode.isNotEmpty) ||
        (errorDescription != null && errorDescription.isNotEmpty)) {
      final expired = _isExpired(errorCode, errorDescription);
      return EmailLinkResult(
        expired ? EmailLinkOutcome.expired : EmailLinkOutcome.failed,
        _humanizeLinkError(errorCode, errorDescription, expired: expired),
      );
    }

    final tokenHash = params['token_hash'];
    if (tokenHash != null && tokenHash.isNotEmpty) {
      final type = _otpTypeFromString(params['type']);
      try {
        final response = await SupabaseClientProvider.client.auth.verifyOTP(
          tokenHash: tokenHash,
          type: type,
        );
        if (response.session == null) {
          return const EmailLinkResult(
            EmailLinkOutcome.failed,
            'Не удалось завершить подтверждение. Попробуйте войти заново.',
          );
        }
        return const EmailLinkResult(EmailLinkOutcome.confirmed);
      } on AuthException catch (error) {
        final expired = _isExpired(error.code, error.message);
        return EmailLinkResult(
          expired ? EmailLinkOutcome.expired : EmailLinkOutcome.failed,
          _humanizeLinkError(error.code, error.message, expired: expired),
        );
      }
    }

    if (getCurrentSession() != null &&
        (params.containsKey('access_token') || params.containsKey('code'))) {
      // Сессию уже подняло SDK на старте (обычный случай для implicit-письма).
      return const EmailLinkResult(EmailLinkOutcome.confirmed);
    }

    // Старый PKCE-вариант письма (`?code=...`). Обменять код на сессию можно
    // только если секрет-проверка лежит в этом же браузере (т.е. регистрация шла
    // здесь). На другом устройстве обмен невозможен, но почта на сервере уже
    // подтверждена — достаточно войти вручную.
    final code = params['code'];
    if (code != null && code.isNotEmpty) {
      try {
        await SupabaseClientProvider.client.auth.exchangeCodeForSession(code);
        return const EmailLinkResult(EmailLinkOutcome.confirmed);
      } on AuthException catch (error) {
        if (_isExpired(error.code, error.message)) {
          return EmailLinkResult(
            EmailLinkOutcome.expired,
            _humanizeLinkError(error.code, error.message, expired: true),
          );
        }
        return const EmailLinkResult(
          EmailLinkOutcome.failed,
          'Почта подтверждена. Войдите в приложение по email и паролю '
          '(ссылку открыли не в том браузере, где была регистрация).',
        );
      }
    }

    // Стандартное письмо (implicit): токены во фрагменте адреса.
    if (params.containsKey('access_token')) {
      try {
        await SupabaseClientProvider.client.auth.getSessionFromUrl(current);
        return const EmailLinkResult(EmailLinkOutcome.confirmed);
      } on AuthException catch (error) {
        final expired = _isExpired(error.code, error.message);
        return EmailLinkResult(
          expired ? EmailLinkOutcome.expired : EmailLinkOutcome.failed,
          _humanizeLinkError(error.code, error.message, expired: expired),
        );
      }
    }

    return const EmailLinkResult(EmailLinkOutcome.none);
  }

  Map<String, String> _linkParameters(Uri uri) {
    return <String, String>{
      ...uri.queryParameters,
      ..._fragmentParameters(uri),
    };
  }

  Map<String, String> _fragmentParameters(Uri uri) {
    final fragment = uri.fragment;
    if (fragment.isEmpty || !fragment.contains('=')) return const {};
    return Uri.splitQueryString(fragment);
  }

  bool _isExpired(String? code, String? message) {
    final lower = (message ?? '').toLowerCase();
    return code == 'otp_expired' ||
        lower.contains('expired') ||
        lower.contains('invalid') ||
        lower.contains('already');
  }

  String _humanizeLinkError(
    String? code,
    String? description, {
    required bool expired,
  }) {
    if (expired) {
      return 'Ссылка подтверждения устарела или уже была использована. '
          'Запросите новое письмо кнопкой ниже.';
    }
    final detail = (description ?? '').trim();
    if (detail.isEmpty) {
      return 'Не удалось подтвердить почту. Запросите новое письмо.';
    }
    return 'Не удалось подтвердить почту: $detail';
  }

  OtpType _otpTypeFromString(String? raw) {
    switch (raw) {
      case 'signup':
        return OtpType.signup;
      case 'recovery':
        return OtpType.recovery;
      case 'invite':
        return OtpType.invite;
      case 'magiclink':
        return OtpType.magiclink;
      case 'email_change':
        return OtpType.emailChange;
      case 'email':
      default:
        return OtpType.email;
    }
  }

  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required OnboardingData onboardingData,
  }) async {
    late final AuthResponse response;
    try {
      response = await SupabaseClientProvider.client.auth.signUp(
        email: email.trim(),
        password: password,
        data: OnboardingMetadata.toUserMetadata(onboardingData),
        emailRedirectTo: SupabaseConfig.emailRedirectUrl,
      );
    } on AuthException catch (error) {
      throw _mapEmailAuthError(error, accountWasBeingCreated: true);
    }

    if (response.session != null) {
      await _profileService.ensureCurrentUserProfile(
        onboardingData: onboardingData,
        authUserId: response.user?.id,
      );
      await _pendingStore.clearPending();
    } else {
      await _pendingStore.savePending(
        email: email,
        onboardingData: onboardingData,
      );
    }

    return response;
  }

  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) {
    return SupabaseClientProvider.client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> resetPassword(String email) async {
    try {
      await SupabaseClientProvider.client.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: SupabaseConfig.emailRedirectUrl,
      );
    } on AuthException catch (error) {
      throw _mapEmailAuthError(error, accountWasBeingCreated: false);
    }
  }

  Future<void> resendConfirmationEmail(String email) async {
    try {
      await SupabaseClientProvider.client.auth.resend(
        type: OtpType.signup,
        email: email.trim(),
        emailRedirectTo: SupabaseConfig.emailRedirectUrl,
      );
    } on AuthException catch (error) {
      throw _mapEmailAuthError(error, accountWasBeingCreated: false);
    }
  }

  AuthException _mapEmailAuthError(
    AuthException error, {
    required bool accountWasBeingCreated,
  }) {
    final code = error.code;
    final message = error.message;
    final lowerMessage = message.toLowerCase();
    final accountState =
        accountWasBeingCreated ? 'Запрос отклонён, аккаунт не создан. ' : '';

    final isEmailRateLimit = code == 'over_email_send_rate_limit' ||
        code == 'over_request_rate_limit' ||
        error.statusCode == '429' ||
        lowerMessage.contains('email rate limit') ||
        lowerMessage.contains('rate limit exceeded');
    if (isEmailRateLimit) {
      return AuthException(
        '$accountState'
        'Supabase исчерпал лимит отправки email. Встроенный почтовый сервис '
        'разрешает только 2 письма в час. '
        'Подождите и повторите попытку; для обычных пользователей подключите '
        'собственный SMTP в Supabase → Authentication → Emails → SMTP Settings.',
        statusCode: error.statusCode,
        code: code,
      );
    }

    final isAddressNotAuthorized = code == 'email_address_not_authorized' ||
        lowerMessage.contains('email address not authorized') ||
        lowerMessage.contains('not authorized to send');
    if (isAddressNotAuthorized) {
      return AuthException(
        '$accountState'
        'Встроенный SMTP Supabase отправляет письма только участникам команды '
        'проекта. Добавьте адрес в команду или подключите собственный '
        'SMTP для регистрации пользователей.',
        statusCode: error.statusCode,
        code: code,
      );
    }

    final isDatabaseFailure = lowerMessage.contains('database error') ||
        lowerMessage.contains('saving new user');
    if (isDatabaseFailure) {
      return AuthException(
        '$accountState'
        'Supabase не смог сохранить пользователя. Проверьте Auth logs и '
        'триггер public.handle_new_user; затем повторно примените '
        'supabase/schema.sql в SQL Editor.',
        statusCode: error.statusCode,
        code: code,
      );
    }

    final isSignupDisabled = code == 'signup_disabled' ||
        lowerMessage.contains('signups not allowed') ||
        lowerMessage.contains('signup is disabled');
    if (isSignupDisabled) {
      return AuthException(
        '$accountState'
        'Регистрация отключена в Supabase. Включите Allow new users to sign up '
        'в Authentication → Sign In / Providers.',
        statusCode: error.statusCode,
        code: code,
      );
    }

    return error;
  }

  Future<User?> reloadUser([String? accessToken]) async {
    final response =
        await SupabaseClientProvider.client.auth.getUser(accessToken);
    return response.user;
  }

  /// Событие входа из вкладки с письмом могло не дойти до этой вкладки.
  Future<bool> checkEmailConfirmation(String email) async {
    final expected = email.trim().toLowerCase();
    bool matches(User user) =>
        expected.isNotEmpty && user.email?.toLowerCase() == expected;

    final current = getCurrentSession();
    if (current != null) {
      if (!matches(current.user)) return false;
      if (!current.isExpired && current.user.emailConfirmedAt != null) {
        return true;
      }
      await SupabaseClientProvider.client.auth.refreshSession();
      final refreshed = getCurrentUser();
      return refreshed != null &&
          refreshed.id == current.user.id &&
          matches(refreshed) &&
          refreshed.emailConfirmedAt != null;
    }

    final saved = await _sessionStorage.accessToken();
    if (saved == null) return false;
    final Session? session;
    try {
      session = Session.fromJson(jsonDecode(saved));
    } on FormatException {
      return false;
    } on TypeError {
      return false;
    }
    if (session == null || !matches(session.user) || session.isExpired) {
      return false;
    }

    // До публикации события входа проверяем владельца и подтверждение на сервере.
    final user = await reloadUser(session.accessToken);
    if (user == null ||
        user.id != session.user.id ||
        !matches(user) ||
        user.emailConfirmedAt == null) {
      return false;
    }
    if (await _sessionStorage.accessToken() != saved) return false;
    if (getCurrentSession() == null) {
      await SupabaseClientProvider.client.auth.recoverSession(
        jsonEncode(session.copyWith(user: user)),
      );
    }
    return getCurrentUser()?.id == user.id && isEmailConfirmed;
  }

  Future<void> updateEmail(String newEmail) async {
    await SupabaseClientProvider.client.auth.updateUser(
      UserAttributes(email: newEmail.trim()),
      emailRedirectTo: SupabaseConfig.emailRedirectUrl,
    );
  }

  Future<void> updatePassword(String newPassword) async {
    await SupabaseClientProvider.client.auth.updateUser(
      UserAttributes(password: newPassword),
    );
  }

  Future<void> signOut() async {
    await SupabaseClientProvider.client.auth.signOut();
    await _pendingStore.clearPending();
  }
}
