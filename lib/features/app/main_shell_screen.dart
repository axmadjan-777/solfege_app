import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show ValueListenable;

import '../../core/theme/app_colors.dart';
import '../../core/supabase/supabase_client_provider.dart';
import '../practice/progress/account_progress_store.dart';
import '../ai/screens/ai_chat_screen.dart';
import '../coach/coach_catalog.dart';
import '../coach/coach_controller.dart';
import '../coach/coach_layer.dart';
import '../practice/audio/practice_audio_player.dart';
import '../practice/audio/synthetic_practice_audio_player.dart';
import '../practice/screens/stage_run_screen.dart';
import '../practice/screens/stage_list_screen.dart';
import '../practice/trainers/stage_catalog.dart';
import '../practice/progress/attempt.dart';
import '../practice/progress/practice_progress_binding.dart';
import '../practice/progress/practice_book_sync.dart';
import '../practice/screens/practice_map_screen.dart';
import '../practice/widgets/account_progress_notice.dart';
import '../profile/screens/profile_screen.dart';
import '../scales/screens/scales_list_screen.dart';
import '../theory/screens/theory_home_screen.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen(
      {super.key,
      required this.userId,
      required this.sessionUserId,
      this.lessonPlayer,
      this.onSignOut,
      this.progressLoader});

  final VoidCallback? onSignOut;

  final String userId;
  final PracticeAudioPlayer? lessonPlayer;
  final ValueListenable<String?> sessionUserId;
  final Future<PracticeProgressBinding> Function(
      String userId, bool Function() isCurrent)? progressLoader;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _index = 0;
  var _coachBound = false;
  var _tourRunning = false;
  CoachController? _coach;
  late Future<PracticeProgressBinding> _progress;
  bool _recovering = false;
  PracticeProgressBinding? _binding;
  var _accountActive = true;

  bool get _isCurrent =>
      mounted && _accountActive && widget.sessionUserId.value == widget.userId;

  @override
  void initState() {
    super.initState();
    widget.sessionUserId.addListener(_onAccountChanged);
    _progress = _loadProgress();
  }

  Future<PracticeProgressBinding> _loadProgress() async {
    final loader = widget.progressLoader;
    final binding = await (loader == null
        ? loadPracticeProgress(
            userId: widget.userId, isCurrent: () => _isCurrent)
        : loader(widget.userId, () => _isCurrent));
    if (!_isCurrent) {
      binding.progress.dispose();
      throw PracticeAccountChanged();
    }
    _binding = binding;
    if (_coach != null) _loadCoach(_coach!);
    return binding;
  }

  Future<void> _recover(DamagedProgress problem) async {
    if (_recovering || !_isCurrent) return;
    setState(() => _recovering = true);
    try {
      await recoverDamagedProgress(
          userId: widget.userId,
          damaged: problem,
          isCurrent: () => _isCurrent,
          remote: PracticeBookSync(SupabaseClientProvider.client));
      if (_isCurrent) setState(() => _progress = _loadProgress());
    } catch (_) {
      if (mounted && _isCurrent) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Не удалось восстановить облачную копию. Повторите попытку позже.')));
      }
    } finally {
      if (mounted) setState(() => _recovering = false);
    }
  }

  void _onAccountChanged() {
    if (widget.sessionUserId.value == widget.userId) return;
    _accountActive = false;
    _binding?.progress.close();
    final navigator = Navigator.maybeOf(context);
    if (mounted) setState(() {});
    // Close old lesson/dialog routes too; they must not remain above account B.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (navigator != null && navigator.mounted) {
        navigator.popUntil((route) => route.isFirst);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_coachBound) return;
    _coachBound = true;
    final coach = CoachScope.maybeOf(context);
    if (coach == null) return;
    _coach = coach;
    coach.onShowTab = (tab) {
      if (mounted) setState(() => _index = tab);
    };
    coach.addListener(_onCoach);
    if (_binding != null) _loadCoach(coach);
  }

  Future<void> _loadCoach(CoachController coach) async {
    try {
      if (await coach.persistence.isDone()) {
        if (mounted) coach.finish(persist: false);
        return;
      }
    } catch (_) {
      return;
    }
    if (mounted) coach.arm();
  }

  Future<void> _practiceThirds(PracticeProgressBinding binding) async {
    if (!_isCurrent) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final set = binding.catalog.practiceSet('PR-03');
    final store = binding.progress;
    final passed = store.book.passedStages[set.id]?.toSet() ?? <int>{};
    final open = stageOffers(set, passed)
        .any((o) => o.stage == 2 && o.access == StageAccess.open);
    final player = SyntheticPracticeAudioPlayer();
    try {
      await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => open
              ? StageRunScreen(
                  set: set,
                  stage: 2,
                  player: player,
                  catalog: binding.catalog,
                  clock: binding.clock,
                  progress: store,
                  seed: stageSessionSeed(set.id, 2, store.book.attempts.length))
              : StageListScreen(
                  set: set,
                  player: player,
                  catalog: binding.catalog,
                  clock: binding.clock,
                  progress: store,
                  targetStage: 2)));
    } finally {
      await player.dispose();
    }
  }

  void _onCoach() {
    final coach = _coach;
    if (coach == null) return;
    if (coach.visible) _tourRunning = true;
    if (_tourRunning && coach.done && mounted) {
      _tourRunning = false;
      if (coach.skipped) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Маршрут пройден. Сначала теория, затем практика.'),
        ),
      );
    }
  }

  @override
  void dispose() {
    _accountActive = false;
    widget.sessionUserId.removeListener(_onAccountChanged);
    _binding?.progress.dispose();
    _coach?.removeListener(_onCoach);
    if (_coach?.onShowTab != null) _coach?.onShowTab = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PracticeProgressBinding>(
      future: _progress,
      builder: (context, snapshot) {
        if (!_isCurrent) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.connectionState == ConnectionState.done &&
            snapshot.hasError) {
          final problem = snapshot.error;
          return Scaffold(
              body: SafeArea(
                  child: Center(
                      child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Не удалось загрузить прогресс'),
              if (problem is DamagedProgress) ...[
                const SizedBox(height: 12),
                const Text(
                    'Данные на устройстве повреждены. При восстановлении мы сохраним исходную запись отдельно и загрузим вашу книгу из облака.',
                    textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(
                    onPressed: _recovering ? null : () => _recover(problem),
                    child: const Text('Восстановить из облака')),
              ],
              TextButton(
                  onPressed: _recovering
                      ? null
                      : () => setState(() => _progress = _loadProgress()),
                  child: const Text('Повторить')),
              if (widget.onSignOut != null)
                TextButton(
                    onPressed: widget.onSignOut,
                    child: const Text('Выйти из аккаунта')),
            ]),
          ))));
        }
        if (!snapshot.hasData) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        final binding = snapshot.data!;
        bool isMastered(String id) =>
            binding.progress.snapshot(id).status == CompetencyStatus.mastered;

        return AnimatedBuilder(
            animation: binding.progress,
            builder: (context, _) {
              final tabs = [
                const _ShellTab(
                    label: 'Гаммы',
                    icon: Icons.piano_outlined,
                    screen: ScalesListScreen()),
                _ShellTab(
                  label: 'Теория',
                  icon: Icons.menu_book_rounded,
                  coachId: 'nav-theory',
                  screen: TheoryHomeScreen(
                    player: widget.lessonPlayer,
                    catalog: binding.catalog,
                    isMastered: isMastered,
                    progress: binding.progress,
                    clock: binding.clock,
                    needsReview: (id) =>
                        binding.progress.snapshot(id).status ==
                        CompetencyStatus.needsReview,
                  ),
                ),
                _ShellTab(
                  label: 'Практика',
                  icon: Icons.music_note_rounded,
                  screen: PracticeMapScreen(
                      catalog: binding.catalog,
                      isMastered: isMastered,
                      progress: binding.progress,
                      clock: binding.clock),
                ),
                _ShellTab(
                    label: 'ИИ',
                    icon: Icons.auto_awesome_outlined,
                    screen: AiChatScreen(
                        onPractice: () => _practiceThirds(binding))),
                _ShellTab(
                  label: 'Профиль',
                  icon: Icons.person_outline_rounded,
                  coachId: 'nav-profile',
                  screen: ProfileScreen(
                      backup: AccountProgressNotice(
                          store: binding.progress, backupOnly: true)),
                ),
              ];
              return _Shell(
                index: _index,
                tabs: tabs,
                progressNotice: AccountProgressNotice(store: binding.progress),
                onSelected: (value) {
                  final coach = CoachScope.maybeOf(context);
                  if (coach?.inLesson == true && value != 1) coach?.skip();
                  FocusManager.instance.primaryFocus?.unfocus();
                  setState(() => _index = value);
                  final action = coachActionForTab(value);
                  if (action != null) CoachScope.maybeOf(context)?.note(action);
                },
              );
            });
      },
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell(
      {required this.index,
      required this.tabs,
      required this.onSelected,
      required this.progressNotice});

  final int index;
  final List<_ShellTab> tabs;
  final ValueChanged<int> onSelected;
  final Widget progressNotice;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .32),
            child: SingleChildScrollView(child: progressNotice)),
        Expanded(
            child: IndexedStack(
          index: index,
          children: [
            for (final (i, tab) in tabs.indexed)
              TickerMode(
                  enabled: index == i,
                  child: AnimatedOpacity(
                      opacity: index == i ? 1 : 0,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      child: tab.screen)),
          ],
        ))
      ]),
      bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 12),
              child: Container(
                margin: const EdgeInsets.fromLTRB(9, 4, 9, 0),
                padding: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(23),
                  border: Border.all(color: AppColors.border),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(23),
                  child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor:
                          ((MediaQuery.sizeOf(context).width - 30) / 278)
                              .clamp(1.0, 1.3),
                      child: NavigationBar(
                        height: 72,
                        labelPadding: const EdgeInsets.only(top: 4),
                        surfaceTintColor: Colors.transparent,
                        backgroundColor: AppColors.surface,
                        selectedIndex: index,
                        onDestinationSelected: onSelected,
                        destinations:
                            tabs.map((tab) => tab.destination()).toList(),
                      )),
                ),
              )),
    );
  }
}

class _ShellTab {
  const _ShellTab({
    required this.label,
    required this.icon,
    required this.screen,
    this.coachId,
  });

  final String label;
  final IconData icon;
  final Widget screen;
  final String? coachId;

  Widget destination() {
    final item = NavigationDestination(
      icon: Icon(icon, color: AppColors.textMuted),
      selectedIcon: Icon(icon, color: AppColors.textOnAccent),
      label: label,
    );
    return coachId == null ? item : CoachTarget(id: coachId!, child: item);
  }
}
