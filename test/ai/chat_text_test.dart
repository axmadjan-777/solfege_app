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
