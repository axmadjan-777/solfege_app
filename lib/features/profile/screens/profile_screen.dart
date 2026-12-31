import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/wave_field.dart';
import '../../note_trainer/widgets/warmup_section.dart';
import '../../note_trainer/audio/note_player.dart';
import '../../note_trainer/data/song_repository.dart';
import '../../auth/models/gender.dart';
import '../../auth/models/user_profile.dart';
import '../../auth/services/auth_service.dart';
import '../../auth/services/profile_service.dart';
import '../../auth/widgets/auth_text_field.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    this.authService,
    this.profileService,
    this.songRepository,
    this.notePlayer,
    this.noteWait,
    this.backup,
  });

  final Widget? backup;
  final AuthService? authService;
  final ProfileService? profileService;
  final SongRepository? songRepository;
  final NotePlayer? notePlayer;
  final Future<void> Function(Duration)? noteWait;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final AuthService _authService = widget.authService ?? AuthService();
  late final ProfileService _profileService =
      widget.profileService ?? const ProfileService();

  UserProfile? _profile;
  bool _isLoading = true;
  bool _loadFailed = false;
  String? _saveProblem;
  bool _validNewEmail(String? current) {
    final value = _emailController.text.trim();
    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value) &&
        value.toLowerCase() != current?.trim().toLowerCase();
  }

  bool _isSaving = false;
  bool _isLoggingOut = false;

  late final TextEditingController _nameController = TextEditingController();
  late final TextEditingController _ageController = TextEditingController();
  late final TextEditingController _emailController = TextEditingController();
  late final TextEditingController _newPasswordController =
      TextEditingController();
  late final TextEditingController _confirmPasswordController =
      TextEditingController();

  Gender? _gender;
  final _details = ExpansibleController();
  final _detailsKey = GlobalKey();

  void _edit() {
    if (!_details.isExpanded) _details.expand();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _detailsKey.currentContext;
      if (mounted && target != null && _details.isExpanded) {
        Scrollable.ensureVisible(target,
            duration: MediaQuery.disableAnimationsOf(target)
                ? Duration.zero
                : const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _details.dispose();
    _nameController.dispose();
    _ageController.dispose();
    _emailController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String _warmupUserId(User? user) => user?.id ?? 'local';

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    try {
      final profile = await _profileService.getCurrentProfile();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _nameController.text = profile?.displayName ?? '';
        _ageController.text = profile?.age?.toString() ?? '';
        _emailController.clear();
        _gender = profile?.gender;
      });
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveProfile() async {
    final name = _nameController.text.trim();
    final age = int.tryParse(_ageController.text.trim());
    if (name.isEmpty) {
      _showSnack('Введите имя');
      return;
    }
    if (age == null || age < 6 || age > 90) {
      _showSnack('Введите возраст от 6 до 90');
      return;
    }

    setState(() {
      _isSaving = true;
      _saveProblem = null;
    });
    try {
      final updated = await _profileService.updateEditableFields(
        displayName: name,
        age: age,
        gender: _gender,
      );
      if (!mounted) return;
      setState(() => _profile = updated);
      _details.collapse();
      FocusManager.instance.primaryFocus?.unfocus();
      _showSnack('Профиль сохранён');
    } catch (_) {
      if (mounted) {
        setState(() => _saveProblem =
            'Не удалось сохранить изменения. Проверьте соединение и повторите.');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _changeEmail() async {
    final email = _emailController.text.trim();
    if (!_validNewEmail(_authService.getCurrentUser()?.email)) {
      _showSnack('Введите корректный email');
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _authService.updateEmail(email);
      if (!mounted) return;
      _emailController.clear();
      _showSnack(
        'Запрос отправлен. Подтвердите новый email по ссылке из письма.',
      );
    } catch (error) {
      if (mounted) _showSnack(authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _changePassword() async {
    final password = _newPasswordController.text;
    final confirm = _confirmPasswordController.text;
    if (password.length < 8) {
      _showSnack('Пароль должен быть не короче 8 символов');
      return;
    }
    if (password != confirm) {
      _showSnack('Пароли не совпадают');
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _authService.updatePassword(password);
      if (!mounted) return;
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      _showSnack('Пароль обновлён');
    } catch (error) {
      if (mounted) _showSnack(authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _logout() async {
    setState(() => _isLoggingOut = true);
    try {
      await _authService.signOut();
    } catch (error) {
      if (mounted) _showSnack(authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _isLoggingOut = false);
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final user = _authService.getCurrentUser();

    final name = _profile?.displayName.trim() ?? '';
    final theme = Theme.of(context).textTheme;
    final inset = MediaQuery.sizeOf(context).width < 360 ? 16.0 : 24.0;
    final height = MediaQuery.sizeOf(context).height;
    final compact = height < 700;
    final short = height < 600;
    return Scaffold(
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _loadFailed
                ? Center(
                    child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          const Text('Не удалось загрузить профиль.'),
                          FilledButton(
                              onPressed: _load, child: const Text('Повторить')),
                          TextButton(
                              onPressed: _isLoggingOut ? null : _logout,
                              child: const Text('Выйти из аккаунта')),
                        ])))
                : SingleChildScrollView(
                    padding:
                        EdgeInsets.only(top: 18, bottom: compact ? 10 : 18),
                    child: Column(children: [
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: inset),
                        child: Row(children: [
                          Expanded(
                              child:
                                  Text('Профиль', style: theme.displaySmall)),
                          IconButton.outlined(
                              onPressed: _edit,
                              tooltip: 'Редактировать профиль',
                              icon: const Icon(Icons.edit_outlined, size: 20)),
                        ]),
                      ),
                      WaveField(
                          height: 154,
                          open: true,
                          child: Container(
                            width: 98,
                            height: 98,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: Colors.white70, width: 1.5),
                                gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFFB2DDFF),
                                      Color(0xFFBDA9FF),
                                      Color(0xFFF9B2D7)
                                    ]),
                                boxShadow: const [
                                  BoxShadow(
                                      color: Color(0x668D83FF),
                                      blurRadius: 28,
                                      spreadRadius: 6)
                                ]),
                            child: name.isEmpty
                                ? const Icon(Icons.person_outline,
                                    color: AppColors.textOnAccent, size: 42)
                                : Text(name.characters.first.toUpperCase(),
                                    style: theme.displaySmall?.copyWith(
                                        color: AppColors.textOnAccent)),
                          )),
                      Padding(
                          padding: EdgeInsets.symmetric(horizontal: inset),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (name.isNotEmpty)
                                  Text(name,
                                      textAlign: TextAlign.center,
                                      style: theme.headlineSmall),
                                if (_profile?.musicianLevel != null)
                                  Text(_profile!.musicianLevel!.labelRu,
                                      textAlign: TextAlign.center,
                                      style: theme.bodyMedium),
                                const SizedBox(height: 26),
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                      gradient: const LinearGradient(colors: [
                                        AppColors.surfaceSecondary,
                                        AppColors.surface
                                      ]),
                                      borderRadius: BorderRadius.circular(22),
                                      border: Border.all(
                                          color: const Color(0xFF494369))),
                                  child: ExpansionTile(
                                    maintainState: true,
                                    tilePadding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 4),
                                    childrenPadding: const EdgeInsets.fromLTRB(
                                        12, 4, 12, 16),
                                    shape: const Border(),
                                    collapsedShape: const Border(),
                                    leading: const Icon(Icons.piano_outlined,
                                        color: AppColors.primary),
                                    title: Text('Музыкальная разминка',
                                        style: theme.titleMedium),
                                    subtitle: Text('Нотный тренажёр',
                                        style: theme.bodySmall),
                                    children: [
                                      WarmupSection(
                                        userId: _warmupUserId(user),
                                        repository: widget.songRepository,
                                        player: widget.notePlayer,
                                        wait: widget.noteWait,
                                      )
                                    ],
                                  ),
                                ),
                                SizedBox(
                                    height: short
                                        ? 12
                                        : compact
                                            ? 16
                                            : 26),
                                Text('Аккаунт', style: theme.titleLarge),
                                SizedBox(height: short ? 6 : 12),
                                _account(user),
                                SizedBox(height: short ? 4 : 12),
                                Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton.icon(
                                      style: TextButton.styleFrom(
                                          foregroundColor: AppColors.coral),
                                      label: const Text('Выйти из аккаунта'),
                                      icon: _isLoggingOut
                                          ? const SizedBox.square(
                                              dimension: 18,
                                              child: CircularProgressIndicator(
                                                  strokeWidth: 2))
                                          : const Icon(Icons.logout_rounded,
                                              size: 19),
                                      onPressed: _isLoggingOut ? null : _logout,
                                    )),
                              ])),
                    ]),
                  ),
      ),
    );
  }

  Widget _account(User? user) => DecoratedBox(
      decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.divider),
          borderRadius: BorderRadius.circular(20)),
      child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Column(children: [
            _SectionCard(
              key: _detailsKey,
              controller: _details,
              title: 'Личные данные',
              icon: Icons.person_outline_rounded,
              children: [
                AuthTextField(
                  controller: _nameController,
                  label: 'Имя',
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 16),
                AuthTextField(
                  controller: _ageController,
                  label: 'Возраст',
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                ),
                const SizedBox(height: 12),
                Text(
                  'Пол',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: Gender.values.map((g) {
                    final selected = _gender == g;
                    return ChoiceChip(
                      backgroundColor: AppColors.surfacePrimary,
                      label: Text(g.labelRu,
                          style: const TextStyle(fontFamily: 'Onest')),
                      selected: selected,
                      onSelected: (_) => setState(() => _gender = g),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                if (_saveProblem != null)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Semantics(
                          liveRegion: true,
                          child: Text(_saveProblem!,
                              style: const TextStyle(color: AppColors.error)))),
                FilledButton(
                    onPressed: _isSaving ? null : _saveProfile,
                    child: Text(_isSaving ? 'Сохраняем…' : 'Сохранить')),
              ],
            ),
            const Divider(height: 1),
            _SectionCard(
              title: 'Электронная почта',
              icon: Icons.mail_outline_rounded,
              children: [
                _InfoRow(label: 'Email', value: user?.email ?? '—'),
                const SizedBox(height: 16),
                AuthTextField(
                  controller: _emailController,
                  label: 'Новый email',
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 12),
                ValueListenableBuilder(
                    valueListenable: _emailController,
                    builder: (_, __, ___) => FilledButton(
                        onPressed: !_isSaving && _validNewEmail(user?.email)
                            ? _changeEmail
                            : null,
                        child: const Text('Сменить email'))),
              ],
            ),
            const Divider(height: 1),
            _SectionCard(
              title: 'Пароль',
              icon: Icons.lock_outline_rounded,
              children: [
                AuthTextField(
                  controller: _newPasswordController,
                  label: 'Новый пароль',
                  obscureText: true,
                ),
                const SizedBox(height: 16),
                AuthTextField(
                  controller: _confirmPasswordController,
                  label: 'Подтвердите пароль',
                  obscureText: true,
                ),
                const SizedBox(height: 12),
                FilledButton(
                    onPressed: _isSaving ? null : _changePassword,
                    child: const Text('Сменить пароль')),
              ],
            ),
            if (widget.backup != null) widget.backup!,
          ])));
}

class _SectionCard extends StatelessWidget {
  const _SectionCard(
      {super.key,
      required this.title,
      required this.icon,
      required this.children,
      this.controller});
  final String title;
  final IconData icon;
  final List<Widget> children;
  final ExpansibleController? controller;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      minTileHeight: MediaQuery.sizeOf(context).height < 600 ? 48 : 56,
      controller: controller,
      expansionAnimationStyle:
          controller == null ? null : AnimationStyle.noAnimation,
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: 4),
      childrenPadding: const EdgeInsets.only(top: 8, bottom: 20),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      leading: Icon(icon),
      title: Text(title, style: Theme.of(context).textTheme.titleMedium),
      children: children,
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      ],
    );
  }
}
