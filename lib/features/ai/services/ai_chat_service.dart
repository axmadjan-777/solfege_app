import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_client_provider.dart';
import '../models/ai_chat_message.dart';

abstract interface class AiChatService {
  Future<String> send(List<AiChatMessage> messages);
}

class AiChatException implements Exception {
  const AiChatException(this.message);

  final String message;

  @override
  String toString() => message;
}

class GeminiAiChatService implements AiChatService {
  GeminiAiChatService({SupabaseClient? client})
      : _client = client ?? SupabaseClientProvider.client;

  static const _maxHistoryMessages = 12;

  /// The API limits UTF-16 code units. Keep full text in storage and never
  /// leave half of a surrogate pair at the end of the context.
  static List<Map<String, String>> requestHistory(
      List<AiChatMessage> messages) {
    final start = messages.length > _maxHistoryMessages
        ? messages.length - _maxHistoryMessages
        : 0;
    return messages.skip(start).map((message) {
      final json = message.toJson();
      final text = message.text.trim();
      if (text.length > 4000) {
        final last = text.codeUnitAt(3999);
        json['text'] =
            text.substring(0, last >= 0xd800 && last <= 0xdbff ? 3999 : 4000);
      }
      return json;
    }).toList();
  }

  final SupabaseClient _client;

  @override
  Future<String> send(List<AiChatMessage> messages) async {
    final accessToken = _client.auth.currentSession?.accessToken;
    if (accessToken == null || accessToken.isEmpty) {
      throw const AiChatException(
        'Войдите в аккаунт, чтобы пользоваться ИИ-ассистентом.',
      );
    }

    try {
      final response = await _client.functions.invoke(
        'gemini-chat',
        headers: {'Authorization': 'Bearer $accessToken'},
        body: {
          'messages': requestHistory(messages),
        },
      );
      final data = response.data;
      if (data is! Map) {
        throw const AiChatException('Gemini вернул некорректный ответ.');
      }
      final answer = data['answer'];
      if (answer is! String || answer.trim().isEmpty) {
        throw const AiChatException('Gemini не вернул текст ответа.');
      }
      return answer.trim();
    } on FunctionException catch (error) {
      if (error.status == 401) {
        throw const AiChatException(
          'Сессия истекла. Войдите в аккаунт снова.',
        );
      }
      if (error.status == 429) {
        throw const AiChatException(
          'Достигнут лимит Gemini. Попробуйте немного позже.',
        );
      }
      throw const AiChatException(
        'Не удалось получить ответ. Повторите попытку позже.',
      );
    }
  }
}
