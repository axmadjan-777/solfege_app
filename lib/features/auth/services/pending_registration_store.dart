import 'package:shared_preferences/shared_preferences.dart';

class PendingRegistrationStore {
  const PendingRegistrationStore();

  static const _emailKey = 'pending_registration_email';
  static const _onboardingKey = 'pending_onboarding_json';
  static const _verifiedShownPrefix = 'email_verified_shown_';
  static const _showVerifiedSuccessPrefix = 'show_verified_success_';
  static const _passwordRecoveryUserKey = 'password_recovery_user_id';

  // The profile comes from the signed-in account's metadata. Only the
  // destination of the confirmation email is needed on this device.
  Future<void> savePending(String email) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_onboardingKey);
    await prefs.setString(_emailKey, email.trim());
  }

  Future<void> clearPending() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_emailKey);
    await prefs.remove(_onboardingKey);
  }

  Future<String?> getPendingEmail() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_emailKey);
  }

  Future<bool> hasShownVerifiedSuccess(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('$_verifiedShownPrefix$userId') ?? false;
  }

  Future<void> markVerifiedSuccessShown(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_verifiedShownPrefix$userId', true);
    await prefs.remove('$_showVerifiedSuccessPrefix$userId');
  }

  Future<void> markShowVerifiedSuccess(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_showVerifiedSuccessPrefix$userId', true);
  }

  Future<bool> shouldShowVerifiedSuccess(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('$_showVerifiedSuccessPrefix$userId') ?? false;
  }

  /// Пользователь пришёл по ссылке восстановления и ещё не задал новый пароль.
  ///
  /// Отметка живёт вне адреса страницы, поэтому перезагрузка или повторный вход
  /// с сохранённой сессией восстановления снова приводят к экрану нового пароля.
  Future<void> markPasswordRecoveryPending(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_passwordRecoveryUserKey, userId);
  }

  Future<void> clearPasswordRecoveryPending() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_passwordRecoveryUserKey);
  }

  Future<bool> isPasswordRecoveryPending(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_passwordRecoveryUserKey) == userId;
  }
}
