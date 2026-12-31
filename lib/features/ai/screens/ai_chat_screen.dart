import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/wave_field.dart';
import '../../practice/audio/audio_sequence.dart';
import '../../practice/audio/synthetic_practice_audio_player.dart';
import '../models/ai_chat_message.dart';
import '../services/ai_chat_history.dart';
import '../services/ai_chat_service.dart';
import '../thinking_lines.dart';
import 'answer_text.dart';

class AiChatScreen extends StatefulWidget {
  const AiChatScreen(
      {super.key, this.chatService, this.history, this.onPractice});

  final AiChatService? chatService;
  final AiChatHistory? history;
  final VoidCallback? onPractice;

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  static const _maxMessageLength = 2000;

  late final AiChatService _chatService =
      widget.chatService ?? GeminiAiChatService();
  late final AiChatHistory _history = widget.history ?? SupabaseAiChatHistory();
  final _messages = <AiChatMessage>[];
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  SyntheticPracticeAudioPlayer? _examplePlayer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!TickerMode.valuesOf(context).enabled) _stopExample();
  }

  void _stopExample() {
    final player = _examplePlayer;
    _examplePlayer = null;
    if (player != null) unawaited(player.dispose());
  }

  Future<void> _playThird(int semitones) async {
    if (_examplePlayer != null) return;
    final player = _examplePlayer = SyntheticPracticeAudioPlayer();
    try {
      await player.play(AudioSequence([
        const NoteEvent(60, durationMs: 440),
        const RestEvent(110),
        NoteEvent(60 + semitones, durationMs: 440),
      ]));
    } catch (_) {
      if (mounted && _examplePlayer == player) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Не удалось воспроизвести пример.')));
      }
    } finally {
      if (_examplePlayer == player) _stopExample();
    }
  }

  bool _isLoading = false;
  bool _loadingHistory = true;
  String? _errorDetails;
  String? _historyWarning;
  int _generation = 0;
  int _historyLoad = 0;
  String? _owner;
  StreamSubscription<String?>? _ownerSubscription;

  @override
  void initState() {
    super.initState();
    final history = _history;
    if (history is AccountScopedAiChatHistory) {
      _owner = history.currentOwnerId;
      _ownerSubscription = history.ownerChanges.listen(_onOwnerChanged);
    }
    _loadHistory();
  }

  void _onOwnerChanged(String? owner) {
    if (!mounted || owner == _owner) return;
    _owner = owner;
    _stopExample();
    _generation += 1;
    setState(() {
      _messages.clear();
      _inputController.clear();
      _isLoading = false;
      _loadingHistory = true;
      _errorDetails = null;
      _historyWarning = null;
    });
    _loadHistory();
  }

  bool _isCurrent(int generation, String? owner) {
    final history = _history;
    return mounted &&
        generation == _generation &&
        (history is! AccountScopedAiChatHistory ||
            history.currentOwnerId == owner);
  }

  Future<void> _loadHistory() async {
    final generation = _generation;
    final owner = _owner;
    final load = ++_historyLoad;
    if (mounted) setState(() => _loadingHistory = true);
    try {
      final saved = await _history.load();
      if (!_isCurrent(generation, owner) || load != _historyLoad) return;
      setState(() {
        final savedIds = {
          for (final message in saved)
            if (message.id != null) message.id!,
        };
        final pending = _messages
            .where((message) =>
                !message.stored &&
                (message.id == null || !savedIds.contains(message.id)))
            .toList();
        _messages
          ..clear()
          ..addAll(saved)
          ..addAll(pending);
        _loadingHistory = false;
        _historyWarning = pending.isEmpty
            ? null
            : 'Сообщение осталось только на этом экране.';
      });
    } on AiChatHistoryException catch (error) {
      if (!_isCurrent(generation, owner) || load != _historyLoad) return;
      setState(() {
        _loadingHistory = false;
        _historyWarning = error.message;
      });
    } catch (_) {
      if (!_isCurrent(generation, owner) || load != _historyLoad) return;
      setState(() {
        _loadingHistory = false;
        _historyWarning = 'Не удалось открыть прошлые сообщения.';
      });
    }
  }

  @override
  void dispose() {
    _stopExample();
    _ownerSubscription?.cancel();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final question = _inputController.text.trim();
    if (_isLoading || _loadingHistory || question.isEmpty) return;
    if (!_isCurrent(_generation, _owner)) return;
    if (question.length > _maxMessageLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Вопрос должен быть короче 2000 символов.'),
        ),
      );
      return;
    }

    setState(() {
      _messages.add(
        AiChatMessage(
          role: AiChatRole.user,
          text: question,
          id: newChatMessageId(),
        ),
      );
      _inputController.clear();
      _errorDetails = null;
    });
    _scrollToEnd();
    await _requestAnswer();
  }

  Future<void> _remember(
    AiChatMessage message,
    int generation,
    String? owner,
  ) async {
    if (message.stored || !_isCurrent(generation, owner)) return;
    try {
      final stored = await _history.append(message);
      if (!_isCurrent(generation, owner)) return;
      final index = _messages.indexOf(message);
      if (index < 0) return;
      setState(() {
        _messages[index] = stored;
        if (_messages.every((item) => item.stored)) _historyWarning = null;
      });
    } catch (_) {
      if (!_isCurrent(generation, owner)) return;
      setState(
        () => _historyWarning = 'Сообщение осталось только на этом экране.',
      );
    }
  }

  Future<void> _requestAnswer() async {
    if (_isLoading || _messages.isEmpty) return;
    final generation = _generation;
    final owner = _owner;
    if (!_isCurrent(generation, owner)) return;
    setState(() {
      _isLoading = true;
      _errorDetails = null;
    });
    _scrollToEnd();

    await _remember(_messages.last, generation, owner);
    if (!_isCurrent(generation, owner)) return;
    try {
      final answer = await _chatService.send(List.unmodifiable(_messages));
      if (!_isCurrent(generation, owner)) return;
      final reply = AiChatMessage(
        role: AiChatRole.model,
        text: answer,
        id: newChatMessageId(),
      );
      setState(() => _messages.add(reply));
      await _remember(reply, generation, owner);
    } on AiChatException catch (error) {
      if (!_isCurrent(generation, owner)) return;
      setState(() => _errorDetails = error.message);
    } catch (_) {
      if (!_isCurrent(generation, owner)) return;
      setState(
        () => _errorDetails =
            'Запрос не дошёл. Проверьте подключение и повторите.',
      );
    } finally {
      if (_isCurrent(generation, owner)) {
        setState(() => _isLoading = false);
        _scrollToEnd();
      }
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.minScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          final compact =
              box.maxHeight < MediaQuery.textScalerOf(context).scale(360);
          return Column(
            children: [
              if (!compact && MediaQuery.viewInsetsOf(context).bottom == 0)
                _buildHeader(context),
              if (_historyWarning != null)
                ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: box.maxHeight * .24),
                    child: SingleChildScrollView(
                        child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                      child: Row(
                        children: [
                          Expanded(child: Text(_historyWarning!)),
                          TextButton(
                            onPressed: _isLoading || _loadingHistory
                                ? null
                                : _loadHistory,
                            child: const Text('Обновить'),
                          ),
                        ],
                      ),
                    ))),
              Expanded(
                child: _loadingHistory
                    ? const Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text('Листаю старые ноты'),
                        ),
                      )
                    : _messages.isEmpty
                        ? const _EmptyChat()
                        : ListView.builder(
                            reverse: true,
                            controller: _scrollController,
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                            itemCount: _messages.length +
                                (_isLoading ? 1 : 0) +
                                (_errorDetails != null ? 1 : 0),
                            itemBuilder: (context, row) {
                              final index = _messages.length -
                                  1 -
                                  row +
                                  (_isLoading || _errorDetails != null ? 1 : 0);
                              if (index < _messages.length) {
                                return _MessageBubble(
                                    message: _messages[index],
                                    onPlay: _playThird,
                                    onPractice: widget.onPractice);
                              }
                              if (_isLoading) return const ThinkingBubble();
                              return _ErrorBubble(
                                details: _errorDetails!,
                                onRetry: _requestAnswer,
                              );
                            },
                          ),
              ),
              _buildComposer(context, compact: compact),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Stack(alignment: Alignment.centerLeft, children: [
      Positioned.fill(
          child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => const LinearGradient(
                  colors: [Colors.transparent, Color(0x1A000000), Colors.black],
                  stops: [.50, .67, 1]).createShader(bounds),
              child: const WaveField())),
      Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(24, 28, 18, 28),
          child: Text('Музыкальный ИИ',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  shadows: const [
                    Shadow(color: AppColors.background, blurRadius: 10)
                  ]))),
    ]);
  }

  Widget _buildComposer(BuildContext context, {required bool compact}) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: TextField(
              key: const Key('ai_chat_input'),
              controller: _inputController,
              readOnly: _loadingHistory,
              minLines: 1,
              maxLines: compact ? 1 : 4,
              maxLength: _maxMessageLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                filled: false,
                contentPadding: EdgeInsets.symmetric(vertical: 12),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintText: 'Задайте вопрос о музыке…',
                hintMaxLines: 1,
                counterText: '',
              ),
              onSubmitted: (_) => _send(),
            ),
          ),
          const SizedBox(width: 10),
          IconButton.filled(
            key: const Key('ai_chat_send'),
            onPressed: _isLoading || _loadingHistory ? null : _send,
            tooltip: 'Отправить',
            icon: const Icon(Icons.arrow_upward_rounded),
          ),
        ],
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const WaveField(
                height: 120,
                open: true,
                child: Icon(Icons.auto_awesome_outlined,
                    size: 36, color: AppColors.primary)),
            const SizedBox(height: 12),
            Text(
              'Например: «Чем диез отличается от бемоля?»',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Ассистент отвечает только на музыкальные вопросы.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble(
      {required this.message, required this.onPlay, this.onPractice});

  final AiChatMessage message;
  final ValueChanged<int> onPlay;
  final VoidCallback? onPractice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    if (message.role == AiChatRole.user) {
      return Align(
          alignment: Alignment.centerRight,
          child: Container(
              constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * .74),
              margin: const EdgeInsets.only(bottom: 24),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [Color(0xFF403566), Color(0xFF302A46)]),
                  borderRadius: const BorderRadius.all(Radius.circular(22))
                      .copyWith(bottomRight: const Radius.circular(5)),
                  border: Border.all(color: const Color(0xFF51466A))),
              child: SelectableText(message.text, style: theme.bodyLarge)));
    }
    final answer = answerText(message.text);
    final lower = answer.toLowerCase();
    final compareThirds = lower.contains('терци') &&
        RegExp(r'(^|\s)мал(ая|ой|ую|ые|ых|ым|ыми|ом|ое)(\s|[.,])')
            .hasMatch(lower) &&
        RegExp(r'(^|\s)больш(ая|ой|ую|ие|их|им|ими|ом|ое)(\s|[.,])')
            .hasMatch(lower);
    return Padding(
        padding: const EdgeInsets.only(bottom: 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.auto_awesome_outlined,
                size: 19, color: AppColors.primary),
            const SizedBox(width: 8),
            Text('Сольфеджио',
                style: theme.labelLarge?.copyWith(color: AppColors.primary)),
          ]),
          const SizedBox(height: 12),
          SelectableText(answer, style: theme.bodyLarge),
          if (compareThirds) ...[
            for (final minor in [true, false])
              Card(
                  margin: const EdgeInsets.only(top: 10),
                  child: ListTile(
                    onTap: () => onPlay(minor ? 3 : 4),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    leading: const CircleAvatar(
                        radius: 18,
                        backgroundColor: AppColors.primary,
                        child: Icon(Icons.play_arrow_rounded,
                            color: AppColors.textOnAccent)),
                    title: Text(minor ? 'Малая терция' : 'Большая терция',
                        style: theme.labelLarge),
                    subtitle: Text(minor ? 'До — Ми ♭' : 'До — Ми'),
                    trailing: SizedBox(
                        width: MediaQuery.sizeOf(context).width < 360 ? 42 : 86,
                        child: const WaveField(height: 42)),
                  )),
            if (onPractice != null)
              TextButton.icon(
                  onPressed: onPractice,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  iconAlignment: IconAlignment.end,
                  label: const Text('Попробовать на слух')),
          ],
        ]));
  }
}

class _ErrorBubble extends StatelessWidget {
  const _ErrorBubble({
    required this.details,
    required this.onRetry,
  });

  final String details;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Не удалось получить ответ',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(details, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 8),
              TextButton(onPressed: onRetry, child: const Text('Повторить')),
            ],
          ),
        ),
      ),
    );
  }
}
