import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/features/ai/models/ai_chat_message.dart';
import 'package:solfege_app/features/ai/screens/ai_chat_screen.dart';
import 'package:solfege_app/features/ai/screens/answer_text.dart';
import 'package:solfege_app/features/ai/services/ai_chat_history.dart';
import 'package:solfege_app/features/ai/services/ai_chat_service.dart';

class _ChatService implements AiChatService {
  @override
  Future<String> send(List<AiChatMessage> messages) async =>
      '### **Примеры**\n\n* *до♯* и `C#`\n* __си♭__ и **до♮**';
}

void main() {
  test(
      'Context clips long model replies without corrupting saved text or a surrogate pair',
      () {
    final reply =
        AiChatMessage(role: AiChatRole.model, text: '${'я' * 3999}🎵подробнее');
    final data = GeminiAiChatService.requestHistory([
      for (var i = 0; i < 14; i++)
        AiChatMessage(role: AiChatRole.user, text: 'Вопрос $i'),
      reply,
      const AiChatMessage(role: AiChatRole.user, text: 'А тоника?')
    ]);
    expect(data, hasLength(12));
    expect(data.first['text'], 'Вопрос 4');
    expect(data[10]['text'], 'я' * 3999);
    expect(data.last['text'], 'А тоника?');
    expect(reply.text, endsWith('🎵подробнее'));
  });

  testWidgets(
      'The last saved reply is visible immediately and the composer fits above a keyboard',
      (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 568);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetViewInsets);
    final history = MemoryAiChatHistory(seed: [
      for (var i = 0; i < 30; i++)
        AiChatMessage(role: AiChatRole.model, text: 'Ответ №$i')
    ]);
    await t.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!),
        home: AiChatScreen(history: history, chatService: _ChatService())));
    await t.pumpAndSettle();
    expect(find.text('Ответ №29').hitTestable(), findsOneWidget);
    await t.enterText(find.byKey(const Key('ai_chat_input')),
        'Как различить большую и малую терцию на слух? ' * 3);
    t.view.viewInsets = const FakeViewPadding(bottom: 270);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(t.getBottomRight(find.byKey(const Key('ai_chat_send'))).dy,
        lessThanOrEqualTo(298));
  });

  test('Обычный текст и музыкальные знаки сохраняются', () {
    const text = 'C# и F#m, до♯, си♭, до♮.\nРазмер 4/4. 2 * 4 * 3 = 24.';
    expect(answerText(text), text);
  });

  test('Разметка не склеивает строки, вложенные примеры и ячейки', () {
    expect(
      answerText('- **Аккорд**  \n  Пример\n  - до\n  - ми\n- ~~соль~~'),
      'Аккорд\nПример\nдо\nми\nсоль',
    );
    expect(
        answerText('| Нота | Знак |\n|---|---|\n|до|♯|'), 'Нота  Знак\nдо  ♯');
  });

  test('Экранированные и незакрытые звёздочки не видны', () {
    expect(answerText(r'\*\*До\*\* и **ре'), 'До и ре');
  });

  testWidgets('Чат убирает разметку только из ответов Gemini, включая историю',
      (tester) async {
    const question = 'Что значит **C#**?';
    final history = MemoryAiChatHistory(seed: [
      const AiChatMessage(role: AiChatRole.model, text: '> **Диез** — ♯'),
    ]);
    await tester.pumpWidget(MaterialApp(
      home: AiChatScreen(history: history, chatService: _ChatService()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Диез — ♯'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('ai_chat_input')), question);
    await tester.tap(find.byKey(const Key('ai_chat_send')));
    await tester.pumpAndSettle();

    expect(find.text(question), findsOneWidget);
    expect(find.text('Примеры\n\nдо♯ и C#\nси♭ и до♮'), findsOneWidget);
  });
}
