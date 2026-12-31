import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/main_shell_screen.dart';
import '../models/onboarding_data.dart';
import '../services/auth_service.dart';
import '../services/pending_registration_store.dart';
import '../services/profile_service.dart';
import 'email_verification_pending_screen.dart';
import 'email_verified_success_screen.dart';
import 'onboarding_name_screen.dart';
import 'reset_password_screen.dart';
import 'supabase_config_error_screen.dart';
import 'welcome_screen.dart';

enum _GateState {
  loading,
  verifyingEmailLink,
  passwordRecovery,
  configError,
  unauthenticated,
  awaitingEmailConfirmation,
  emailVerifiedSuccess,
  incompleteProfile,
  profileError,
  ready,
}

class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    this.authService,
    this.profileService,
    this.pendingStore,
  });

  final AuthService? authService;
  final ProfileService? profileService;
  final PendingRegistrationStore? pendingStore;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final AuthService _authService = widget.authService ?? AuthService();
  late final ProfileService _profileService =
      widget.profileService ?? const ProfileService();
  late final PendingRegistrationStore _pendingStore =
      widget.pendingStore ?? const PendingRegistrationStore();

  _GateState _state = _GateState.loading;
  StreamSubscription<AuthState>? _authSubscription;
  String? _pendingEmail;
  String? _linkMessage;
  OnboardingData _incompleteOnboarding = const OnboardingData();
  bool _isResolving = false;
  bool _resolveAgain = false;
  bool _isPasswordRecoveryActive = false;
  Future<void>? _passwordRecoveryWrite;
  final ValueNotifier<String?> _sessionUserId = ValueNotifier(null);
  int _identityGeneration = 0;
  String? _readyUserId;

  void _observeIdentity() {
    if (!mounted) return;
    final next = _authService.getCurrentUser()?.id;
    if (_sessionUserId.value == next) return;
    if (_state == _GateState.incompleteProfile) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
    _isPasswordRecoveryActive = false;
    _identityGeneration += 1;
    _sessionUserId.value = next;
    _readyUserId = null;
    if (mounted) setState(() => _state = _GateState.loading);
  }

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _sessionUserId.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    if (!_authService.isConfigured) {
      setState(() => _state = _GateState.configError);
      return;
    }

    // Если приложение открыли по ссылке из письма — завершаем подтверждение до
    // выбора экрана, чтобы переход сразу вёл к успеху, а не к «Подтвердите email».
    final fromPasswordRecovery = _authService.isPasswordRecoveryLink();
    final fromConfirmationLink = _authService.isEmailConfirmationLink();
    final fromEmailLink = fromPasswordRecovery || fromConfirmationLink;
    if (fromEmailLink && _authService.getCurrentSession() == null) {
      if (mounted) setState(() => _state = _GateState.verifyingEmailLink);
      final result = await _authService.handleEmailConfirmationLink();
      if (result.outcome == EmailLinkOutcome.expired ||
          result.outcome == EmailLinkOutcome.failed) {
        _linkMessage = result.message;
      }
    }

    // При implicit-флоу сессию поднимает SDK ещё на старте, поэтому отдельно
    // отмечаем, что после подтверждения по ссылке нужно один раз показать экран
    // «Email подтверждён».
    if (fromConfirmationLink) {
      final user = _authService.getCurrentUser();
      if (user != null && user.emailConfirmedAt != null) {
        // Не отмечаем повторно, иначе перезагрузка страницы с токенами в адресе
        // снова покажет экран успеха.
        final alreadyShown =
            await _pendingStore.hasShownVerifiedSuccess(user.id);
        if (!alreadyShown) {
          await _pendingStore.markShowVerifiedSuccess(user.id);
        }
      }
    }

    if (!mounted) return;
    _observeIdentity();
    _authSubscription = _authService.authStateChanges.listen((event) {
      _observeIdentity();
      if (event.event == AuthChangeEvent.passwordRecovery &&
          _authService.getCurrentSession() != null) {
        _enterPasswordRecovery();
      } else if (event.event == AuthChangeEvent.signedIn ||
          event.event == AuthChangeEvent.tokenRefreshed) {
        _resolveState();
      } else if (event.event == AuthChangeEvent.signedOut) {
        _isPasswordRecoveryActive = false;
        _resolveState();
      }
    });
    if (fromPasswordRecovery && _authService.getCurrentSession() != null) {
      await _enterPasswordRecovery();
      return;
    }
    await _resolveState();
  }

  Future<void> _enterPasswordRecovery() async {
    if (_state == _GateState.incompleteProfile) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
    _isPasswordRecoveryActive = true;
    final user = _authService.getCurrentUser();
    if (user != null) {
      _passwordRecoveryWrite =
          _pendingStore.markPasswordRecoveryPending(user.id);
      await _passwordRecoveryWrite;
    }
    if (mounted && _isPasswordRecoveryActive) {
      setState(() => _state = _GateState.passwordRecovery);
    }
  }

  Future<void> _onPasswordUpdated() async {
    await _passwordRecoveryWrite;
    await _pendingStore.clearPasswordRecoveryPending();
    _isPasswordRecoveryActive = false;
    await _resolveState();
  }

  Future<void> _resolveState() async {
    if (!mounted) return;
    if (_isResolving) {
      _resolveAgain = true;
      return;
    }
    if (_isPasswordRecoveryActive) {
      setState(() => _state = _GateState.passwordRecovery);
      return;
    }
    _resolveAgain = false;
    _isResolving = true;
    final generation = _identityGeneration;
    final resolvingUserId = _authService.getCurrentUser()?.id;
    bool stale() =>
        !mounted ||
        generation != _identityGeneration ||
        resolvingUserId != _authService.getCurrentUser()?.id;

    try {
      if (!_authService.isConfigured) {
        setState(() => _state = _GateState.configError);
        return;
      }

      final user = _authService.getCurrentUser();
      final session = _authService.getCurrentSession();

      // Источник истины — auth session, не profiles.
      if (user == null || session == null) {
        // Право сменить пароль даёт сессия восстановления: без неё отметка
        // больше не нужна и не должна ловить следующий обычный вход.
        await _passwordRecoveryWrite;
        await _pendingStore.clearPasswordRecoveryPending();
        _pendingEmail = await _pendingStore.getPendingEmail();
        if (stale()) return;
        _incompleteOnboarding = const OnboardingData();

        final awaitingEmail =
            _pendingEmail != null && _pendingEmail!.isNotEmpty;
        if (awaitingEmail) {
          // Есть кому переотправить письмо — оставляем сообщение для экрана.
          setState(() => _state = _GateState.awaitingEmailConfirmation);
        } else {
          // Переотправлять некому (другое устройство / очищенный pending). Если по
          // ссылке пришла ошибка или «войти автоматически нельзя», показываем
          // приветственный экран с одноразовым сообщением — оттуда доступен вход.
          final message = _linkMessage;
          _linkMessage = null;
          if (message != null) _showSnackAfterBuild(message);
          setState(() => _state = _GateState.unauthenticated);
        }
        return;
      }

      // Смена пароля обязательна, поэтому событие входа или обновления токена не
      // должно уводить с экрана нового пароля.
      if (await _pendingStore.isPasswordRecoveryPending(user.id)) {
        if (stale()) return;
        setState(() => _state = _GateState.passwordRecovery);
        return;
      }

      try {
        await _profileService.ensureCurrentUserProfile();
      } on IncompleteProfile catch (incomplete) {
        if (stale()) return;
        _incompleteOnboarding = incomplete.data;
        setState(() => _state = _GateState.incompleteProfile);
        return;
      }
      if (stale()) return;
      final pending = await _pendingStore.getPendingEmail();
      if (stale()) return;
      if (pending != null) {
        if (user.emailConfirmedAt != null &&
            pending.trim().toLowerCase() == user.email?.trim().toLowerCase()) {
          await _pendingStore.markShowVerifiedSuccess(user.id);
        }
        if (stale()) return;
        await _pendingStore.clearPending();
      }
      final hasShown = await _pendingStore.hasShownVerifiedSuccess(user.id);
      final shouldShow = await _pendingStore.shouldShowVerifiedSuccess(user.id);
      if (stale()) return;

      if (!hasShown && shouldShow && user.emailConfirmedAt != null) {
        setState(() => _state = _GateState.emailVerifiedSuccess);
        return;
      }

      _readyUserId = user.id;
      setState(() => _state = _GateState.ready);
    } catch (_) {
      if (!stale()) setState(() => _state = _GateState.profileError);
    } finally {
      _isResolving = false;
      if (mounted && _isPasswordRecoveryActive) {
        setState(() => _state = _GateState.passwordRecovery);
      } else if (mounted && _resolveAgain) {
        _resolveAgain = false;
        await _resolveState();
      }
    }
  }

  void _showSnackAfterBuild(String message) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    });
  }

  Future<void> _onEmailVerifiedStart() async {
    final user = _authService.getCurrentUser();
    if (user != null) {
      await _pendingStore.markVerifiedSuccessShown(user.id);
    }
    await _resolveState();
  }

  Future<void> _signOut() async {
    try {
      await _authService.signOut();
    } catch (error) {
      if (mounted) _showSnackAfterBuild(authErrorMessage(error));
    }
  }

  Widget _completeProfileScreen() {
    final owner = _sessionUserId.value!;
    final generation = _identityGeneration;
    bool active() =>
        mounted &&
        generation == _identityGeneration &&
        _authService.getCurrentUser()?.id == owner &&
        _state == _GateState.incompleteProfile &&
        !_isPasswordRecoveryActive;
    return OnboardingNameScreen(
      key: ValueKey(owner),
      onboardingData: _incompleteOnboarding,
      onComplete: (data) async {
        if (!active()) return;
        await _profileService.upsertProfile(
            onboardingData: data, authUserId: owner);
        if (!mounted || !active()) return;
        Navigator.of(context).popUntil((r) => r.isFirst);
        setState(() => _state = _GateState.loading);
        await _resolveState();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return switch (_state) {
      _GateState.loading => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      _GateState.verifyingEmailLink => const Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Подтверждаем почту…'),
              ],
            ),
          ),
        ),
      _GateState.passwordRecovery => ResetPasswordScreen(
          authService: _authService,
          onPasswordUpdated: _onPasswordUpdated,
        ),
      _GateState.configError => const SupabaseConfigErrorScreen(),
      _GateState.unauthenticated => const WelcomeScreen(),
      _GateState.awaitingEmailConfirmation => EmailVerificationPendingScreen(
          email: _pendingEmail ?? '',
          authService: _authService,
          onConfirmed: _resolveState,
          initialMessage: _linkMessage,
        ),
      _GateState.emailVerifiedSuccess => EmailVerifiedSuccessScreen(
          onStart: _onEmailVerifiedStart,
        ),
      _GateState.incompleteProfile => _completeProfileScreen(),
      _GateState.profileError => Scaffold(
            body: SafeArea(
                child: Center(
                    child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Не удалось загрузить профиль. Проверьте соединение.',
                textAlign: TextAlign.center),
            const SizedBox(height: 18),
            FilledButton(
                onPressed: () {
                  setState(() => _state = _GateState.loading);
                  _resolveState();
                },
                child: const Text('Повторить')),
            TextButton(
                onPressed: _signOut, child: const Text('Выйти из аккаунта')),
          ]),
        )))),
      _GateState.ready => MainShellScreen(
          key: ValueKey(_readyUserId),
          userId: _readyUserId!,
          sessionUserId: _sessionUserId,
          onSignOut: _signOut),
    };
  }
}
