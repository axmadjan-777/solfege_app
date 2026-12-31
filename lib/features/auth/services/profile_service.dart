import '../../../core/supabase/supabase_client_provider.dart';
import '../models/gender.dart';
import '../models/onboarding_data.dart';
import '../models/onboarding_metadata.dart';
import '../models/user_profile.dart';

class IncompleteProfile implements Exception {
  const IncompleteProfile(this.data);
  final OnboardingData data;
}

class ProfileService {
  const ProfileService();

  Future<UserProfile?> getCurrentProfile() async {
    final user = SupabaseClientProvider.client.auth.currentUser;
    if (user == null) return null;

    final data = await SupabaseClientProvider.client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (data == null) return null;
    return UserProfile.fromJson(data);
  }

  Future<UserProfile> upsertProfile({
    required OnboardingData onboardingData,
    bool onboardingCompleted = true,
    Gender? gender,
    String? authUserId,
  }) async {
    final user = SupabaseClientProvider.client.auth.currentUser;
    if (user == null) {
      throw StateError('Пользователь не авторизован');
    }
    if (authUserId != null && user.id != authUserId) {
      throw StateError('Auth user id не совпадает с текущей сессией');
    }

    if (!onboardingData.isComplete) {
      throw ArgumentError('Onboarding data is incomplete');
    }

    final payload = {
      'id': user.id,
      'display_name': onboardingData.displayName.trim(),
      'age': onboardingData.age!,
      'musician_level': onboardingData.musicianLevel!.dbValue,
      'onboarding_completed': onboardingCompleted,
      'preferred_note_language': 'ru_solfege',
      if (gender != null) 'gender': gender.dbValue,
    };

    final data = await SupabaseClientProvider.client
        .from('profiles')
        .upsert(payload)
        .select()
        .single();

    return UserProfile.fromJson(data);
  }

  Future<UserProfile> ensureCurrentUserProfile() async {
    final user = SupabaseClientProvider.client.auth.currentUser;
    if (user == null) throw StateError('Пользователь не авторизован');
    final existing = await getCurrentProfile();
    if (existing != null && existing.isComplete) return existing;
    final data = OnboardingMetadata.merge(
      fallback: OnboardingMetadata.fromUserMetadata(user.userMetadata),
      profile: existing,
    );
    if (!data.isComplete) throw IncompleteProfile(data);
    return upsertProfile(onboardingData: data, authUserId: user.id);
  }

  Future<UserProfile> updateEditableFields({
    required String displayName,
    required int age,
    Gender? gender,
  }) async {
    final user = SupabaseClientProvider.client.auth.currentUser;
    if (user == null) {
      throw StateError('Пользователь не авторизован');
    }

    final existing = await getCurrentProfile();
    if (existing == null) {
      throw StateError('Профиль не найден');
    }

    final payload = {
      'display_name': displayName.trim(),
      'age': age,
      if (gender != null) 'gender': gender.dbValue,
    };

    final data = await SupabaseClientProvider.client
        .from('profiles')
        .update(payload)
        .eq('id', user.id)
        .select()
        .single();

    return UserProfile.fromJson(data);
  }
}
